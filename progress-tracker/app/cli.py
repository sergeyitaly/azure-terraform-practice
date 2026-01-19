#!/usr/bin/env python3
"""
Terraform Learning Progress - CLI Tool
Run this on Raspberry Pi to see task completion progress
Supports persistent completion tracking (survives terraform destroy)
"""

import subprocess
import json
import sys
import os
import time

# ANSI color codes
class Colors:
    HEADER = '\033[95m'
    BLUE = '\033[94m'
    CYAN = '\033[96m'
    GREEN = '\033[92m'
    YELLOW = '\033[93m'
    RED = '\033[91m'
    MAGENTA = '\033[35m'
    ENDC = '\033[0m'
    BOLD = '\033[1m'
    DIM = '\033[2m'

# Persistent completion tracking
COMPLETION_NAMESPACE = "progress-tracker"
COMPLETION_CONFIGMAP = "task-completions"

# Task definitions (updated to match web UI structure)
TASKS = [
    {"id": 1, "name": "Basic Kubernetes Deployment", "namespace": "task01-basic",
     "checks": [("namespace", "task01-basic", None), ("deployment", "nginx", "task01-basic"), ("service", "nginx", "task01-basic")]},
    {"id": 2, "name": "Monitoring Stack", "namespace": "monitoring",
     "checks": [("namespace", "monitoring", None), ("deployment", "prometheus", "monitoring"), ("deployment", "grafana", "monitoring")]},
    {"id": 3, "name": "Local Docker Registry", "namespace": "registry",
     "checks": [("namespace", "registry", None), ("deployment", "registry", "registry"), ("pvc", "registry-pvc", "registry")]},
    {"id": 4, "name": "Container Instances (Docker)", "namespace": None,
     "checks": [("docker_container", "terraform-webapp", None), ("docker_container", "terraform-api", None), ("docker_container", "terraform-redis", None)]},
    {"id": 5, "name": "Secrets Management (Vault)", "namespace": "vault",
     "checks": [
         ("namespace", "vault", None), 
         ("deployment", "vault", "vault"), 
         ("service", "vault", "vault"),
         ("pv", "vault-pv", None),
         ("pvc", "vault-pvc", "vault"),
         ("configmap", "vault-config", "vault")
     ]},
    {"id": 6, "name": "Persistent Storage", "namespace": "storage-demo",
     "checks": [("namespace", "storage-demo", None), ("pv", "shared-pv", None), ("deployment", "postgres", "storage-demo"), ("deployment", "minio", "storage-demo")]},
    {"id": 7, "name": "Ingress Controller", "namespace": "ingress-demo",
     "checks": [("namespace", "ingress-nginx", None), ("namespace", "ingress-demo", None), ("deployment", "ingress-nginx-controller", "ingress-nginx"), ("ingress", "path-based-ingress", "ingress-demo")]},
    {"id": 8, "name": "ConfigMaps & Secrets", "namespace": "config-demo",
     "checks": [("namespace", "config-demo", None), ("configmap", "app-config", "config-demo"), ("secret", "db-credentials", "config-demo"), ("deployment", "nginx-demo", "config-demo")]},
    {"id": 9, "name": "Multi-tier Application", "namespace": "multi-tier",
     "checks": [("namespace", "multi-tier", None), ("deployment", "frontend", "multi-tier"), ("deployment", "backend", "multi-tier"), ("deployment", "postgres", "multi-tier"), ("deployment", "redis", "multi-tier")]},
    {"id": 10, "name": "Advanced Kubernetes Deployments", "namespace": None,
     "checks": [
         ("namespace", "k8s-demo-10", None), 
         ("namespace", "simple-apps-10", None), 
         ("deployment", "nginx", "simple-apps-10"),
         ("deployment", "redis", "simple-apps-10"),
         ("service", "nginx", "simple-apps-10"),
         ("service", "redis", "simple-apps-10"),
         ("configmap", "deployment-info", "k8s-demo-10"),
         ("serviceaccount", "demo-service-account", "k8s-demo-10")
     ]},
]

def run_cmd(cmd):
    """Run command and return success status"""
    try:
        result = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=10)
        return result.returncode == 0, result.stdout.strip()
    except:
        return False, ""

