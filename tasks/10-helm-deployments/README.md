# Task 10: Advanced Kubernetes Deployments with Terraform

## Objective
Learn enterprise-grade Kubernetes deployment patterns using Terraform, including RBAC, configuration management, and multi-namespace deployments.

## Learning Objectives
- Multi-namespace deployments and isolation
- ServiceAccounts and RBAC configuration
- Configuration-as-Code with ConfigMaps
- Secure credential management
- Deployment documentation and audit trails

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Resource Groups | Kubernetes Namespaces |
| Azure RBAC + Managed Identity | ServiceAccount + RBAC |
| Azure App Configuration | Kubernetes ConfigMaps |
| Azure Key Vault | Kubernetes Secrets |
| Azure Blueprints | ConfigMap-based deployment docs |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `k8s-demo-10` | Demo namespace with RBAC |
| `kubernetes_namespace` | `simple-apps-10` | Application namespace |
| `kubernetes_service_account` | `demo-service-account` | Service account for RBAC |
| `kubernetes_role` | `demo-role` | Custom RBAC role |
| `kubernetes_role_binding` | `demo-role-binding` | RBAC binding |
| `kubernetes_deployment` | `nginx` | Nginx web server |
| `kubernetes_deployment` | `redis` | Redis cache with auth |
| `kubernetes_service` | `nginx` (NodePort:30888) | Nginx service |
| `kubernetes_service` | `redis` (NodePort:30637) | Redis service |
| `kubernetes_config_map` | `deployment-info` | Deployment documentation |
| `random_password` | `redis_password` | Secure password generation |

