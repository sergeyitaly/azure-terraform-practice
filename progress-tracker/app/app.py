#!/usr/bin/env python3
"""
Terraform Learning Progress Tracker
Tracks completion of 10 Terraform practice tasks on Raspberry Pi
Optimized for Raspberry Pi 4 with 4GB RAM
"""

import os
import json
import subprocess
import hashlib
import time
from datetime import datetime
from flask import Flask, jsonify, render_template_string, request

app = Flask(__name__)

# Pi4 4GB: Simple in-memory cache to avoid repeated kubectl calls
_cache = {}
CACHE_TTL = 5  # Cache results for 5 seconds (faster updates)

# Default Raspberry Pi IP - can be overridden via environment variable
PI_IP = os.environ.get('RASPBERRY_PI_IP', '192.168.1.17')

# Persistent completion tracking - stored in ConfigMap
COMPLETION_NAMESPACE = "progress-tracker"
COMPLETION_CONFIGMAP = "task-completions"

# Task definitions with their verification criteria
TASKS = [
    {
        "id": 1,
        "name": "Basic Kubernetes Deployment",
        "namespace": "task01-basic",
        "link": "tasks/01-basic-deployment",
        "checks": [
            {"type": "namespace", "name": "task01-basic"},
            {"type": "deployment", "namespace": "task01-basic", "name": "nginx"},
            {"type": "service", "namespace": "task01-basic", "name": "nginx"}
        ],
        "description": "Deploy nginx to K3s with NodePort service",
        "objectives": [
            "Kubernetes provider configuration",
            "Creating namespaces",
            "Deploying applications with Deployments",
            "Exposing services with NodePort"
        ],
        "services": [
            {"name": "Nginx", "port": 30001, "protocol": "http", "description": "Nginx welcome page"}
        ]
    },
    {
        "id": 2,
        "name": "Monitoring Stack",
        "namespace": "monitoring",
        "link": "tasks/02-monitoring-stack",
        "checks": [
            {"type": "namespace", "name": "monitoring"},
            {"type": "deployment", "namespace": "monitoring", "name": "prometheus"},
            {"type": "deployment", "namespace": "monitoring", "name": "grafana"}
        ],
        "description": "Deploy Prometheus and Grafana for monitoring",
        "objectives": [
            "Deploying complex multi-component applications",
            "ConfigMaps for application configuration",
            "Service discovery in Kubernetes",
            "Persistent storage basics"
        ],
        "services": [
            {"name": "Prometheus", "port": 30090, "protocol": "http", "description": "Metrics & queries"},
            {"name": "Grafana", "port": 30030, "protocol": "http", "description": "Dashboards (admin/admin)"}
        ]
    },
    {
        "id": 3,
        "name": "Local Docker Registry",
        "namespace": "registry",
        "link": "tasks/03-local-registry",
        "checks": [
            {"type": "namespace", "name": "registry"},
            {"type": "deployment", "namespace": "registry", "name": "registry"},
            {"type": "pvc", "namespace": "registry", "name": "registry-pvc"}
        ],
        "description": "Set up private Docker registry (like ACR)",
        "objectives": [
            "Running a container registry",
            "Pushing and pulling images",
            "Registry authentication",
            "Kubernetes image pull secrets"
        ],
        "services": [
            {"name": "Registry API", "port": 30500, "protocol": "http", "path": "/v2/_catalog", "description": "Registry catalog"},
            {"name": "Registry UI", "port": 30580, "protocol": "http", "description": "Web interface"}
        ]
    },
    {
        "id": 4,
        "name": "Container Instances",
        "namespace": "docker",
        "link": "tasks/04-container-instances",
        "checks": [
            {"type": "docker_container", "name": "terraform-webapp"},
            {"type": "docker_container", "name": "terraform-api"},
            {"type": "docker_container", "name": "terraform-redis"}
        ],
        "description": "Deploy Docker containers (like ACI)",
        "objectives": [
            "Docker provider for Terraform",
            "Managing containers without Kubernetes",
            "Container networking",
            "Environment variables and volumes"
        ],
        "services": [
            {"name": "Web App", "port": 8082, "protocol": "http", "description": "Nginx web app"},
            {"name": "API", "port": 8081, "protocol": "http", "path": "/api", "description": "Backend API"},
            {"name": "Redis", "port": 6379, "protocol": "tcp", "description": "Cache (internal)"}
        ]
    },
    {
        "id": 5,
        "name": "Secrets Management",
        "namespace": "vault",
        "link": "tasks/05-secrets-management",
        "checks": [
            {"type": "namespace", "name": "vault"},
            {"type": "deployment", "namespace": "vault", "name": "vault"},
            {"type": "service", "namespace": "vault", "name": "vault"}
        ],
        "description": "Deploy HashiCorp Vault (like Key Vault)",
        "objectives": [
            "Deploying HashiCorp Vault",
            "Managing secrets with Terraform",
            "Secret injection into applications",
            "Vault authentication methods"
        ],
        "services": [
            {"name": "Vault UI", "port": 30820, "protocol": "http", "description": "Secrets management UI"}
        ]
    },
    {
        "id": 6,
        "name": "Persistent Storage",
        "namespace": "storage-demo",
        "link": "tasks/06-persistent-storage",
        "checks": [
            {"type": "namespace", "name": "storage-demo"},
            {"type": "pv", "name": "shared-pv"},
            {"type": "deployment", "namespace": "storage-demo", "name": "postgres"},
            {"type": "deployment", "namespace": "storage-demo", "name": "minio"}
        ],
        "description": "Configure PVs, PVCs, PostgreSQL, and MinIO",
        "objectives": [
            "PersistentVolumes (PV) and PersistentVolumeClaims (PVC)",
            "Storage classes",
            "Volume access modes",
            "StatefulSets for stateful applications",
            "Data persistence across pod restarts"
        ],
        "services": [
            {"name": "MinIO Console", "port": 30900, "protocol": "http", "description": "S3 storage (minioadmin/minioadmin)"},
            {"name": "PostgreSQL", "port": 30543, "protocol": "tcp", "description": "Database (internal)"}
        ]
    },
    {
        "id": 7,
        "name": "Ingress Controller",
        "namespace": "ingress-demo",
        "link": "tasks/07-ingress-controller",
        "checks": [
            {"type": "namespace", "name": "ingress-nginx"},
            {"type": "namespace", "name": "ingress-demo"},
            {"type": "deployment", "namespace": "ingress-nginx", "name": "ingress-nginx-controller"},
            {"type": "ingress", "namespace": "ingress-demo", "name": "path-based-ingress"}
        ],
        "description": "Deploy NGINX Ingress with routing rules",
        "objectives": [
            "Ingress resources and controllers",
            "Path-based routing",
            "Host-based routing",
            "TLS termination basics",
            "Load balancing concepts"
        ],
        "services": [
            {"name": "Ingress /", "port": 30080, "protocol": "http", "description": "App1 (root path)"},
            {"name": "Ingress /api", "port": 30080, "protocol": "http", "path": "/api/", "description": "API service"},
            {"name": "Ingress /app2", "port": 30080, "protocol": "http", "path": "/app2/", "description": "App2 service"}
        ]
    },
    {
        "id": 8,
        "name": "ConfigMaps & Secrets",
        "namespace": "config-demo",
        "link": "tasks/08-configmaps-secrets",
        "checks": [
            {"type": "namespace", "name": "config-demo"},
            {"type": "configmap", "namespace": "config-demo", "name": "app-config"},
            {"type": "secret", "namespace": "config-demo", "name": "db-credentials"},
            {"type": "deployment", "namespace": "config-demo", "name": "nginx-demo"}
        ],
        "description": "Manage configuration with ConfigMaps and Secrets",
        "objectives": [
            "Creating ConfigMaps from literals and files",
            "Creating Kubernetes Secrets",
            "Mounting configs as environment variables",
            "Mounting configs as files",
            "Secret management best practices"
        ],
        "services": [
            {"name": "Nginx Demo", "port": 30880, "protocol": "http", "description": "Configured nginx"},
            {"name": "Nginx Status", "port": 30880, "protocol": "http", "path": "/status", "description": "Status page"}
        ]
    },
    {
        "id": 9,
        "name": "Multi-tier Application",
        "namespace": "multi-tier",
        "link": "tasks/09-multi-tier-app",
        "checks": [
            {"type": "namespace", "name": "multi-tier"},
            {"type": "deployment", "namespace": "multi-tier", "name": "frontend"},
            {"type": "deployment", "namespace": "multi-tier", "name": "backend"},
            {"type": "deployment", "namespace": "multi-tier", "name": "postgres"},
            {"type": "deployment", "namespace": "multi-tier", "name": "redis"}
        ],
        "description": "Deploy complete Frontend + Backend + DB + Cache stack",
        "objectives": [
            "Multi-tier application architecture",
            "Service-to-service communication",
            "Database connectivity",
            "Health checks and readiness probes",
            "Application dependencies"
        ],
        "services": [
            {"name": "Frontend", "port": 30800, "protocol": "http", "description": "React app"},
            {"name": "Backend API", "port": 30801, "protocol": "http", "path": "/health", "description": "API health"},
            {"name": "API Status", "port": 30801, "protocol": "http", "path": "/api/status", "description": "API status"}
        ]
    },
    {
        "id": 10,
        "name": "Helm Deployments",
        "namespace": "helm-demo",
        "link": "tasks/10-helm-deployments",
        "checks": [
            {"type": "namespace", "name": "wordpress"},
            {"type": "namespace", "name": "redis"},
            {"type": "helm_release", "namespace": "wordpress", "name": "wordpress"},
            {"type": "helm_release", "namespace": "redis", "name": "redis"}
        ],
        "description": "Deploy applications using Helm charts",
        "objectives": [
            "Helm provider configuration",
            "Deploying public Helm charts",
            "Customizing Helm values with Terraform",
            "Managing Helm releases",
            "Combining Kubernetes and Helm providers"
        ],
        "services": [
            {"name": "WordPress", "port": 30882, "protocol": "http", "description": "Blog CMS"},
            {"name": "phpMyAdmin", "port": 30881, "protocol": "http", "description": "DB management"},
            {"name": "Redis", "port": 30637, "protocol": "tcp", "description": "Cache (internal)"}
        ]
    }
]

