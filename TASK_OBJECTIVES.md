# Terraform Tasks - Objectives & Expected Results

Quick reference for each task showing what to learn, what to create, and where to verify results.

---

## Task 01: Basic Kubernetes Deployment

### Learning Objectives
- Kubernetes provider configuration
- Creating namespaces
- Deploying applications with Deployments
- Exposing services with NodePort

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `task01-basic` | - |
| `kubernetes_deployment` | `nginx` | task01-basic |
| `kubernetes_service` | `nginx` (NodePort) | task01-basic |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Nginx | 30001 | `http://<PI_IP>:30001` | Nginx welcome page |

### Verification Commands
```bash
kubectl get ns task01-basic
kubectl get deploy -n task01-basic
kubectl get svc -n task01-basic
curl http://192.168.1.17:30001
```

---

## Task 02: Monitoring Stack

### Learning Objectives
- Deploying complex multi-component applications
- ConfigMaps for application configuration
- Service discovery in Kubernetes
- Persistent storage basics

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `monitoring` | - |
| `kubernetes_deployment` | `prometheus` | monitoring |
| `kubernetes_deployment` | `grafana` | monitoring |
| `kubernetes_config_map` | `prometheus-config` | monitoring |
| `kubernetes_service` | `prometheus` (NodePort) | monitoring |
| `kubernetes_service` | `grafana` (NodePort) | monitoring |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Prometheus | 30090 | `http://<PI_IP>:30090` | Prometheus UI - query metrics |
| Grafana | 30030 | `http://<PI_IP>:30030` | Grafana dashboards (admin/admin) |

### Verification Commands
```bash
kubectl get pods -n monitoring
curl http://192.168.1.17:30090/api/v1/status/config
curl http://192.168.1.17:30030/api/health
```

---

## Task 03: Local Docker Registry

### Learning Objectives
- Running a container registry
- Pushing and pulling images
- Registry authentication
- Kubernetes image pull secrets

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `registry` | - |
| `kubernetes_deployment` | `registry` | registry |
| `kubernetes_persistent_volume_claim` | `registry-pvc` | registry |
| `kubernetes_service` | `registry` (NodePort) | registry |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Registry API | 30500 | `http://<PI_IP>:30500/v2/_catalog` | JSON list of repositories |
| Registry UI | 30580 | `http://<PI_IP>:30580` | Web interface (if deployed) |

### Verification Commands
```bash
kubectl get pvc -n registry
curl http://192.168.1.17:30500/v2/_catalog
# Push test image:
docker tag alpine:latest 192.168.1.17:30500/test:v1
docker push 192.168.1.17:30500/test:v1
```

---

## Task 04: Container Instances (Docker)

### Learning Objectives
- Docker provider for Terraform
- Managing containers without Kubernetes
- Container networking
- Environment variables and volumes

### Resources to Create
| Resource Type | Name | Notes |
|---------------|------|-------|
| `docker_network` | `terraform-network` | Bridge network |
| `docker_container` | `terraform-webapp` | Nginx web app |
| `docker_container` | `terraform-api` | Backend API |
| `docker_container` | `terraform-redis` | Redis cache |
| `docker_volume` | `terraform-data` | Persistent data |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Web App | 8082 | `http://<PI_IP>:8082` | Nginx page |
| API | 8081 | `http://<PI_IP>:8081/api` | API response |
| Redis | 6379 | `<PI_IP>:6379` | TCP (internal) |

### Verification Commands
```bash
# Run on Raspberry Pi:
docker ps | grep terraform
docker network inspect terraform-network
curl http://192.168.1.17:8082
curl http://192.168.1.17:8081/api
```

---

## Task 05: Secrets Management (Vault)

### Learning Objectives
- Deploying HashiCorp Vault
- Managing secrets with Terraform
- Secret injection into applications
- Vault authentication methods

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `vault` | - |
| `kubernetes_deployment` | `vault` | vault |
| `kubernetes_service` | `vault` (NodePort) | vault |
| `kubernetes_persistent_volume` | `vault-pv` | - |
| `kubernetes_persistent_volume_claim` | `vault-pvc` | vault |
| `kubernetes_config_map` | `vault-config` | vault |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Vault UI | 30820 | `http://<PI_IP>:30820` | Vault login page |
| Vault API | 30820 | `http://<PI_IP>:30820/v1/sys/health` | Health JSON |