### Architecture Diagram
┌──────────────────────────────────────────────────────────────┐
│ Multi-Namespace Deployment Model │
│ │
│ ┌─────────────────────┐ ┌─────────────────────┐ │
│ │ Namespace: │ │ Namespace: │ │
│ │ k8s-demo-10 │ │ simple-apps-10 │ │
│ │ │ │ │ │
│ │ ┌─────────────────┐ │ │ ┌─────────────────┐ │ │
│ │ │ ServiceAccount: │ │ │ │ Deployment: │ │ │
│ │ │ demo-sa │ │ │ │ nginx │ │ │
│ │ └────────┬────────┘ │ │ │ :80 (int) │ │ │
│ │ │ │ │ │ :30888 (ext) │ │ │
│ │ ┌───────┴────────┐ │ │ └────────┬────────┘ │ │
│ │ │ Role: │ │ │ │ │ │
│ │ │ demo-role │ │ │ ┌────────┴────────┐ │ │
│ │ │ (get,list,watch│ │ │ │ Service: │ │ │
│ │ │ configmaps,pods│ │ │ │ nginx │ │ │
│ │ └───────┬────────┘ │ │ └─────────────────┘ │ │
│ │ │ │ │ │ │
│ │ ┌───────┴────────┐ │ │ ┌─────────────────┐ │ │
│ │ │ RoleBinding: │ │ │ │ Deployment: │ │ │
│ │ │ demo-rb │ │ │ │ redis │ │ │
│ │ └────────────────┘ │ │ │ :6379 (int) │ │ │
│ │ │ │ │ :30637 (ext) │ │ │
│ │ ┌─────────────────┐ │ │ └────────┬────────┘ │ │
│ │ │ ConfigMap: │ │ │ │ │ │
│ │ │ deployment-info │ │ │ ┌────────┴────────┐ │ │
│ │ │ (task-10-info) │ │ │ │ Service: │ │ │
│ │ └─────────────────┘ │ │ │ redis │ │ │
│ └─────────────────────┘ │ └─────────────────┘ │ │
│ │ │ │
│ RBAC & Configuration │ Applications & │ │
│ Management │ Services │ │
└──────────────────────────────────────────────────────────────┘
text


---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Nginx | 30888 | `http://<PI_IP>:30888` | Nginx welcome page |
| Redis | 30637 | `<PI_IP>:30637` | TCP Redis connection |

---

## Instructions

1. Deploy all resources:
   ```bash
   terraform init
   terraform plan
   terraform apply

    Note the Redis password from the output:
    bash

    terraform output redis_password

Verification Steps
From your laptop:
bash

export KUBECONFIG=~/.kube/pi-config
PI_IP="192.168.1.17"

# Check all resources
kubectl get all -n simple-apps-10
kubectl get all -n k8s-demo-10

# Test Nginx
curl -v http://$PI_IP:30888

# Test Redis
REDIS_PASSWORD=$(terraform output -raw redis_password)
redis-cli -h $PI_IP -p 30637 -a "$REDIS_PASSWORD" PING

# View deployment documentation
kubectl get configmap deployment-info -n k8s-demo-10 -o jsonpath='{.data.task-10-info\.txt}'

# Test RBAC permissions
kubectl auth can-i get pods --as=system:serviceaccount:k8s-demo-10:demo-service-account -n k8s-demo-10
kubectl auth can-i get configmaps --as=system:serviceaccount:k8s-demo-10:demo-service-account -n k8s-demo-10

RBAC Testing:
bash

# List pods as demo service account (should succeed)
kubectl auth can-i list pods --as=system:serviceaccount:k8s-demo-10:demo-service-account -n k8s-demo-10

# Delete pods as demo service account (should fail - not in role)
kubectl auth can-i delete pods --as=system:serviceaccount:k8s-demo-10:demo-service-account -n k8s-demo-10

# Get secrets as demo service account (should fail - not in role)
kubectl auth can-i get secrets --as=system:serviceaccount:k8s-demo-10:demo-service-account -n k8s-demo-10

Key Concepts Demonstrated
1. Namespace Isolation
hcl

# Separate namespaces for different purposes
resource "kubernetes_namespace" "k8s_demo" {
  metadata {
    name = "k8s-demo-10"
    labels = { task = "10" }
  }
}

resource "kubernetes_namespace" "simple_apps" {
  metadata {
    name = "simple-apps-10"
    labels = { task = "10" }
  }
}

2. RBAC Configuration
hcl

# ServiceAccount
resource "kubernetes_service_account" "demo_sa" {
  metadata {
    name      = "demo-service-account"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }
}

# Custom Role
resource "kubernetes_role" "demo_role" {
  metadata {
    name      = "demo-role"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }

  rule {
    api_groups = [""]
    resources  = ["configmaps", "pods"]
    verbs      = ["get", "list", "watch"]
  }
}

# Bind Role to ServiceAccount
resource "kubernetes_role_binding" "demo_rb" {
  metadata {
    name      = "demo-role-binding"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.demo_role.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.demo_sa.metadata[0].name
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }
}

3. Configuration-as-Code
hcl

# Document deployment in ConfigMap
resource "kubernetes_config_map" "deployment_info" {
  metadata {
    name      = "deployment-info"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }

  data = {
    "task-10-info.txt" = <<-EOT
    Task 10: Advanced Kubernetes Deployments
    =================================================
    
    Deployed Resources:
    1. Nginx Web Server
      - URL: http://192.168.1.17:30888
      - Image: nginx:alpine
    
    2. Redis Cache
      - Port: 192.168.1.17:30637
      - Password: ${random_password.redis_password.result}
    
    3. RBAC Configuration
      - ServiceAccount: demo-service-account
      - Role: demo-role (get/list/watch configmaps,pods)
      - RoleBinding: demo-role-binding
    
    This demonstrates enterprise deployment patterns:
    ✓ Namespace isolation
    ✓ RBAC and least-privilege
    ✓ Configuration documentation
    ✓ Secure credential management
    EOT
  }
}

4. Secure Credential Management
hcl

# Generate secure password
resource "random_password" "redis_password" {
  length  = 16
  special = false
}

# Use in deployment
resource "kubernetes_deployment" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.simple_apps.metadata[0].name
  }

  spec {
    template {
      spec {
        container {
          name  = "redis"
          image = "redis:alpine"
          command = [
            "redis-server",
            "--requirepass",
            random_password.redis_password.result
          ]
          env {
            name  = "REDIS_PASSWORD"
            value = random_password.redis_password.result
          }
        }
      }
    }
  }
}

Expected Output

    Nginx accessible at http://192.168.1.17:30888

    Redis responding to authenticated connections

    RBAC permissions properly configured

    Deployment documentation available in ConfigMap

    Secure Redis password generated and used

Cleanup
bash

terraform destroy

Challenge

    Expand the RBAC role to include additional resources

    Add resource quotas to the namespaces

    Implement network policies for namespace isolation

    Create a CI/CD pipeline simulation using ConfigMap updates

    Add monitoring sidecar containers to deployments
