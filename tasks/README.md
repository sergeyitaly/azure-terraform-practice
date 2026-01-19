# Terraform Practice Tasks

10 hands-on tasks to practice Terraform with your Raspberry Pi homelab.

> **See [TASK_OBJECTIVES.md](./TASK_OBJECTIVES.md) for detailed objectives, resources to create, and expected results for each task.**

## Task Overview

| # | Task | Azure Equivalent | Difficulty |
|---|------|------------------|------------|
| 01 | [Basic Kubernetes Deployment](./01-basic-deployment/) | AKS | Beginner |
| 02 | [Monitoring Stack](./02-monitoring-stack/) | Azure Monitor | Beginner |
| 03 | [Local Docker Registry](./03-local-registry/) | ACR | Intermediate |
| 04 | [Container Instances](./04-container-instances/) | ACI | Beginner |
| 05 | [Secrets Management](./05-secrets-management/) | Key Vault | Intermediate |
| 06 | [Persistent Storage](./06-persistent-storage/) | Azure Disk/Files | Intermediate |
| 07 | [Ingress Controller](./07-ingress-controller/) | App Gateway | Advanced |
| 08 | [ConfigMaps & Secrets](./08-configmaps-secrets/) | App Configuration | Intermediate |
| 09 | [Multi-tier Application](./09-multi-tier-app/) | Full Stack App | Advanced |
| 10 | [Helm Deployments](./10-helm-deployments/) | ARM/Marketplace | Advanced |

## Recommended Learning Path

### Week 1: Fundamentals
1. **Task 01** - Learn basic K8s deployments
2. **Task 04** - Understand Docker containers with Terraform
3. **Task 08** - Master configuration management

### Week 2: Storage & Security
4. **Task 06** - Learn persistent storage patterns
5. **Task 05** - Implement secrets management
6. **Task 03** - Set up your own container registry

### Week 3: Networking & Monitoring
7. **Task 07** - Configure ingress routing
8. **Task 02** - Deploy monitoring stack

### Week 4: Advanced Applications
9. **Task 09** - Build a complete multi-tier app
10. **Task 10** - Master Helm with Terraform

## Quick Start

```bash
# Navigate to a task
cd tasks/01-basic-deployment

# Update variables.tf with your Pi's IP
nano variables.tf

# Deploy
terraform init
terraform plan
terraform apply

# Verify (see task README for specific commands)
kubectl get pods -n <namespace>

# Cleanup
terraform destroy
```

## Port Reference

| Task | Service | Port |
|------|---------|------|
| 01 | Nginx | 30001 |
| 02 | Prometheus | 30090 |
| 02 | Grafana | 30030 |
| 03 | Registry | 30500 |
| 03 | Registry UI | 30580 |
| 04 | Web App | 8080 |
| 04 | API | 8081 |
| 05 | Vault | 30820 |
| 06 | PostgreSQL | 30543 |
| 06 | MinIO Console | 30900 |
| 07 | Ingress HTTP | 30080 |
| 08 | Nginx Demo | 30880 |
| 09 | Frontend | 30800 |
| 09 | Backend API | 30801 |
| 10 | WordPress | 30880 |
| 10 | phpMyAdmin | 30881 |
| 10 | Redis | 30637 |

## Before Each Task

1. Update `variables.tf` with your Raspberry Pi IP:
   ```hcl
   variable "raspberry_pi_ip" {
     default = "YOUR_PI_IP_HERE"
   }
   ```

2. Ensure kubeconfig is set:
   ```bash
   export KUBECONFIG=~/.kube/pi-config
   kubectl get nodes
   ```

## Common Verification Commands

```bash
# Check pods in a namespace
kubectl get pods -n <namespace>

# View pod logs
kubectl logs -n <namespace> deploy/<deployment-name>

# Execute command in pod
kubectl exec -n <namespace> deploy/<deployment-name> -- <command>

# Check services
kubectl get svc -n <namespace>

# SSH to Pi for deeper inspection
ssh pi@192.168.1.17
sudo k3s kubectl get pods -A
```

## Troubleshooting

### Pods stuck in Pending
```bash
kubectl describe pod -n <namespace> <pod-name>
# Check for resource constraints or storage issues
```

### Image pull errors
```bash
# On Pi, manually pull the image
ssh pi@192.168.1.17 "docker pull <image>"
```

### Storage issues
```bash
# Check PVs and PVCs
kubectl get pv
kubectl get pvc -n <namespace>

# Check storage on Pi
ssh pi@192.168.1.17 "df -h"
```

## Clean All Tasks

To remove all resources from all tasks:
```bash
for dir in tasks/*/; do
  echo "Destroying $dir"
  (cd "$dir" && terraform destroy -auto-approve 2>/dev/null)
done
```

## Skills You'll Gain

- Terraform HCL syntax and best practices
- Kubernetes resource management
- Docker container orchestration
- Infrastructure state management
- Multi-tier application architecture
- Service mesh basics
- Monitoring and observability
- Secrets management
- Helm package management
- CI/CD concepts
