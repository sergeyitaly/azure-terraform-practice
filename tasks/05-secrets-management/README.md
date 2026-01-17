# Task 05: Secrets Management (like Azure Key Vault)

## Objective
Deploy HashiCorp Vault on your Raspberry Pi for secrets management - similar to Azure Key Vault.

## What You'll Learn
- Deploying HashiCorp Vault
- Managing secrets with Terraform
- Secret injection into applications
- Vault authentication methods

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Key Vault | HashiCorp Vault |
| Key Vault secrets | Vault KV secrets |
| Key Vault certificates | Vault PKI |
| Managed Identity | Vault AppRole |

## Instructions

1. Deploy Vault:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

2. Note the root token from output (for dev mode)

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# Check Vault pod
kubectl get pods -n vault

# Check Vault service
kubectl get svc -n vault
```

### Access Vault UI:
```bash
# Open in browser
open http://192.168.1.17:30820

# Login with root token from terraform output
```

### Using Vault CLI:
```bash
# Set Vault address
export VAULT_ADDR="http://192.168.1.17:30820"
export VAULT_TOKEN="<root-token-from-output>"

# Check Vault status
curl -s $VAULT_ADDR/v1/sys/health | jq

# List secret engines
curl -s -H "X-Vault-Token: $VAULT_TOKEN" $VAULT_ADDR/v1/sys/mounts | jq

# Write a secret
curl -s -H "X-Vault-Token: $VAULT_TOKEN" \
  -X POST \
  -d '{"data":{"username":"admin","password":"secret123"}}' \
  $VAULT_ADDR/v1/secret/data/myapp/config

# Read the secret
curl -s -H "X-Vault-Token: $VAULT_TOKEN" \
  $VAULT_ADDR/v1/secret/data/myapp/config | jq '.data.data'
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check Vault logs
sudo k3s kubectl logs -n vault -l app=vault

# Check Vault is initialized
sudo k3s kubectl exec -n vault deploy/vault -- vault status

# List secrets (if vault CLI is available in container)
sudo k3s kubectl exec -n vault deploy/vault -- vault kv list secret/

# Check Vault storage
sudo k3s kubectl exec -n vault deploy/vault -- ls -la /vault/data
```

## Expected Output
- Vault UI at `http://192.168.1.17:30820`
- Ability to store and retrieve secrets
- Root token for authentication

## Using Secrets in Applications

### Create a secret for an app:
```bash
curl -s -H "X-Vault-Token: $VAULT_TOKEN" \
  -X POST \
  -d '{"data":{"DB_HOST":"postgres","DB_USER":"app","DB_PASS":"secretpass"}}' \
  $VAULT_ADDR/v1/secret/data/database/credentials
```

### Read in your application:
```bash
curl -s -H "X-Vault-Token: $VAULT_TOKEN" \
  $VAULT_ADDR/v1/secret/data/database/credentials | jq -r '.data.data'
```

## Cleanup
```bash
terraform destroy
```

## Challenge
- Enable AppRole authentication
- Create policies to restrict access
- Set up secret rotation
- Integrate Vault with Kubernetes service accounts
