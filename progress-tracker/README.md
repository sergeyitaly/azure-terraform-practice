# Terraform Learning Progress Tracker

Track your progress through the 10 Terraform practice tasks with a web dashboard and CLI tool.

## Features

- **Web Dashboard** - Beautiful progress visualization at `http://192.168.1.17:30999`
- **CLI Tool** - Terminal-based progress view via `terraform-progress` command
- **Auto-detection** - Automatically checks deployed K8s resources, Docker containers, and Helm releases
- **Real-time** - Refresh to see updated progress as you complete tasks
- **Certificate** - Get a printable certificate when you complete all 10 tasks!

## Screenshots

### Web Dashboard
```
╔══════════════════════════════════════════════════════════════════╗
║         TERRAFORM LEARNING PROGRESS - RASPBERRY PI LAB           ║
╚══════════════════════════════════════════════════════════════════╝

                         30%
    [████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░]

    ✓ Completed: 3/10 tasks
    ○ Remaining: 7/10 tasks
```

### CLI Output
```
  ✓ [01] Basic Kubernetes Deployment    [████████████████████] 100%
  ◐ [02] Monitoring Stack               [██████████░░░░░░░░░░]  50%
  ○ [03] Local Docker Registry          [░░░░░░░░░░░░░░░░░░░░]   0%
  ...
```

## Quick Install (CLI Only)

SSH to your Raspberry Pi and run:
```bash
# Copy files to Pi
scp -r progress-tracker pi@192.168.1.17:~/

# SSH and install
ssh pi@192.168.1.17
cd ~/progress-tracker
./install-cli-only.sh

# Now run anytime
terraform-progress
```

## Full Install (Web + CLI)

### Option 1: Build on Raspberry Pi

```bash
# Copy files to Pi
scp -r progress-tracker pi@192.168.1.17:~/

# SSH and build/deploy
ssh pi@192.168.1.17
cd ~/progress-tracker
./build-and-deploy.sh
```

### Option 2: Deploy with Terraform from Laptop

1. Build the Docker image on Pi:
```bash
ssh pi@192.168.1.17
cd ~/progress-tracker/app
docker build -t terraform-progress:latest .
```

2. Deploy from laptop:
```bash
cd progress-tracker/terraform
# Update variables.tf with your Pi's IP
terraform init
terraform apply
```

## Usage

### Web Dashboard
Open in browser:
```
http://192.168.1.17:30999
```

Features:
- Overall progress percentage
- Individual task cards with detailed checks
- Auto-refresh every 30 seconds
- Click refresh button for immediate update

### CLI Tool
SSH to Raspberry Pi and run:
```bash
terraform-progress
```

Output shows:
- All 10 tasks with completion percentage
- Visual progress bars
- Overall completion stats
- Quick command hints

## How It Works

The tracker checks for deployed resources:

| Task | What it checks |
|------|----------------|
| 01 | namespace `task01-basic`, deployment `nginx` |
| 02 | namespace `monitoring`, deployments `prometheus`, `grafana` |
| 03 | namespace `registry`, deployment `registry` |
| 04 | Docker containers: `terraform-webapp`, `terraform-api`, `terraform-redis` |
| 05 | namespace `vault`, deployment `vault` |
| 06 | namespace `storage-demo`, deployments `postgres`, `minio` |
| 07 | namespace `ingress-nginx`, deployment `ingress-nginx-controller` |
| 08 | namespace `config-demo`, configmap `app-config`, deployment `nginx-demo` |
| 09 | namespace `multi-tier`, deployments `frontend`, `backend`, `postgres` |
| 10 | Helm releases: `wordpress`, `redis` |

## API

Get progress as JSON:
```bash
curl http://192.168.1.17:30999/api/progress | jq
```

Response:
```json
{
  "overall_percentage": 30,
  "completed_tasks": 3,
  "total_tasks": 10,
  "tasks": [
    {
      "id": 1,
      "name": "Basic Kubernetes Deployment",
      "percentage": 100,
      "completed": true,
      "checks": [...]
    },
    ...
  ]
}
```

## Troubleshooting

### CLI not finding resources
Ensure kubectl is configured:
```bash
# On Pi with K3s
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
# Or use sudo
sudo terraform-progress
```

### Web UI not accessible
Check the pod is running:
```bash
kubectl get pods -n progress-tracker
kubectl logs -n progress-tracker deploy/progress-tracker
```

### Docker check failing
Ensure Docker socket is accessible:
```bash
ls -la /var/run/docker.sock
sudo chmod 666 /var/run/docker.sock  # If needed
```

## Uninstall

```bash
# Remove Terraform deployment
cd progress-tracker/terraform
terraform destroy

# Remove CLI
sudo rm /usr/local/bin/terraform-progress

# Remove Docker image
docker rmi terraform-progress:latest
```