def ensure_progress_tracker():
    """Ensure the progress tracker namespace and ConfigMap exist"""
    # Create namespace if it doesn't exist
    run_cmd(f"kubectl create namespace {COMPLETION_NAMESPACE} --dry-run=client -o yaml | kubectl apply -f - 2>/dev/null")
    
    # Check if ConfigMap exists, create if not
    ok, _ = run_cmd(f"kubectl get configmap {COMPLETION_CONFIGMAP} -n {COMPLETION_NAMESPACE} 2>/dev/null")
    if not ok:
        # Create empty ConfigMap
        run_cmd(f"kubectl create configmap {COMPLETION_CONFIGMAP} -n {COMPLETION_NAMESPACE} --from-literal=completed='[]' 2>/dev/null")

def get_persistent_completions():
    """Load completed task IDs from ConfigMap"""
    ensure_progress_tracker()  # Make sure it exists before reading
    try:
        ok, output = run_cmd(
            f"kubectl get configmap {COMPLETION_CONFIGMAP} -n {COMPLETION_NAMESPACE} "
            f"-o jsonpath='{{.data.completed}}' 2>/dev/null"
        )
        if ok and output:
            return set(json.loads(output))
    except:
        pass
    return set()

def save_persistent_completion(task_id, completed=True):
    """Save task completion to ConfigMap"""
    ensure_progress_tracker()  # Make sure it exists before saving
    try:
        completions = get_persistent_completions()
        if completed:
            completions.add(task_id)
        else:
            completions.discard(task_id)

        completions_json = json.dumps(list(completions))

        # Try to patch existing ConfigMap
        patch_data = json.dumps({"data": {"completed": completions_json}})
        ok, _ = run_cmd(
            f"kubectl patch configmap {COMPLETION_CONFIGMAP} -n {COMPLETION_NAMESPACE} "
            f"--type merge -p '{patch_data}' 2>/dev/null"
        )

        if not ok:
            # Create ConfigMap if it doesn't exist
            run_cmd(
                f"kubectl create configmap {COMPLETION_CONFIGMAP} -n {COMPLETION_NAMESPACE} "
                f"--from-literal=completed='{completions_json}' 2>/dev/null"
            )
        return True
    except Exception as e:
        print(f"Error saving completion: {e}", file=sys.stderr)
        return False