### Verification Commands
```bash
kubectl get pods -n vault
curl http://192.168.1.17:30820/v1/sys/health
# Use root token from terraform output to login
```

---

## Task 06: Persistent Storage

### Learning Objectives
- PersistentVolumes (PV) and PersistentVolumeClaims (PVC)
- Storage classes
- Volume access modes
- StatefulSets for stateful applications
- Data persistence across pod restarts

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `storage-demo` | - |
| `kubernetes_persistent_volume` | `shared-pv` | - |
| `kubernetes_persistent_volume_claim` | `postgres-pvc` | storage-demo |
| `kubernetes_deployment` | `postgres` | storage-demo |
| `kubernetes_deployment` | `minio` | storage-demo |
| `kubernetes_service` | `postgres` | storage-demo |
| `kubernetes_service` | `minio` (NodePort) | storage-demo |

### Service Endpoints
| Service        | Port  | URL                       | Expected Result |
|----------------|----- -|---------------------------|-----------------|
| MinIO Console  | 30900 | `http://<PI_IP>:30900`    | MinIO login (minioadmin/minioadmin) |
| PostgreSQL     | 30543 | `<PI_IP>:30543`           | TCP database connection |

### Verification Commands
```bash
kubectl get pv
kubectl get pvc -n storage-demo
curl http://192.168.1.17:30900  # MinIO Console
# Test PostgreSQL:
psql -h 192.168.1.17 -p 30543 -U postgres
```

---

## Task 07: Ingress Controller

### Learning Objectives
- Ingress resources and controllers
- Path-based routing
- Host-based routing
- TLS termination basics
- Load balancing concepts

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `ingress-nginx` | - |
| `kubernetes_namespace` | `ingress-demo` | - |
| `kubernetes_deployment` | `ingress-nginx-controller` | ingress-nginx |
| `kubernetes_ingress` | `path-based-ingress` | ingress-demo |
| `kubernetes_deployment` | `app1`, `app2`, `api` | ingress-demo |
| `kubernetes_service` | `app1`, `app2`, `api` | ingress-demo |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Ingress (root) | 30080 | `http://<PI_IP>:30080/` | App1 response |
| Ingress (/api) | 30080 | `http://<PI_IP>:30080/api/` | API response |
| Ingress (/app2) | 30080 | `http://<PI_IP>:30080/app2/` | App2 response |

### Verification Commands
```bash
kubectl get ingress -n ingress-demo
kubectl get pods -n ingress-nginx
curl http://192.168.1.17:30080/
curl http://192.168.1.17:30080/api/
curl http://192.168.1.17:30080/app2/
```

---

## Task 08: ConfigMaps & Secrets

### Learning Objectives
- Creating ConfigMaps from literals and files
- Creating Kubernetes Secrets
- Mounting configs as environment variables
- Mounting configs as files
- Secret management best practices

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `config-demo` | - |
| `kubernetes_config_map` | `app-config` | config-demo |
| `kubernetes_config_map` | `nginx-config` | config-demo |
| `kubernetes_secret` | `db-credentials` | config-demo |
| `kubernetes_deployment` | `nginx-demo` | config-demo |
| `kubernetes_deployment` | `env-demo` | config-demo |
| `kubernetes_service` | `nginx-demo` (NodePort) | config-demo |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Nginx Demo | 30880 | `http://<PI_IP>:30880/` | Custom nginx page |
| Status Page | 30880 | `http://<PI_IP>:30880/status` | Nginx status |

### Verification Commands
```bash
kubectl get configmap -n config-demo
kubectl get secret -n config-demo
kubectl exec -n config-demo deploy/env-demo -- env | grep APP_
curl http://192.168.1.17:30880/
curl http://192.168.1.17:30880/status
```

---

## Task 09: Multi-tier Application

### Learning Objectives
- Multi-tier application architecture
- Service-to-service communication
- Database connectivity
- Health checks and readiness probes
- Application dependencies

