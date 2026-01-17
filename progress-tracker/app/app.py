#!/usr/bin/env python3
"""
Terraform Learning Progress Tracker
Tracks completion of 10 Terraform practice tasks on Raspberry Pi
"""

import os
import json
import subprocess
import hashlib
from datetime import datetime
from flask import Flask, jsonify, render_template_string, request

app = Flask(__name__)

# Task definitions with their verification criteria
TASKS = [
    {
        "id": 1,
        "name": "Basic Kubernetes Deployment",
        "namespace": "task01-basic",
        "checks": [
            {"type": "namespace", "name": "task01-basic"},
            {"type": "deployment", "namespace": "task01-basic", "name": "nginx"},
            {"type": "service", "namespace": "task01-basic", "name": "nginx"}
        ],
        "description": "Deploy nginx to K3s with NodePort service"
    },
    {
        "id": 2,
        "name": "Monitoring Stack",
        "namespace": "monitoring",
        "checks": [
            {"type": "namespace", "name": "monitoring"},
            {"type": "deployment", "namespace": "monitoring", "name": "prometheus"},
            {"type": "deployment", "namespace": "monitoring", "name": "grafana"}
        ],
        "description": "Deploy Prometheus and Grafana for monitoring"
    },
    {
        "id": 3,
        "name": "Local Docker Registry",
        "namespace": "registry",
        "checks": [
            {"type": "namespace", "name": "registry"},
            {"type": "deployment", "namespace": "registry", "name": "registry"},
            {"type": "pvc", "namespace": "registry", "name": "registry-pvc"}
        ],
        "description": "Set up private Docker registry (like ACR)"
    },
    {
        "id": 4,
        "name": "Container Instances",
        "namespace": "docker",
        "checks": [
            {"type": "docker_container", "name": "terraform-webapp"},
            {"type": "docker_container", "name": "terraform-api"},
            {"type": "docker_container", "name": "terraform-redis"}
        ],
        "description": "Deploy Docker containers (like ACI)"
    },
    {
        "id": 5,
        "name": "Secrets Management",
        "namespace": "vault",
        "checks": [
            {"type": "namespace", "name": "vault"},
            {"type": "deployment", "namespace": "vault", "name": "vault"},
            {"type": "service", "namespace": "vault", "name": "vault"}
        ],
        "description": "Deploy HashiCorp Vault (like Key Vault)"
    },
    {
        "id": 6,
        "name": "Persistent Storage",
        "namespace": "storage-demo",
        "checks": [
            {"type": "namespace", "name": "storage-demo"},
            {"type": "pv", "name": "shared-pv"},
            {"type": "deployment", "namespace": "storage-demo", "name": "postgres"},
            {"type": "deployment", "namespace": "storage-demo", "name": "minio"}
        ],
        "description": "Configure PVs, PVCs, PostgreSQL, and MinIO"
    },
    {
        "id": 7,
        "name": "Ingress Controller",
        "namespace": "ingress-demo",
        "checks": [
            {"type": "namespace", "name": "ingress-nginx"},
            {"type": "namespace", "name": "ingress-demo"},
            {"type": "deployment", "namespace": "ingress-nginx", "name": "ingress-nginx-controller"},
            {"type": "ingress", "namespace": "ingress-demo", "name": "path-based-ingress"}
        ],
        "description": "Deploy NGINX Ingress with routing rules"
    },
    {
        "id": 8,
        "name": "ConfigMaps & Secrets",
        "namespace": "config-demo",
        "checks": [
            {"type": "namespace", "name": "config-demo"},
            {"type": "configmap", "namespace": "config-demo", "name": "app-config"},
            {"type": "secret", "namespace": "config-demo", "name": "db-credentials"},
            {"type": "deployment", "namespace": "config-demo", "name": "nginx-demo"}
        ],
        "description": "Manage configuration with ConfigMaps and Secrets"
    },
    {
        "id": 9,
        "name": "Multi-tier Application",
        "namespace": "multi-tier",
        "checks": [
            {"type": "namespace", "name": "multi-tier"},
            {"type": "deployment", "namespace": "multi-tier", "name": "frontend"},
            {"type": "deployment", "namespace": "multi-tier", "name": "backend"},
            {"type": "deployment", "namespace": "multi-tier", "name": "postgres"},
            {"type": "deployment", "namespace": "multi-tier", "name": "redis"}
        ],
        "description": "Deploy complete Frontend + Backend + DB + Cache stack"
    },
    {
        "id": 10,
        "name": "Helm Deployments",
        "namespace": "helm-demo",
        "checks": [
            {"type": "namespace", "name": "wordpress"},
            {"type": "namespace", "name": "redis"},
            {"type": "helm_release", "namespace": "wordpress", "name": "wordpress"},
            {"type": "helm_release", "namespace": "redis", "name": "redis"}
        ],
        "description": "Deploy applications using Helm charts"
    }
]

def run_kubectl(args):
    """Run kubectl command and return output"""
    try:
        cmd = ["kubectl"] + args
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=10)
        return result.returncode == 0, result.stdout.strip()
    except Exception as e:
        return False, str(e)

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
    """Get progress for all tasks"""
    tasks_status = []
    total_percentage = 0

    for task in TASKS:
        percentage, checks = get_task_status(task)
        tasks_status.append({
            "id": task["id"],
            "name": task["name"],
            "description": task["description"],
            "percentage": percentage,
            "checks": checks,
            "completed": percentage == 100
        })
        total_percentage += percentage

    overall = int(total_percentage / len(TASKS))
    completed_count = sum(1 for t in tasks_status if t["completed"])

    return {
        "overall_percentage": overall,
        "completed_tasks": completed_count,
        "total_tasks": len(TASKS),
        "tasks": tasks_status,
        "all_completed": completed_count == len(TASKS)
    }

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
            <div class="task-card {% if task.completed %}completed{% endif %}">
                <div class="task-header">
                    <div class="task-number">{{ task.id }}</div>
                    <div class="task-percentage {% if task.percentage == 100 %}complete{% elif task.percentage > 0 %}partial{% else %}none{% endif %}">
                        {{ task.percentage }}%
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
            </div>
            {% endfor %}
        </div>

        <div class="cli-hint">
            SSH to Raspberry Pi and run: <code>terraform-progress</code> for CLI view
        </div>
    </div>

    <button class="refresh-btn" onclick="location.reload()">↻ Refresh</button>

    <script>
        // Auto-refresh every 30 seconds
        setTimeout(() => location.reload(), 30000);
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

if __name__ == '__main__':
    port = int(os.environ.get('PORT', 8080))
    app.run(host='0.0.0.0', port=port, debug=False)
