# Task 08: ConfigMaps and Kubernetes Secrets

## Objective
Learn to manage application configuration and sensitive data using Kubernetes ConfigMaps and Secrets.

## Learning Objectives
- Creating ConfigMaps from literals and files
- Creating Kubernetes Secrets
- Mounting configs as environment variables
- Mounting configs as files
- Secret management best practices

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure App Configuration | Kubernetes ConfigMaps |
| Azure Key Vault secrets | Kubernetes Secrets |
| Environment variables | ConfigMap/Secret as env |
| Mounted config files | ConfigMap/Secret as volume |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `config-demo` | Isolated environment |
| `kubernetes_config_map` | `app-config` | Application settings |
| `kubernetes_config_map` | `nginx-config` | Nginx configuration file |
| `kubernetes_secret` | `db-credentials` | Database credentials |
| `kubernetes_deployment` | `nginx-demo` | Nginx with custom config |
| `kubernetes_deployment` | `env-demo` | App showing env vars |
| `kubernetes_service` | `nginx-demo` (NodePort) | Expose nginx |

### Resource Diagram
```
┌──────────────────────────────────────────────────────────────┐
│ Namespace: config-demo                                        │
│                                                               │
│  ┌─────────────────────┐      ┌─────────────────────┐       │
│  │ ConfigMap           │      │ Secret              │       │
│  │ app-config          │      │ db-credentials      │       │
│  │ (key-value pairs)   │      │ (base64 encoded)    │       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│             └──────────────┬──────────────┘                   │
│                            │                                  │
│             ┌──────────────▼──────────────┐                  │
│             │ Deployment: nginx-demo       │                  │
│             │                              │                  │
│             │ ConfigMap → /etc/nginx/conf.d│                  │
│             │ Secret → Environment vars    │                  │
│             └──────────────┬───────────────┘                  │
│                            │                                  │
│             ┌──────────────▼──────────────┐                  │
│             │ Service: nginx-demo          │                  │
│             │ NodePort: 30880              │                  │
│             └─────────────────────────────┘                  │
└──────────────────────────────────────────────────────────────┘
                             │
                             ▼
                 http://<PI_IP>:30880
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Nginx Demo | 30880 | `http://<PI_IP>:30880/` | Custom nginx page |
| Status Page | 30880 | `http://<PI_IP>:30880/status` | Nginx status |

---

## Instructions

1. Deploy:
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

# Check ConfigMaps
kubectl get configmap -n config-demo
kubectl describe configmap app-config -n config-demo

# Check Secrets
kubectl get secret -n config-demo
kubectl describe secret db-credentials -n config-demo

# Check pods
kubectl get pods -n config-demo
```

### Verify ConfigMap as environment variables:
```bash
# Check env vars in pod
kubectl exec -n config-demo deploy/nginx-demo -- env | grep -E "APP_|DB_"
```

### Verify ConfigMap as mounted file:
```bash
# Check mounted config
kubectl exec -n config-demo deploy/nginx-demo -- cat /etc/nginx/conf.d/custom.conf
```

### Access the service:
```bash
# Test nginx with custom config
curl http://192.168.1.17:30880/

# Test status endpoint (if configured)
curl http://192.168.1.17:30880/status
```

### Decode a secret:
```bash
# Secrets are base64 encoded
kubectl get secret db-credentials -n config-demo -o jsonpath='{.data.password}' | base64 -d
```

---

## Expected Output
- Nginx serves custom content from ConfigMap
- Environment variables populated from ConfigMap and Secret
- Secrets properly encoded and mounted

---

## ConfigMap Usage Patterns

### As environment variables:
```hcl
env_from {
  config_map_ref {
    name = kubernetes_config_map.app_config.metadata[0].name
  }
}
```

### As volume mount:
```hcl
volume_mount {
  name       = "config"
  mount_path = "/etc/nginx/conf.d"
}

volume {
  name = "config"
  config_map {
    name = kubernetes_config_map.nginx_config.metadata[0].name
  }
}
```

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Create a ConfigMap from a file
- Use subPath to mount a single file
- Implement config hot-reloading
- Create encrypted secrets with Sealed Secrets
