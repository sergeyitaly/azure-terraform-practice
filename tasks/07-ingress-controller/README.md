# Task 07: Ingress Controller

## Objective
Deploy NGINX Ingress Controller for HTTP routing - similar to Azure Application Gateway.

## Learning Objectives
- Ingress resources and controllers
- Path-based routing
- Host-based routing
- TLS termination basics
- Load balancing concepts

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Application Gateway | NGINX Ingress Controller |
| Azure Front Door | Ingress routing rules |
| URL path routing | Path-based Ingress |
| Multi-site hosting | Host-based Ingress |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `ingress-nginx` | Controller namespace |
| `kubernetes_namespace` | `ingress-demo` | Demo apps namespace |
| `kubernetes_service_account` | `ingress-nginx` | Controller identity |
| `kubernetes_cluster_role` | `ingress-nginx` | RBAC permissions |
| `kubernetes_cluster_role_binding` | `ingress-nginx` | Bind role |
| `kubernetes_config_map` | `ingress-nginx-controller` | Config |
| `kubernetes_deployment` | `ingress-nginx-controller` | NGINX Ingress |
| `kubernetes_service` | `ingress-nginx-controller` | Expose ingress |
| `kubernetes_ingress_class` | `nginx` | Ingress class |
| `kubernetes_deployment` | `app1`, `app2`, `api` | Demo apps |
| `kubernetes_service` | `app1`, `app2`, `api` | App services |
| `kubernetes_ingress_v1` | `path-based-ingress` | Path routing |
| `kubernetes_ingress_v1` | `host-based-ingress` | Host routing |

### Resource Diagram
```
                    External Traffic
                          │
                          ▼
              http://<PI_IP>:30080
                          │
┌─────────────────────────▼───────────────────────────────────┐
│ Ingress Controller (ingress-nginx namespace)                 │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ Deployment: ingress-nginx-controller                 │   │
│  │ Service: NodePort 30080 (HTTP), 30443 (HTTPS)       │   │
│  └─────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────┘
                          │
        ┌─────────────────┼─────────────────┐
        │ /               │ /api            │ /app2
        ▼                 ▼                 ▼
┌─────────────────────────────────────────────────────────────┐
│ Demo Apps (ingress-demo namespace)                           │
│  ┌───────────┐    ┌───────────┐    ┌───────────┐           │
│  │ app1      │    │ api       │    │ app2      │           │
│  │ "App 1"   │    │ JSON API  │    │ "App 2"   │           │
│  └───────────┘    └───────────┘    └───────────┘           │
└─────────────────────────────────────────────────────────────┘
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Root path | 30080 | `http://<PI_IP>:30080/` | App1 HTML |
| API path | 30080 | `http://<PI_IP>:30080/api` | JSON response |
| App2 path | 30080 | `http://<PI_IP>:30080/app2` | App2 HTML |
| HTTPS | 30443 | `https://<PI_IP>:30443/` | HTTPS (self-signed) |

---

## Instructions

1. Deploy ingress controller and apps:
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

# Check ingress controller
kubectl get pods -n ingress-nginx

# Check demo apps
kubectl get pods -n ingress-demo

# Check ingress resources
kubectl get ingress -n ingress-demo
```

### Test Path-based Routing:
```bash
PI_IP="192.168.1.17"

# Root path → App1
curl http://$PI_IP:30080/
# Expected: <h1>App 1</h1>

# /api path → API service
curl http://$PI_IP:30080/api
# Expected: {"service":"api","status":"ok"}

# /app2 path → App2
curl http://$PI_IP:30080/app2
# Expected: <h1>App 2</h1>
```

### Test Host-based Routing:
```bash
# Add to /etc/hosts:
echo "192.168.1.17 app1.local app2.local api.local" | sudo tee -a /etc/hosts

# Test
curl -H "Host: app1.local" http://192.168.1.17:30080/
curl -H "Host: app2.local" http://192.168.1.17:30080/
curl -H "Host: api.local" http://192.168.1.17:30080/
```

---

## Expected Output
- All paths route to correct applications
- Host-based routing works with proper headers

---

## Routing Summary

### Path-based:
| Path | Backend |
|------|---------|
| `/` | app1 |
| `/api` | api |
| `/app2` | app2 |

### Host-based:
| Host | Backend |
|------|---------|
| app1.local | app1 |
| app2.local | app2 |
| api.local | api |

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Add TLS termination with a self-signed certificate
- Configure rate limiting
- Implement canary deployments