def run_kubectl(args):
    """Run kubectl command and return output - optimized for Pi"""
    try:
        cmd = ["kubectl"] + args
        # Pi4 4GB: Reduced timeout from 10s to 5s
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
        return result.returncode == 0, result.stdout.strip()
    except subprocess.TimeoutExpired:
        return False, "timeout"
    except Exception as e:
        return False, str(e)

def get_persistent_completions():
    """Load completed task IDs from ConfigMap"""
    try:
        success, output = run_kubectl([
            "get", "configmap", COMPLETION_CONFIGMAP,
            "-n", COMPLETION_NAMESPACE,
            "-o", "jsonpath={.data.completed}"
        ])
        if success and output:
            return set(json.loads(output))
    except:
        pass
    return set()

def save_persistent_completion(task_id, completed=True):
    """Save task completion to ConfigMap"""
    try:
        completions = get_persistent_completions()
        if completed:
            completions.add(task_id)
        else:
            completions.discard(task_id)

        completions_json = json.dumps(list(completions))

        # Try to patch existing ConfigMap
        success, _ = run_kubectl([
            "patch", "configmap", COMPLETION_CONFIGMAP,
            "-n", COMPLETION_NAMESPACE,
            "--type", "merge",
            "-p", json.dumps({"data": {"completed": completions_json}})
        ])

        if not success:
            # Create ConfigMap if it doesn't exist
            run_kubectl([
                "create", "configmap", COMPLETION_CONFIGMAP,
                "-n", COMPLETION_NAMESPACE,
                f"--from-literal=completed={completions_json}"
            ])
        return True
    except Exception as e:
        print(f"Error saving completion: {e}")
        return False

