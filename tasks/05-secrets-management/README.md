# Task 05: Secrets Management (HashiCorp Vault)

## Objective
Deploy HashiCorp Vault for secrets management - similar to Azure Key Vault.

## Learning Objectives
- Deploying HashiCorp Vault
- Managing secrets with Terraform
- Secret injection into applications
- Vault authentication methods
- Persistent storage for secrets

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Key Vault | HashiCorp Vault |
| Key Vault secrets | Vault KV engine |
| Managed identities | Vault auth methods |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `vault` | Isolated environment |
| `kubernetes_persistent_volume` | `vault-pv` | Persistent storage |
| `kubernetes_persistent_volume_claim` | `vault-pvc` | Storage request |
| `kubernetes_config_map` | `vault-config` | Vault configuration |
| `kubernetes_service_account` | `vault` | Pod identity |
| `kubernetes_deployment` | `vault` | Vault server |
| `kubernetes_service` | `vault` (NodePort) | Expose Vault UI |

### Resource Diagram
```
┌──────────────────────────────────────────────────────────────┐
│ Namespace: vault                                              │
│                                                               │
│  ┌─────────────────────┐      ┌─────────────────────┐       │
│  │ PersistentVolume    │      │ ConfigMap           │       │
│  │ vault-pv            │      │ vault-config        │       │
│  │ /opt/vault-data     │      │ (vault.hcl)         │       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│  ┌──────────▼──────────┐                 │                   │
│  │ PVC: vault-pvc      │                 │                   │
│  └──────────┬──────────┘                 │                   │
│             │                             │                   │
│  ┌──────────▼─────────────────────────────▼──────────┐      │
│  │ Deployment: vault                                  │      │
│  │ Image: hashicorp/vault:1.15                       │      │
│  │ Mode: Dev (for learning)                          │      │
│  └──────────────────────┬────────────────────────────┘      │
│                         │                                     │
│  ┌──────────────────────▼──────────────────────────────┐    │
│  │ Service: vault (NodePort: 30820)                    │    │
│  └─────────────────────────────────────────────────────┘    │
└──────────────────────────────────────────────────────────────┘
                          │
                          ▼
                http://<PI_IP>:30820/ui
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Vault UI | 30820 | `http://<PI_IP>:30820` | Vault login page |
| Vault API | 30820 | `http://<PI_IP>:30820/v1/sys/health` | Health JSON |

---

## Instructions

1. Deploy Vault:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

2. Note the root token from output:
   ```bash
   terraform output vault_root_token
   ```

---

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=~/.kube/pi-config

# Check Vault pod
kubectl get pods -n vault

# Check Vault service
kubectl get svc -n vault

# Check PVC
kubectl get pvc -n vault
```

### Access Vault UI:
```bash
PI_IP="192.168.1.17"

# Open Vault UI
open http://$PI_IP:30820

# Check Vault health
curl http://$PI_IP:30820/v1/sys/health
```

### Use Vault CLI (from laptop):
```bash
# Set Vault address
export VAULT_ADDR="http://192.168.1.17:30820"
export VAULT_TOKEN="<root-token-from-terraform-output>"

# Check status
vault status

# List secrets engines
vault secrets list

# Write a secret
vault kv put secret/myapp/config username="admin" password="secret123"

# Read a secret
vault kv get secret/myapp/config
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check Vault pod logs
sudo k3s kubectl logs -n vault -l app=vault

# Check stored data
sudo ls -la /opt/vault-data/
```

---

## Expected Output
- Vault UI accessible at `http://192.168.1.17:30820`
- Can login with root token
- Can store and retrieve secrets

---

## Cleanup
```bash
terraform destroy
```

---
# Remove the tainted deployment from Terraform state
terraform state rm kubernetes_deployment.vault

# Now destroy any existing Vault deployment in Kubernetes
kubectl delete deployment vault -n vault 2>/dev/null || true

# Also delete any stuck pods
kubectl delete pod -l app=vault -n vault --force --grace-period=0 2>/dev/null || true

## Challenge
- Enable additional auth methods (AppRole, Kubernetes)
- Set up a PKI secrets engine
- Create policies for different access levels