### Resources to Create
| Resource Type | Name | Namespace |
|---------------|------|-----------|
| `kubernetes_namespace` | `multi-tier` | - |
| `kubernetes_deployment` | `frontend` | multi-tier |
| `kubernetes_deployment` | `backend` | multi-tier |
| `kubernetes_deployment` | `postgres` | multi-tier |
| `kubernetes_deployment` | `redis` | multi-tier |
| `kubernetes_service` | `frontend` (NodePort) | multi-tier |
| `kubernetes_service` | `backend` (NodePort) | multi-tier |
| `kubernetes_service` | `postgres` (ClusterIP) | multi-tier |
| `kubernetes_service` | `redis` (ClusterIP) | multi-tier |
| `kubernetes_secret` | `db-credentials` | multi-tier |
| `kubernetes_config_map` | `backend-config` | multi-tier |
| `kubernetes_persistent_volume` | `postgres-pv-multi` | - |

### Service Endpoints
| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Frontend | 30800 | `http://<PI_IP>:30800` | React/HTML app UI |
| Backend API | 30801 | `http://<PI_IP>:30801/health` | `{"status":"healthy"}` |
| API Status | 30801 | `http://<PI_IP>:30801/api/status` | Service info JSON |
| API Users | 30801 | `http://<PI_IP>:30801/api/users` | Users from database |

### Verification Commands
```bash
kubectl get pods -n multi-tier
kubectl exec -n multi-tier deploy/postgres -- pg_isready
kubectl exec -n multi-tier deploy/redis -- redis-cli ping
curl http://192.168.1.17:30800
curl http://192.168.1.17:30801/health
curl http://192.168.1.17:30801/api/users
```

---
## Task 10: Enterprise Deployment Patterns

### Learning Objectives (Azure equivalents in parentheses)
- Multi-namespace deployments (Multiple resource groups in Azure)
- RBAC and ServiceAccounts (Azure RBAC and Managed Identities)
- Configuration-as-Code (Azure Bicep/ARM templates)
- Secure credential management (Azure Key Vault)
- Deployment documentation (Azure Blueprints)

### Azure Equivalents Learned
| Local K8s Concept | Azure Equivalent |
|-------------------|------------------|
| Namespace isolation | Resource Groups |
| ServiceAccount + RBAC | Managed Identity + RBAC |
| ConfigMaps | App Configuration |
| Deployment manifests | ARM/Bicep templates |
| Secrets | Key Vault |


## Quick Port Reference

| Task | Service | Port | Protocol |
|------|---------|------|----------|
| 01 | Nginx | 30001 | HTTP |
| 02 | Prometheus | 30090 | HTTP |
| 02 | Grafana | 30030 | HTTP |
| 03 | Registry API | 30500 | HTTP |
| 03 | Registry UI | 30580 | HTTP |
| 04 | Web App | 8082 | HTTP |
| 04 | API | 8081 | HTTP |
| 04 | Redis | 6379 | TCP |
| 05 | Vault UI | 30820 | HTTP |
| 06 | MinIO Console | 30900 | HTTP |
| 06 | PostgreSQL | 30543 | TCP |
| 07 | Ingress | 30080 | HTTP |
| 08 | Nginx Demo | 30880 | HTTP |
| 09 | Frontend | 30800 | HTTP |
| 09 | Backend API | 30801 | HTTP |
| 10 | WordPress | 30882 | HTTP |
| 10 | phpMyAdmin | 30881 | HTTP |
| 10 | Nginx (Helm) | 30888 | HTTP |
| 10 | Redis | 30637 | TCP |
| -- | Progress Tracker | 30999 | HTTP |

---

## Terraform Resource Types Reference

### Kubernetes Provider
```hcl
kubernetes_namespace                 # Create namespaces
kubernetes_deployment                # Deploy pods with replicas
kubernetes_service                   # Expose pods (ClusterIP, NodePort, LoadBalancer)
kubernetes_config_map                # Store configuration data
kubernetes_secret                    # Store sensitive data
kubernetes_persistent_volume         # Define storage
kubernetes_persistent_volume_claim   # Request storage
kubernetes_ingress                   # HTTP routing rules
kubernetes_service_account           # Pod identity
kubernetes_cluster_role              # Cluster-wide permissions
kubernetes_cluster_role_binding      # Bind roles to accounts
```

### Helm Provider
```hcl
helm_release                  # Deploy Helm charts
```

### Docker Provider
```hcl
docker_container              # Run containers
docker_network                # Create networks
docker_volume                 # Create volumes
docker_image                  # Pull/build images
```

### Utility Providers
```hcl
random_password               # Generate random strings
null_resource                 # Run local commands
```

