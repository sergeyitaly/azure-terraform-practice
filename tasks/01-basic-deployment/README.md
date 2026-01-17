# Task 01: Basic Kubernetes Deployment

## Objective
Deploy a simple web application to K3s on your Raspberry Pi using Terraform.

## What You'll Learn
- Kubernetes provider configuration
- Creating namespaces
- Deploying applications with Deployments
- Exposing services with NodePort

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| AKS | K3s on Raspberry Pi |
| Azure Load Balancer | NodePort Service |

## Instructions

1. Review the `main.tf` file
2. Update the `variables.tf` with your Pi's IP address
3. Run Terraform:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Verification Steps

### From your laptop:
```bash
# Check the deployment
export KUBECONFIG=/home/pi/.kube/config
kubectl get pods -n task01-basic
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

## Expected Output
- Nginx welcome page at `http://192.168.1.17:30001`
- 2 running pods in the `task01-basic` namespace

## Cleanup
```bash
terraform destroy
```

## Challenge
- Modify the deployment to use 3 replicas
- Change the NodePort to a different port
- Add resource limits to the containers
