#!/usr/bin/env python3
"""
Terraform Learning Progress - CLI Tool
Run this on Raspberry Pi to see task completion progress
"""

import subprocess
import json
import sys
import os

# ANSI color codes
class Colors:
    HEADER = '\033[95m'
    BLUE = '\033[94m'
    CYAN = '\033[96m'
    GREEN = '\033[92m'
    YELLOW = '\033[93m'
    RED = '\033[91m'
    ENDC = '\033[0m'
    BOLD = '\033[1m'
    DIM = '\033[2m'

# Task definitions
TASKS = [
    {"id": 1, "name": "Basic Kubernetes Deployment", "namespace": "task01-basic",
     "checks": [("namespace", "task01-basic", None), ("deployment", "nginx", "task01-basic")]},
    {"id": 2, "name": "Monitoring Stack", "namespace": "monitoring",
     "checks": [("namespace", "monitoring", None), ("deployment", "prometheus", "monitoring"), ("deployment", "grafana", "monitoring")]},
    {"id": 3, "name": "Local Docker Registry", "namespace": "registry",
     "checks": [("namespace", "registry", None), ("deployment", "registry", "registry")]},
    {"id": 4, "name": "Container Instances (Docker)", "namespace": None,
     "checks": [("docker", "terraform-webapp", None), ("docker", "terraform-api", None), ("docker", "terraform-redis", None)]},
    {"id": 5, "name": "Secrets Management (Vault)", "namespace": "vault",
     "checks": [("namespace", "vault", None), ("deployment", "vault", "vault")]},
    {"id": 6, "name": "Persistent Storage", "namespace": "storage-demo",
     "checks": [("namespace", "storage-demo", None), ("deployment", "postgres", "storage-demo"), ("deployment", "minio", "storage-demo")]},
    {"id": 7, "name": "Ingress Controller", "namespace": "ingress-demo",
     "checks": [("namespace", "ingress-nginx", None), ("deployment", "ingress-nginx-controller", "ingress-nginx")]},
    {"id": 8, "name": "ConfigMaps & Secrets", "namespace": "config-demo",
     "checks": [("namespace", "config-demo", None), ("configmap", "app-config", "config-demo"), ("deployment", "nginx-demo", "config-demo")]},
    {"id": 9, "name": "Multi-tier Application", "namespace": "multi-tier",
     "checks": [("namespace", "multi-tier", None), ("deployment", "frontend", "multi-tier"), ("deployment", "backend", "multi-tier"), ("deployment", "postgres", "multi-tier")]},
    {"id": 10, "name": "Helm Deployments", "namespace": "helm-demo",
     "checks": [("namespace", "wordpress", None), ("helm", "wordpress", "wordpress"), ("helm", "redis", "redis")]},
]

def run_cmd(cmd):
    """Run command and return success status"""
    try:
        result = subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=5)
        return result.returncode == 0, result.stdout.strip()
    except:
        return False, ""

def check_resource(check_type, name, namespace):
    """Check if resource exists"""
    if check_type == "namespace":
        ok, _ = run_cmd(f"kubectl get namespace {name} 2>/dev/null")
        return ok
    elif check_type == "deployment":
        ok, out = run_cmd(f"kubectl get deployment {name} -n {namespace} -o jsonpath='{{.status.readyReplicas}}' 2>/dev/null")
        return ok and out and int(out) > 0
    elif check_type == "configmap":
        ok, _ = run_cmd(f"kubectl get configmap {name} -n {namespace} 2>/dev/null")
        return ok
    elif check_type == "docker":
        ok, out = run_cmd(f"docker ps --filter name={name} --format '{{{{.Names}}}}' 2>/dev/null")
        return ok and name in out
    elif check_type == "helm":
        ok, out = run_cmd(f"helm list -n {namespace} -o json 2>/dev/null")
        if ok and out:
            try:
                releases = json.loads(out)
                return any(r.get("name") == name for r in releases)
            except:
                pass
        return False
    return False

def get_progress_bar(percentage, width=30):
    """Create a progress bar string"""
    filled = int(width * percentage / 100)
    empty = width - filled

    if percentage == 100:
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
    print(f"{Colors.CYAN}{Colors.BOLD}║         TERRAFORM LEARNING PROGRESS - RASPBERRY PI LAB          ║{Colors.ENDC}")
    print(f"{Colors.CYAN}{Colors.BOLD}╚══════════════════════════════════════════════════════════════════╝{Colors.ENDC}")
    print()

def print_overall_progress(completed, total, percentage):
    """Print overall progress"""
    bar = get_progress_bar(percentage, 40)

    print(f"  {Colors.BOLD}Overall Progress:{Colors.ENDC}")
    print()
    print(f"    {bar}  {Colors.BOLD}{percentage}%{Colors.ENDC}")
    print()
    print(f"    {Colors.GREEN}✓ Completed:{Colors.ENDC} {completed}/{total} tasks")
    print(f"    {Colors.YELLOW}○ Remaining:{Colors.ENDC} {total - completed}/{total} tasks")
    print()
    print(f"{Colors.DIM}{'─' * 70}{Colors.ENDC}")
    print()

def print_task(task, index):
    """Print a single task status"""
    checks = task["checks"]
    passed = sum(1 for c in checks if check_resource(c[0], c[1], c[2]))
    percentage = int((passed / len(checks)) * 100) if checks else 0

    # Status icon
    if percentage == 100:
        status = f"{Colors.GREEN}✓{Colors.ENDC}"
        pct_color = Colors.GREEN
    elif percentage > 0:
        status = f"{Colors.YELLOW}◐{Colors.ENDC}"
        pct_color = Colors.YELLOW
    else:
        status = f"{Colors.RED}○{Colors.ENDC}"
        pct_color = Colors.RED

    # Task number box
    num = f"{Colors.CYAN}[{task['id']:02d}]{Colors.ENDC}"

    # Progress bar
    bar = get_progress_bar(percentage, 20)

    # Print task line
    name = task["name"][:35].ljust(35)
    print(f"  {status} {num} {name} {bar} {pct_color}{percentage:3d}%{Colors.ENDC}")

    return percentage

def print_footer():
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
    print(f"  {Colors.BOLD}Web Dashboard:{Colors.ENDC}")
    print(f"    {Colors.CYAN}http://192.168.1.17:30999{Colors.ENDC}")
    print()

def main():
    """Main function"""
    print_header()

    completed = 0
    total = len(TASKS)
    total_pct = 0

    print(f"  {Colors.BOLD}Tasks:{Colors.ENDC}")
    print()

    for i, task in enumerate(TASKS):
        pct = print_task(task, i)
        total_pct += pct
        if pct == 100:
            completed += 1

    overall_pct = int(total_pct / total)

    print()
    print(f"{Colors.DIM}{'─' * 70}{Colors.ENDC}")

    print_overall_progress(completed, total, overall_pct)

    # Celebration message if all complete
    if completed == total:
        print(f"  {Colors.GREEN}{Colors.BOLD}🎉 CONGRATULATIONS! All tasks completed! 🎉{Colors.ENDC}")
        print()

    print_footer()

if __name__ == "__main__":
    main()