def run_docker(args):
    """Run docker command and return output"""
    try:
        cmd = ["docker"] + args
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=10)
        return result.returncode == 0, result.stdout.strip()
    except Exception as e:
        return False, str(e)

def run_helm(args):
    """Run helm command and return output"""
    try:
        cmd = ["helm"] + args
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=10)
        return result.returncode == 0, result.stdout.strip()
    except Exception as e:
        return False, str(e)

def check_resource(check):
    """Check if a specific resource exists"""
    check_type = check.get("type")

    if check_type == "namespace":
        success, _ = run_kubectl(["get", "namespace", check["name"]])
        return success

    elif check_type == "deployment":
        success, output = run_kubectl([
            "get", "deployment", check["name"],
            "-n", check["namespace"],
            "-o", "jsonpath={.status.readyReplicas}"
        ])
        return success and output and int(output) > 0

    elif check_type == "service":
        success, _ = run_kubectl(["get", "service", check["name"], "-n", check["namespace"]])
        return success

    elif check_type == "pvc":
        success, output = run_kubectl([
            "get", "pvc", check["name"],
            "-n", check["namespace"],
            "-o", "jsonpath={.status.phase}"
        ])
        return success and output == "Bound"

    elif check_type == "pv":
        success, _ = run_kubectl(["get", "pv", check["name"]])
        return success

    elif check_type == "configmap":
        success, _ = run_kubectl(["get", "configmap", check["name"], "-n", check["namespace"]])
        return success

    elif check_type == "secret":
        success, _ = run_kubectl(["get", "secret", check["name"], "-n", check["namespace"]])
        return success

    elif check_type == "ingress":
        success, _ = run_kubectl(["get", "ingress", check["name"], "-n", check["namespace"]])
        return success

    elif check_type == "docker_container":
        success, output = run_docker(["ps", "--filter", f"name={check['name']}", "--format", "{{.Names}}"])
        return success and check["name"] in output

    elif check_type == "helm_release":
        success, output = run_helm(["list", "-n", check["namespace"], "-o", "json"])
        if success and output:
            try:
                releases = json.loads(output)
                return any(r.get("name") == check["name"] for r in releases)
            except:
                pass
        return False

    return False

def get_task_status(task):
    """Get completion status for a task"""
    checks = task.get("checks", [])
    if not checks:
        return 0, []

    results = []
    passed = 0

    for check in checks:
        is_passed = check_resource(check)
        results.append({
            "check": f"{check.get('type')}: {check.get('name', '')}",
            "passed": is_passed
        })
        if is_passed:
            passed += 1

    percentage = int((passed / len(checks)) * 100)
    return percentage, results

def get_all_progress():
    """Get progress for all tasks - with caching and persistent completion tracking"""
    global _cache

    # Pi4 4GB: Return cached result if still valid
    cache_key = 'all_progress'
    if cache_key in _cache:
        cached_time, cached_result = _cache[cache_key]
        if time.time() - cached_time < CACHE_TTL:
            return cached_result

    # Load persistent completions (tasks that were completed even if now destroyed)
    persistent_completions = get_persistent_completions()

    tasks_status = []
    total_percentage = 0

    for task in TASKS:
        percentage, checks = get_task_status(task)
        task_id = task["id"]

        # If task currently passes all checks, save to persistent storage
        if percentage == 100:
            if task_id not in persistent_completions:
                save_persistent_completion(task_id, True)
                persistent_completions.add(task_id)

        # Task is "completed" if: currently 100% OR was previously completed
        is_completed = (percentage == 100) or (task_id in persistent_completions)
        was_previously_completed = task_id in persistent_completions and percentage < 100
        # Build service URLs with PI_IP
        services = []
        for svc in task.get("services", []):
            path = svc.get("path", "")
            if svc["protocol"] == "http":
                url = f"http://{PI_IP}:{svc['port']}{path}"
            else:
                url = f"{PI_IP}:{svc['port']}"
            services.append({
                "name": svc["name"],
                "url": url,
                "protocol": svc["protocol"],
                "description": svc.get("description", ""),
                "port": svc["port"]
            })

        # For display: show 100% if previously completed
        display_percentage = 100 if is_completed else percentage

        tasks_status.append({
            "id": task["id"],
            "name": task["name"],
            "description": task["description"],
            "link": task.get("link", ""),
            "objectives": task.get("objectives", []),
            "services": services,
            "percentage": display_percentage,
            "current_percentage": percentage,  # Actual current state
            "checks": checks,
            "completed": is_completed,
            "was_completed": was_previously_completed,  # For UI indication
            "resources_destroyed": was_previously_completed  # Resources exist?
        })
        total_percentage += display_percentage

    overall = int(total_percentage / len(TASKS))
    completed_count = sum(1 for t in tasks_status if t["completed"])

    result = {
        "overall_percentage": overall,
        "completed_tasks": completed_count,
        "total_tasks": len(TASKS),
        "tasks": tasks_status,
        "all_completed": completed_count == len(TASKS),
        "pi_ip": PI_IP,
        "cached_at": datetime.now().strftime('%H:%M:%S')
    }

    # Pi4 4GB: Cache the result
    _cache['all_progress'] = (time.time(), result)
    return result

