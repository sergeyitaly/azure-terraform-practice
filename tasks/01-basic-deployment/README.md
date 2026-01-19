# Task 01: Basic Kubernetes Deployment

## Objective
Deploy a simple web application to K3s on your Raspberry Pi using Terraform.

## Learning Objectives
- Kubernetes provider configuration
- Creating namespaces
- Deploying applications with Deployments
- Exposing services with NodePort

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| AKS | K3s on Raspberry Pi |
| Azure Load Balancer | NodePort Service |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `task01-basic` | Isolated environment for this task |
| `kubernetes_deployment` | `nginx` | Runs nginx pods with replicas |
| `kubernetes_service` | `nginx` (NodePort) | Exposes nginx externally |

### Resource Diagram
```
┌─────────────────────────────────────────────────┐
│ Namespace: task01-basic                         │
│  ┌─────────────────────────────────────────┐    │
│  │ Deployment: nginx                       │    │
│  │  ┌─────────┐  ┌─────────┐               │    │
│  │  │ Pod     │  │ Pod     │  (replicas)   │    │
│  │  │ nginx   │  │ nginx   │               │    │
│  │  └─────────┘  └─────────┘               │    │
│  └─────────────────────────────────────────┘    │
│                      │                          │
│  ┌───────────────────▼─────────────────────┐    │
│  │ Service: nginx (NodePort: 30001)        │    │
│  └─────────────────────────────────────────┘    │
└─────────────────────────────────────────────────┘
                       │
                       ▼
              External Access
           http://<PI_IP>:30001
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Nginx | 30001 | `http://<PI_IP>:30001` | Nginx welcome page |

---

## Instructions

1. Update `variables.tf` with your Pi's IP address
2. Run Terraform:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

---

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=~/.kube/pi-config

# Check namespace exists
kubectl get ns task01-basic

# Check deployment
kubectl get deploy -n task01-basic

# Check pods are running
kubectl get pods -n task01-basic

# Check service
kubectl get svc -n task01-basic
```

### Access the application:
```bash
# Open in browser or curl
curl http://192.168.1.17:30001
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check pods are running
sudo k3s kubectl get pods -n task01-basic

# Check container logs
sudo k3s kubectl logs -n task01-basic -l app=nginx

# Check service endpoints
sudo k3s kubectl describe svc nginx -n task01-basic
```

---

## Expected Output
- Nginx welcome page at `http://192.168.1.17:30001`
- 2 running pods in the `task01-basic` namespace
- Service of type NodePort on port 30001

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Modify the deployment to use 3 replicas
- Change the NodePort to a different port
- Add resource limits to the containers
- Add a readiness probe to the deployment