def check_resource(check_type, name, namespace):
    """Check if resource exists - matches web UI logic"""
    if check_type == "namespace":
        ok, _ = run_cmd(f"kubectl get namespace {name} 2>/dev/null")
        return ok
    elif check_type == "deployment":
        # Check if deployment exists and has ready replicas
        ok, out = run_cmd(f"kubectl get deployment {name} -n {namespace} -o jsonpath='{{.status.readyReplicas}}' 2>/dev/null")
        if ok and out:
            try:
                return int(out) > 0
            except:
                return False
        return False
    elif check_type == "service":
        ok, _ = run_cmd(f"kubectl get service {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "pvc":
        # More lenient PVC check - just check if it exists
        ok, out = run_cmd(f"kubectl get pvc {name} -n {namespace} -o jsonpath='{{.status.phase}}' 2>/dev/null")
        if ok and out:
            # If we can get the phase, check if it's Bound
            return out == "Bound"
        
        # If phase check fails, just check if PVC exists
        ok, _ = run_cmd(f"kubectl get pvc {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "pv":
        ok, _ = run_cmd(f"kubectl get pv {name} 2>/dev/null")
        return ok
    elif check_type == "configmap":
        ok, _ = run_cmd(f"kubectl get configmap {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "secret":
        ok, _ = run_cmd(f"kubectl get secret {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "ingress":
        ok, _ = run_cmd(f"kubectl get ingress {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "docker_container" or check_type == "docker":
        # Improved Docker container check
        # Method 1: Check with docker ps and exact name matching
        ok, out = run_cmd(f"docker ps --filter 'name=^{name}$' --quiet 2>/dev/null")
        if ok and out.strip():
            return True
        
        # Method 2: Check with docker inspect as fallback
        ok, _ = run_cmd(f"docker inspect {name} >/dev/null 2>&1 && echo 'exists'")
        if ok:
            # Also check if it's running
            ok_running, status = run_cmd(f"docker inspect --format='{{{{.State.Running}}}}' {name} 2>/dev/null")
            return ok_running and status.strip() == "true"
        return False
    elif check_type == "helm_release" or check_type == "helm":
        # Check for helm release
        ok, out = run_cmd(f"helm list -n {namespace} -o json 2>/dev/null")
        if ok and out:
            try:
                releases = json.loads(out)
                # Check for exact name match
                return any(r.get("name") == name for r in releases)
            except:
                pass
        
        # Alternative: check with helm status
        ok, _ = run_cmd(f"helm status {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "serviceaccount":
        # Check for service account
        ok, _ = run_cmd(f"kubectl get serviceaccount {name} -n {namespace} 2>/dev/null")
        return ok
    return False

def get_progress_bar(percentage, width=30, saved=False):
    """Create a progress bar string"""
    filled = int(width * percentage / 100)
    empty = width - filled

    if percentage == 100:
        if saved:
            fill_char = f"{Colors.MAGENTA}█{Colors.ENDC}"
        else:
            fill_char = f"{Colors.GREEN}█{Colors.ENDC}"
        empty_char = f"{Colors.DIM}░{Colors.ENDC}"
    elif percentage > 0:
        fill_char = f"{Colors.YELLOW}█{Colors.ENDC}"
        empty_char = f"{Colors.DIM}░{Colors.ENDC}"
    else:
        fill_char = f"{Colors.RED}█{Colors.ENDC}"
        empty_char = f"{Colors.DIM}░{Colors.ENDC}"

    bar = fill_char * filled + empty_char * empty
    return f"[{bar}]"

def print_header():
    """Print the header"""
    print()
    print(f"{Colors.CYAN}{Colors.BOLD}╔══════════════════════════════════════════════════════════════════╗{Colors.ENDC}")
    print(f"{Colors.CYAN}{Colors.BOLD}║         TERRAFORM LEARNING PROGRESS - RASPBERRY PI LAB           ║{Colors.ENDC}")
    print(f"{Colors.CYAN}{Colors.BOLD}╚══════════════════════════════════════════════════════════════════╝{Colors.ENDC}")
    print()

def print_overall_progress(completed, total, percentage, saved_count):
    """Print overall progress"""
    bar = get_progress_bar(percentage, 40)

    print(f"  {Colors.BOLD}Overall Progress:{Colors.ENDC}")
    print()
    print(f"    {bar}  {Colors.BOLD}{percentage}%{Colors.ENDC}")
    print()
    print(f"    {Colors.GREEN}✓ Completed:{Colors.ENDC} {completed}/{total} tasks")
    if saved_count > 0:
        print(f"    {Colors.MAGENTA}💾 Saved:{Colors.ENDC}    {saved_count} tasks (resources destroyed, completion preserved)")
    print(f"    {Colors.YELLOW}○ Remaining:{Colors.ENDC} {total - completed}/{total} tasks")
    print()
    print(f"{Colors.DIM}{'─' * 70}{Colors.ENDC}")
    print()

def print_task(task, index, persistent_completions):
    """Print a single task status - matches web UI logic"""
    checks = task["checks"]
    
    # Check all resources for this task
    passed = 0
    check_results = []
    for check_type, name, namespace in checks:
        exists = check_resource(check_type, name, namespace)
        if exists:
            passed += 1
        check_results.append((check_type, name, namespace, exists))
    
    current_percentage = int((passed / len(checks)) * 100) if checks else 0
    task_id = task["id"]

    # Check if task was previously completed
    was_previously_completed = task_id in persistent_completions
    is_currently_complete = current_percentage == 100

    # If currently complete, save to persistent storage
    if is_currently_complete and not was_previously_completed:
        save_persistent_completion(task_id, True)
        was_previously_completed = True  # Update for display

    # Task is "completed" if currently 100% OR was previously completed
    is_completed = is_currently_complete or was_previously_completed
    resources_destroyed = was_previously_completed and not is_currently_complete

    # Display percentage (show 100% if previously completed, otherwise actual percentage)
    display_percentage = 100 if was_previously_completed else current_percentage

    # Status icon
    if is_completed:
        if resources_destroyed:
            status = f"{Colors.MAGENTA}✓{Colors.ENDC}"
            pct_color = Colors.MAGENTA
            saved_label = f" {Colors.MAGENTA}[SAVED]{Colors.ENDC}"
        else:
            status = f"{Colors.GREEN}✓{Colors.ENDC}"
            pct_color = Colors.GREEN
            saved_label = ""
    elif current_percentage > 0:
        status = f"{Colors.YELLOW}◐{Colors.ENDC}"
        pct_color = Colors.YELLOW
        saved_label = ""
    else:
        status = f"{Colors.RED}○{Colors.ENDC}"
        pct_color = Colors.RED
        saved_label = ""

    # Task number box
    num = f"{Colors.CYAN}[{task['id']:02d}]{Colors.ENDC}"

    # Progress bar - use display_percentage which is 100 if previously completed
    bar = get_progress_bar(display_percentage, 20, saved=resources_destroyed)

    # Print task line
    name_display = task["name"][:32].ljust(32)
    print(f"  {status} {num} {name_display} {bar} {pct_color}{display_percentage:3d}%{Colors.ENDC}{saved_label}")
    
    # Show debug info for incomplete tasks that aren't saved
    if not is_completed and not was_previously_completed and current_percentage < 100:
        print(f"      {Colors.DIM}Debug: passed {passed}/{len(checks)} checks{Colors.ENDC}")
        for i, (check_type, check_name, check_ns, exists) in enumerate(check_results):
            status_char = "✓" if exists else "✗"
            color = Colors.GREEN if exists else Colors.RED
            ns_display = check_ns or 'global'
            print(f"      {Colors.DIM}{i+1}. {check_type} '{check_name}' ({ns_display}): {color}{status_char}{Colors.ENDC}{Colors.DIM}{Colors.ENDC}")

    return display_percentage, is_completed, resources_destroyed

def print_footer(saved_count):
    """Print footer with hints"""
    print()
    print(f"{Colors.DIM}{'─' * 70}{Colors.ENDC}")
    print()
    print(f"  {Colors.BOLD}Quick Commands:{Colors.ENDC}")
    print(f"    {Colors.CYAN}kubectl get pods -A{Colors.ENDC}          - View all pods")
    print(f"    {Colors.CYAN}kubectl get ns{Colors.ENDC}              - View all namespaces")
    print(f"    {Colors.CYAN}docker ps{Colors.ENDC}                   - View Docker containers")
    print(f"    {Colors.CYAN}helm list -A{Colors.ENDC}                - View Helm releases")
    print()
    if saved_count > 0:
        print(f"  {Colors.BOLD}RAM-Saving Mode:{Colors.ENDC}")
        print(f"    {Colors.MAGENTA}[SAVED]{Colors.ENDC} = Task completed, resources destroyed to free RAM")
        print(f"    Completion status is preserved for certificate eligibility")
        print(f"    Run {Colors.CYAN}terraform destroy{Colors.ENDC} in task directories to free RAM")
        print()
    print(f"  {Colors.BOLD}Web Dashboard:{Colors.ENDC}")
    print(f"    {Colors.CYAN}http://192.168.1.17:30999{Colors.ENDC}")
    print()

def main():
    """Main function"""
    print_header()

    # Load persistent completions
    persistent_completions = get_persistent_completions()

    completed = 0
    total = len(TASKS)
    total_pct = 0
    saved_count = 0

    print(f"  {Colors.BOLD}Tasks:{Colors.ENDC}")
    print()

    for i, task in enumerate(TASKS):
        pct, is_complete, is_saved = print_task(task, i, persistent_completions)
        total_pct += pct
        if is_complete:
            completed += 1
        if is_saved:
            saved_count += 1

    overall_pct = int(total_pct / total)

    print()
    print(f"{Colors.DIM}{'─' * 70}{Colors.ENDC}")

    print_overall_progress(completed, total, overall_pct, saved_count)

    # Celebration message if all complete
    if completed == total:
        print(f"  {Colors.GREEN}{Colors.BOLD}🎉 CONGRATULATIONS! All tasks completed! 🎉{Colors.ENDC}")
        print(f"  {Colors.CYAN}Visit http://192.168.1.17:30999/certificate to get your certificate!{Colors.ENDC}")
        print()

    print_footer(saved_count)

if __name__ == "__main__":
    main()