def generate_certificate_id(name):
    """Generate a unique certificate ID"""
    data = f"{name}-{datetime.now().strftime('%Y%m%d')}-terraform-homelab"
    return hashlib.sha256(data.encode()).hexdigest()[:12].upper()

# HTML Template for main dashboard
HTML_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Terraform Learning Progress</title>
    <style>
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
            min-height: 100vh;
            color: #fff;
            padding: 20px;
        }
        .container {
            max-width: 1000px;
            margin: 0 auto;
        }
        h1 {
            text-align: center;
            margin-bottom: 10px;
            font-size: 2.5em;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }
        .subtitle {
            text-align: center;
            color: #888;
            margin-bottom: 30px;
        }
        .overall-progress {
            background: rgba(255,255,255,0.1);
            border-radius: 20px;
            padding: 30px;
            margin-bottom: 30px;
            text-align: center;
        }
        .overall-percentage {
            font-size: 4em;
            font-weight: bold;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }
        .progress-bar-container {
            background: rgba(0,0,0,0.3);
            border-radius: 10px;
            height: 30px;
            margin: 20px 0;
            overflow: hidden;
        }
        .progress-bar {
            height: 100%;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            border-radius: 10px;
            transition: width 0.5s ease;
        }
        .stats {
            display: flex;
            justify-content: center;
            gap: 40px;
            margin-top: 20px;
        }
        .stat {
            text-align: center;
        }
        .stat-value {
            font-size: 2em;
            font-weight: bold;
            color: #00d4ff;
        }
        .stat-label {
            color: #888;
            font-size: 0.9em;
        }
        .certificate-banner {
            background: linear-gradient(90deg, #ffd700, #ff8c00);
            color: #000;
            padding: 20px;
            border-radius: 15px;
            text-align: center;
            margin: 20px 0;
            animation: pulse 2s infinite;
        }
        @keyframes pulse {
            0%, 100% { transform: scale(1); }
            50% { transform: scale(1.02); }
        }
        .certificate-banner h2 {
            margin-bottom: 10px;
        }
        .certificate-btn {
            background: #1a1a2e;
            color: #ffd700;
            border: none;
            padding: 15px 40px;
            border-radius: 30px;
            font-size: 1.1em;
            cursor: pointer;
            margin-top: 10px;
            transition: transform 0.3s, box-shadow 0.3s;
        }
        .certificate-btn:hover {
            transform: scale(1.05);
            box-shadow: 0 5px 20px rgba(0,0,0,0.3);
        }
        .tasks-grid {
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
            gap: 20px;
        }
        .task-card {
            background: rgba(255,255,255,0.05);
            border-radius: 15px;
            padding: 20px;
            border: 1px solid rgba(255,255,255,0.1);
            transition: transform 0.3s, box-shadow 0.3s;
        }
        .task-card:hover {
            transform: translateY(-5px);
            box-shadow: 0 10px 30px rgba(0,212,255,0.2);
        }
        .task-card.completed {
            border-color: #00d4ff;
            background: rgba(0,212,255,0.1);
        }
        .task-card.completed.resources-destroyed {
            border-color: #9b59b6;
            background: rgba(155,89,182,0.1);
            border-style: dashed;
        }
        .destroyed-badge {
            display: inline-block;
            background: #9b59b6;
            color: white;
            font-size: 0.65em;
            padding: 2px 8px;
            border-radius: 10px;
            margin-left: 8px;
            vertical-align: middle;
        }
        .task-header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 10px;
        }
        .task-number {
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            color: #fff;
            width: 35px;
            height: 35px;
            border-radius: 50%;
            display: flex;
            align-items: center;
            justify-content: center;
            font-weight: bold;
        }
        .task-percentage {
            font-size: 1.5em;
            font-weight: bold;
        }
        .task-percentage.complete { color: #00d4ff; }
        .task-percentage.partial { color: #ffd700; }
        .task-percentage.none { color: #ff6b6b; }
        .task-name {
            font-size: 1.1em;
            margin-bottom: 5px;
        }
        .task-description {
            color: #888;
            font-size: 0.85em;
            margin-bottom: 15px;
        }
        .task-progress-bar {
            background: rgba(0,0,0,0.3);
            border-radius: 5px;
            height: 8px;
            overflow: hidden;
        }
        .task-progress-fill {
            height: 100%;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            transition: width 0.5s ease;
        }
        .task-progress-fill.partial {
            background: linear-gradient(90deg, #ffd700, #ff8c00);
        }
        .task-progress-fill.none {
            background: #ff6b6b;
        }
        .checks-list {
            margin-top: 15px;
            font-size: 0.8em;
        }
        .check-item {
            display: flex;
            align-items: center;
            gap: 8px;
            padding: 3px 0;
            color: #aaa;
        }
        .check-icon { font-size: 1.1em; }
        .check-icon.pass { color: #00d4ff; }
        .check-icon.fail { color: #ff6b6b; }
        .objectives-section {
            margin-top: 15px;
            padding-top: 15px;
            border-top: 1px solid rgba(255,255,255,0.1);
        }
        .objectives-title {
            font-size: 0.75em;
            color: #7b2cbf;
            text-transform: uppercase;
            letter-spacing: 1px;
            margin-bottom: 8px;
            font-weight: bold;
        }
        .objectives-list {
            list-style: none;
            padding: 0;
            margin: 0;
        }
        .objectives-list li {
            font-size: 0.8em;
            color: #aaa;
            padding: 3px 0;
            padding-left: 15px;
            position: relative;
        }
        .objectives-list li:before {
            content: "→";
            position: absolute;
            left: 0;
            color: #00d4ff;
        }
        .objectives-list li.achieved {
            color: #00d4ff;
        }
        .objectives-list li.achieved:before {
            content: "✓";
            color: #00d4ff;
        }
        .task-link-info {
            margin-top: 12px;
            padding: 8px 12px;
            background: rgba(0,0,0,0.2);
            border-radius: 8px;
            font-size: 0.75em;
        }
        .task-path {
            color: #00d4ff;
            font-family: monospace;
        }
        .services-section {
            margin-top: 15px;
            padding-top: 15px;
            border-top: 1px solid rgba(255,255,255,0.1);
        }
        .services-title {
            font-size: 0.75em;
            color: #00d4ff;
            text-transform: uppercase;
            letter-spacing: 1px;
            margin-bottom: 10px;
            font-weight: bold;
        }
        .services-grid {
            display: flex;
            flex-wrap: wrap;
            gap: 8px;
        }
        .service-link {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 6px 12px;
            background: rgba(0,212,255,0.1);
            border: 1px solid rgba(0,212,255,0.3);
            border-radius: 20px;
            color: #00d4ff;
            text-decoration: none;
            font-size: 0.8em;
            transition: all 0.3s;
        }
        .service-link:hover {
            background: rgba(0,212,255,0.25);
            border-color: #00d4ff;
            transform: translateY(-2px);
        }
        .service-link.tcp {
            background: rgba(255,255,255,0.05);
            border-color: rgba(255,255,255,0.2);
            color: #888;
            cursor: default;
        }
        .service-link.tcp:hover {
            transform: none;
        }
        .service-icon {
            font-size: 1em;
        }
        .service-name {
            font-weight: 500;
        }
        .service-port {
            font-size: 0.85em;
            color: #888;
            font-family: monospace;
        }
        .service-desc {
            display: block;
            font-size: 0.7em;
            color: #666;
            margin-top: 2px;
        }
        .refresh-btn {
            position: fixed;
            bottom: 30px;
            right: 30px;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            color: #fff;
            border: none;
            padding: 15px 30px;
            border-radius: 30px;
            font-size: 1em;
            cursor: pointer;
            box-shadow: 0 5px 20px rgba(0,212,255,0.4);
            transition: transform 0.3s;
        }
        .refresh-btn:hover {
            transform: scale(1.05);
        }
        .cli-hint {
            text-align: center;
            margin-top: 30px;
            padding: 20px;
            background: rgba(0,0,0,0.2);
            border-radius: 10px;
            color: #888;
        }
        .cli-hint code {
            background: rgba(0,212,255,0.2);
            padding: 5px 10px;
            border-radius: 5px;
            color: #00d4ff;
        }
        .loading-overlay {
            display: none;
            position: fixed;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            background: rgba(0,0,0,0.5);
            z-index: 1000;
            justify-content: center;
            align-items: center;
        }
        .loading-overlay.active { display: flex; }
        .spinner {
            width: 50px;
            height: 50px;
            border: 4px solid rgba(255,255,255,0.3);
            border-top-color: #00d4ff;
            border-radius: 50%;
            animation: spin 1s linear infinite;
        }
        @keyframes spin { to { transform: rotate(360deg); } }
        .last-update {
            text-align: center;
            color: #666;
            font-size: 0.8em;
            margin-top: 10px;
        }
        .refresh-btn.loading {
            opacity: 0.6;
            pointer-events: none;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>Terraform Learning Progress</h1>
        <p class="subtitle">Raspberry Pi Homelab - 10 Practice Tasks</p>

        {% if progress.all_completed %}
        <div class="certificate-banner">
            <h2>🎉 CONGRATULATIONS! 🎉</h2>
            <p>You have completed all 10 Terraform tasks!</p>
            <button class="certificate-btn" onclick="window.location.href='/certificate'">
                🏆 Get Your Certificate
            </button>
        </div>
        {% endif %}

        <div class="overall-progress">
            <div class="overall-percentage">{{ progress.overall_percentage }}%</div>
            <div class="progress-bar-container">
                <div class="progress-bar" style="width: {{ progress.overall_percentage }}%"></div>
            </div>
            <div class="stats">
                <div class="stat">
                    <div class="stat-value">{{ progress.completed_tasks }}</div>
                    <div class="stat-label">Completed</div>
                </div>
                <div class="stat">
                    <div class="stat-value">{{ progress.total_tasks - progress.completed_tasks }}</div>
                    <div class="stat-label">Remaining</div>
                </div>
                <div class="stat">
                    <div class="stat-value">{{ progress.total_tasks }}</div>
                    <div class="stat-label">Total Tasks</div>
                </div>
            </div>
        </div>

        <div class="tasks-grid">
            {% for task in progress.tasks %}
            <div class="task-card {% if task.completed %}completed{% endif %}{% if task.resources_destroyed %} resources-destroyed{% endif %}">
                <div class="task-header">
                    <div class="task-number">{{ task.id }}</div>
                    <div class="task-percentage {% if task.percentage == 100 %}complete{% elif task.percentage > 0 %}partial{% else %}none{% endif %}">
                        {{ task.percentage }}%
                        {% if task.resources_destroyed %}<span class="destroyed-badge">SAVED</span>{% endif %}
                    </div>
                </div>
                <div class="task-name">{{ task.name }}</div>
                <div class="task-description">{{ task.description }}</div>
                <div class="task-progress-bar">
                    <div class="task-progress-fill {% if task.percentage == 100 %}{% elif task.percentage > 0 %}partial{% else %}none{% endif %}"
                         style="width: {{ task.percentage }}%"></div>
                </div>
                <div class="checks-list">
                    {% for check in task.checks %}
                    <div class="check-item">
                        <span class="check-icon {% if check.passed %}pass{% else %}fail{% endif %}">
                            {% if check.passed %}✓{% else %}✗{% endif %}
                        </span>
                        {{ check.check }}
                    </div>
                    {% endfor %}
                </div>
                {% if task.objectives %}
                <div class="objectives-section">
                    <div class="objectives-title">Learning Objectives</div>
                    <ul class="objectives-list">
                        {% for objective in task.objectives %}
                        <li class="{% if task.completed %}achieved{% endif %}">{{ objective }}</li>
                        {% endfor %}
                    </ul>
                </div>
                {% endif %}
                {% if task.services %}
                <div class="services-section">
                    <div class="services-title">Services & Resources</div>
                    <div class="services-grid">
                        {% for service in task.services %}
                        {% if service.protocol == 'http' %}
                        <a href="{{ service.url }}" target="_blank" class="service-link" title="{{ service.description }}">
                            <span class="service-icon">🔗</span>
                            <span class="service-name">{{ service.name }}</span>
                            <span class="service-port">:{{ service.port }}</span>
                        </a>
                        {% else %}
                        <span class="service-link tcp" title="{{ service.description }} (TCP - not clickable)">
                            <span class="service-icon">📡</span>
                            <span class="service-name">{{ service.name }}</span>
                            <span class="service-port">:{{ service.port }}</span>
                        </span>
                        {% endif %}
                        {% endfor %}
                    </div>
                </div>
                {% endif %}
                {% if task.link %}
                <div class="task-link-info">
                    <span class="task-path">📁 {{ task.link }}</span>
                </div>
                {% endif %}
            </div>
            {% endfor %}
        </div>

        <div class="cli-hint">
            SSH to Raspberry Pi and run: <code>terraform-progress</code> for CLI view
            <br><br>
            <small style="color: #666;">
                💾 <strong>RAM-Saving Mode:</strong> Tasks showing <span style="color: #9b59b6;">SAVED</span> were completed and can be safely destroyed with <code>terraform destroy</code> to free RAM.
                <br>Your completion status is preserved and counts toward the certificate.
            </small>
        </div>
    </div>

    <button class="refresh-btn" onclick="location.reload()">↻ Refresh</button>

    <script>
        // Pi4 4GB: Auto-refresh every 60 seconds (reduced from 30s)
        setTimeout(() => location.reload(), 60000);
    </script>
</body>
</html>
"""

# Certificate Page Template
CERTIFICATE_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Certificate of Completion - Terraform Homelab</title>
    <style>
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Georgia', serif;
            background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
            min-height: 100vh;
            padding: 20px;
            display: flex;
            flex-direction: column;
            align-items: center;
        }

        .name-form {
            background: rgba(255,255,255,0.1);
            padding: 30px;
            border-radius: 15px;
            margin-bottom: 30px;
            text-align: center;
            color: #fff;
        }
        .name-form h2 {
            margin-bottom: 20px;
            color: #00d4ff;
        }
        .name-form input {
            padding: 15px 20px;
            font-size: 1.2em;
            border: 2px solid #00d4ff;
            border-radius: 10px;
            background: rgba(0,0,0,0.3);
            color: #fff;
            width: 300px;
            text-align: center;
        }
        .name-form input::placeholder {
            color: #888;
        }
        .name-form button {
            margin-left: 10px;
            padding: 15px 30px;
            font-size: 1.1em;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            color: #fff;
            border: none;
            border-radius: 10px;
            cursor: pointer;
            transition: transform 0.3s;
        }
        .name-form button:hover {
            transform: scale(1.05);
        }

        .certificate-container {
            display: {% if name %}block{% else %}none{% endif %};
        }

        .certificate {
            width: 900px;
            height: 650px;
            background: linear-gradient(135deg, #fffef0 0%, #fff8dc 100%);
            border: 20px solid transparent;
            border-image: linear-gradient(135deg, #d4af37, #f4e4bc, #d4af37) 1;
            padding: 40px;
            position: relative;
            box-shadow: 0 20px 60px rgba(0,0,0,0.4);
        }

        .certificate-inner {
            border: 3px solid #d4af37;
            height: 100%;
            padding: 30px;
            position: relative;
        }

        .corner-decoration {
            position: absolute;
            width: 60px;
            height: 60px;
            border: 3px solid #d4af37;
        }
        .corner-decoration.top-left { top: 10px; left: 10px; border-right: none; border-bottom: none; }
        .corner-decoration.top-right { top: 10px; right: 10px; border-left: none; border-bottom: none; }
        .corner-decoration.bottom-left { bottom: 10px; left: 10px; border-right: none; border-top: none; }
        .corner-decoration.bottom-right { bottom: 10px; right: 10px; border-left: none; border-top: none; }

        .certificate-header {
            text-align: center;
            margin-bottom: 20px;
        }

        .certificate-logo {
            font-size: 3em;
            margin-bottom: 10px;
        }

        .certificate-title {
            font-size: 2.5em;
            color: #2c3e50;
            font-weight: bold;
            text-transform: uppercase;
            letter-spacing: 5px;
            margin-bottom: 5px;
        }

        .certificate-subtitle {
            font-size: 1.2em;
            color: #7f8c8d;
            letter-spacing: 3px;
        }

        .certificate-body {
            text-align: center;
            margin: 30px 0;
        }

        .presented-to {
            font-size: 1.1em;
            color: #7f8c8d;
            margin-bottom: 15px;
        }

        .recipient-name {
            font-size: 2.8em;
            color: #2c3e50;
            font-family: 'Brush Script MT', cursive;
            border-bottom: 2px solid #d4af37;
            display: inline-block;
            padding: 0 30px 10px;
            margin-bottom: 20px;
        }

        .certificate-text {
            font-size: 1.1em;
            color: #34495e;
            line-height: 1.8;
            max-width: 600px;
            margin: 0 auto;
        }

        .skills-list {
            display: flex;
            flex-wrap: wrap;
            justify-content: center;
            gap: 10px;
            margin: 20px 0;
        }

        .skill-badge {
            background: linear-gradient(135deg, #3498db, #2980b9);
            color: #fff;
            padding: 5px 15px;
            border-radius: 20px;
            font-size: 0.85em;
        }

        .certificate-footer {
            display: flex;
            justify-content: space-between;
            align-items: flex-end;
            margin-top: 30px;
            padding-top: 20px;
        }

        .signature-block {
            text-align: center;
            width: 200px;
        }

        .signature-line {
            border-top: 2px solid #2c3e50;
            margin-bottom: 5px;
            padding-top: 10px;
        }

        .signature-title {
            font-size: 0.9em;
            color: #7f8c8d;
        }

        .date-block {
            text-align: center;
        }

        .date-value {
            font-size: 1.1em;
            color: #2c3e50;
            font-weight: bold;
        }

        .certificate-id {
            font-size: 0.8em;
            color: #95a5a6;
            margin-top: 5px;
        }

        .seal {
            width: 100px;
            height: 100px;
            border: 3px solid #d4af37;
            border-radius: 50%;
            display: flex;
            flex-direction: column;
            align-items: center;
            justify-content: center;
            background: linear-gradient(135deg, #f9f3e3, #fffef0);
        }

        .seal-text {
            font-size: 0.7em;
            color: #d4af37;
            font-weight: bold;
            text-transform: uppercase;
        }

        .seal-icon {
            font-size: 2em;
        }

        .actions {
            margin-top: 30px;
            text-align: center;
        }

        .actions button {
            padding: 15px 40px;
            font-size: 1.1em;
            margin: 0 10px;
            border: none;
            border-radius: 10px;
            cursor: pointer;
            transition: transform 0.3s;
        }

        .actions button:hover {
            transform: scale(1.05);
        }

        .print-btn {
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            color: #fff;
        }

        .back-btn {
            background: rgba(255,255,255,0.2);
            color: #fff;
            border: 2px solid #fff !important;
        }

        @media print {
            body {
                background: #fff;
                padding: 0;
            }
            .name-form, .actions, .back-btn {
                display: none !important;
            }
            .certificate-container {
                display: block !important;
            }
            .certificate {
                box-shadow: none;
                margin: 0;
            }
        }
    </style>
</head>
<body>
    {% if not name %}
    <div class="name-form">
        <h2>🏆 Generate Your Certificate</h2>
        <p style="margin-bottom: 20px; color: #888;">Enter your name to generate your personalized certificate</p>
        <form method="GET" action="/certificate">
            <input type="text" name="name" placeholder="Enter your full name" required autofocus>
            <button type="submit">Generate Certificate</button>
        </form>
    </div>
    {% endif %}

    <div class="certificate-container">
        <div class="certificate" id="certificate">
            <div class="certificate-inner">
                <div class="corner-decoration top-left"></div>
                <div class="corner-decoration top-right"></div>
                <div class="corner-decoration bottom-left"></div>
                <div class="corner-decoration bottom-right"></div>

                <div class="certificate-header">
                    <div class="certificate-logo">🏗️</div>
                    <div class="certificate-title">Certificate of Completion</div>
                    <div class="certificate-subtitle">Terraform Homelab Training</div>
                </div>

                <div class="certificate-body">
                    <div class="presented-to">This certificate is proudly presented to</div>
                    <div class="recipient-name">{{ name or "Your Name" }}</div>

                    <div class="certificate-text">
                        For successfully completing <strong>all 10 Terraform practice tasks</strong>
                        in the Raspberry Pi Homelab training program, demonstrating proficiency in
                        Infrastructure as Code principles and Kubernetes orchestration.
                    </div>

                    <div class="skills-list">
                        <span class="skill-badge">Kubernetes</span>
                        <span class="skill-badge">Docker</span>
                        <span class="skill-badge">Terraform</span>
                        <span class="skill-badge">Helm</span>
                        <span class="skill-badge">Monitoring</span>
                        <span class="skill-badge">Secrets Management</span>
                        <span class="skill-badge">Ingress</span>
                        <span class="skill-badge">Storage</span>
                    </div>
                </div>

                <div class="certificate-footer">
                    <div class="signature-block">
                        <div class="signature-line">Terraform Homelab</div>
                        <div class="signature-title">Training Program</div>
                    </div>

                    <div class="seal">
                        <div class="seal-icon">✓</div>
                        <div class="seal-text">Verified</div>
                    </div>

                    <div class="date-block">
                        <div class="date-value">{{ date }}</div>
                        <div class="signature-title">Date of Completion</div>
                        <div class="certificate-id">ID: {{ cert_id }}</div>
                    </div>
                </div>
            </div>
        </div>

        <div class="actions">
            <button class="print-btn" onclick="window.print()">🖨️ Print Certificate</button>
            <button class="back-btn" onclick="window.location.href='/'">← Back to Dashboard</button>
        </div>
    </div>
</body>
</html>
"""

# Not Eligible Page Template
NOT_ELIGIBLE_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Certificate - Not Yet Eligible</title>
    <style>
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
            min-height: 100vh;
            color: #fff;
            display: flex;
            align-items: center;
            justify-content: center;
        }
        .container {
            text-align: center;
            padding: 50px;
            background: rgba(255,255,255,0.1);
            border-radius: 20px;
            max-width: 500px;
        }
        .icon {
            font-size: 4em;
            margin-bottom: 20px;
        }
        h1 {
            margin-bottom: 20px;
            color: #ffd700;
        }
        p {
            color: #888;
            margin-bottom: 20px;
            line-height: 1.6;
        }
        .progress-info {
            background: rgba(0,0,0,0.3);
            padding: 20px;
            border-radius: 10px;
            margin: 20px 0;
        }
        .progress-value {
            font-size: 3em;
            font-weight: bold;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
        }
        .btn {
            display: inline-block;
            padding: 15px 40px;
            background: linear-gradient(90deg, #00d4ff, #7b2cbf);
            color: #fff;
            text-decoration: none;
            border-radius: 30px;
            font-size: 1.1em;
            transition: transform 0.3s;
        }
        .btn:hover {
            transform: scale(1.05);
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="icon">🔒</div>
        <h1>Certificate Locked</h1>
        <p>Complete all 10 tasks to unlock your certificate of completion!</p>

        <div class="progress-info">
            <div class="progress-value">{{ progress.completed_tasks }}/{{ progress.total_tasks }}</div>
            <p style="margin: 10px 0 0 0;">Tasks Completed</p>
        </div>

        <p>Keep going! You're {{ progress.overall_percentage }}% of the way there!</p>

        <a href="/" class="btn">← Back to Dashboard</a>
    </div>
</body>
</html>
"""

@app.route('/')
def index():
    progress = get_all_progress()
    return render_template_string(HTML_TEMPLATE, progress=progress)

@app.route('/certificate')
def certificate():
    progress = get_all_progress()

    # Check if all tasks are completed
    if not progress['all_completed']:
        return render_template_string(NOT_ELIGIBLE_TEMPLATE, progress=progress)

    name = request.args.get('name', '').strip()
    date = datetime.now().strftime('%B %d, %Y')
    cert_id = generate_certificate_id(name) if name else ''

    return render_template_string(
        CERTIFICATE_TEMPLATE,
        name=name,
        date=date,
        cert_id=cert_id,
        progress=progress
    )

@app.route('/api/progress')
def api_progress():
    return jsonify(get_all_progress())

@app.route('/api/health')
def health():
    return jsonify({"status": "healthy"})

@app.route('/api/certificate')
def api_certificate():
    progress = get_all_progress()
    name = request.args.get('name', 'Graduate')

    if progress['all_completed']:
        return jsonify({
            "eligible": True,
            "name": name,
            "date": datetime.now().strftime('%B %d, %Y'),
            "certificate_id": generate_certificate_id(name),
            "tasks_completed": progress['completed_tasks'],
            "certificate_url": f"/certificate?name={name}"
        })
    else:
        return jsonify({
            "eligible": False,
            "completed_tasks": progress['completed_tasks'],
            "total_tasks": progress['total_tasks'],
            "percentage": progress['overall_percentage']
        })

@app.route('/api/completions')
def api_completions():
    """Get list of persistently completed task IDs"""
    completions = get_persistent_completions()
    return jsonify({
        "completed_task_ids": list(completions),
        "count": len(completions)
    })

@app.route('/api/complete/<int:task_id>', methods=['POST'])
def api_mark_complete(task_id):
    """Manually mark a task as completed (persists even after terraform destroy)"""
    if task_id < 1 or task_id > 10:
        return jsonify({"error": "Invalid task ID. Must be 1-10."}), 400

    # Clear cache to force refresh
    global _cache
    _cache.clear()

    success = save_persistent_completion(task_id, True)
    if success:
        return jsonify({
            "success": True,
            "message": f"Task {task_id} marked as completed",
            "task_id": task_id
        })
    else:
        return jsonify({"error": "Failed to save completion"}), 500

@app.route('/api/reset/<int:task_id>', methods=['POST'])
def api_reset_task(task_id):
    """Reset a task's completion status (remove from persistent storage)"""
    if task_id < 1 or task_id > 10:
        return jsonify({"error": "Invalid task ID. Must be 1-10."}), 400

    # Clear cache to force refresh
    global _cache
    _cache.clear()

    success = save_persistent_completion(task_id, False)
    if success:
        return jsonify({
            "success": True,
            "message": f"Task {task_id} completion reset",
            "task_id": task_id
        })
    else:
        return jsonify({"error": "Failed to reset completion"}), 500

@app.route('/api/reset-all', methods=['POST'])
def api_reset_all():
    """Reset all task completions (start fresh)"""
    global _cache
    _cache.clear()

    try:
        # Delete the ConfigMap
        run_kubectl([
            "delete", "configmap", COMPLETION_CONFIGMAP,
            "-n", COMPLETION_NAMESPACE,
            "--ignore-not-found"
        ])
        return jsonify({
            "success": True,
            "message": "All completions reset"
        })
    except Exception as e:
        return jsonify({"error": str(e)}), 500

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 8080))
    app.run(host='0.0.0.0', port=port, debug=False)
