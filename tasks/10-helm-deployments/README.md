# Task 10: Helm Deployments with Terraform

## Objective
Learn to deploy Helm charts using Terraform's Helm provider - combining infrastructure-as-code with package management.

## What You'll Learn
- Helm provider configuration
- Deploying public Helm charts
- Customizing Helm values with Terraform
- Managing Helm releases
- Combining Kubernetes and Helm providers

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Marketplace | Helm Charts |
| ARM Templates | Helm + Terraform |
| Azure Monitor | Prometheus/Grafana via Helm |

## Prerequisites
Ensure Helm is installed on your laptop:
```bash
# macOS
brew install helm

# Verify
helm version
```

## Instructions

1. Deploy Helm releases:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# List Helm releases
helm list -A

# Check deployed resources
kubectl get all -n helm-demo
kubectl get all -n wordpress
kubectl get all -n redis
```

### Access WordPress:
```bash
PI_IP="192.168.1.17"

# Open WordPress
open http://$PI_IP:30880

# Get WordPress admin password
kubectl get secret wordpress -n wordpress -o jsonpath="{.data.wordpress-password}" | base64 -d
```

### Access phpMyAdmin:
```bash
open http://$PI_IP:30881
# Login: root / (password from terraform output)
```

### Check Redis:
```bash
# Get Redis password
kubectl get secret redis -n redis -o jsonpath="{.data.redis-password}" | base64 -d

# Connect to Redis
kubectl exec -n redis -it svc/redis-master -- redis-cli -a <password>
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check Helm releases
sudo k3s kubectl get helmreleases -A 2>/dev/null || echo "Check with helm list"

# Check all namespaces created by Helm
sudo k3s kubectl get ns | grep -E "(wordpress|redis|helm)"

# Check WordPress pods
sudo k3s kubectl get pods -n wordpress

# Check WordPress logs
sudo k3s kubectl logs -n wordpress -l app.kubernetes.io/name=wordpress

# Check MariaDB (WordPress database)
sudo k3s kubectl exec -n wordpress -it deploy/wordpress-mariadb -- mysql -u root -p

# Check Redis cluster
sudo k3s kubectl exec -n redis -it svc/redis-master -- redis-cli INFO replication

# Check resource usage
sudo k3s kubectl top pods -n wordpress
sudo k3s kubectl top pods -n redis
```

### Helm management commands:
```bash
# Check release status
helm status wordpress -n wordpress
helm status redis -n redis

# Get release values
helm get values wordpress -n wordpress

# Check release history
helm history wordpress -n wordpress

# Test release
helm test wordpress -n wordpress
```

## Expected Output
- WordPress accessible on port 30880
- phpMyAdmin accessible on port 30881 (if enabled)
- Redis cluster running
- All Helm releases in deployed state

## Cleanup
```bash
terraform destroy
```

## Challenge
- Add Prometheus/Grafana via Helm
- Create your own Helm chart
- Implement Helm chart dependencies
- Use Helm hooks for migrations
