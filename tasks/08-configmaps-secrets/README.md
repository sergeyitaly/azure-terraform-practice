# Task 08: ConfigMaps and Kubernetes Secrets

## Objective
Learn to manage application configuration and sensitive data using Kubernetes ConfigMaps and Secrets.

## What You'll Learn
- Creating ConfigMaps from literals and files
- Creating Kubernetes Secrets
- Mounting configs as environment variables
- Mounting configs as files
- Secret management best practices

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| App Configuration | ConfigMaps |
| Key Vault Secrets | Kubernetes Secrets |
| Environment variables | Pod env vars |

## Instructions

1. Deploy the configuration examples:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# Check ConfigMaps
kubectl get configmap -n config-demo

# Check Secrets
kubectl get secrets -n config-demo

# View ConfigMap contents
kubectl describe configmap app-config -n config-demo
kubectl describe configmap nginx-config -n config-demo

# View Secret (base64 encoded)
kubectl get secret db-credentials -n config-demo -o yaml
```

### Verify environment variables in pod:
```bash
# Check env vars from ConfigMap
kubectl exec -n config-demo deploy/env-demo -- env | grep APP_

# Check env vars from Secret
kubectl exec -n config-demo deploy/env-demo -- env | grep DB_
```

### Verify mounted files:
```bash
# Check ConfigMap mounted as file
kubectl exec -n config-demo deploy/file-demo -- cat /config/app.properties

# Check nginx custom config
kubectl exec -n config-demo deploy/nginx-demo -- cat /etc/nginx/conf.d/custom.conf

# Check Secret mounted as file
kubectl exec -n config-demo deploy/file-demo -- ls -la /secrets/
kubectl exec -n config-demo deploy/file-demo -- cat /secrets/db-password
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# List all ConfigMaps
sudo k3s kubectl get configmap -n config-demo -o wide

# Decode a secret
sudo k3s kubectl get secret db-credentials -n config-demo -o jsonpath='{.data.password}' | base64 -d

# Check pod logs to see config in action
sudo k3s kubectl logs -n config-demo deploy/env-demo

# Describe pod to see volume mounts
sudo k3s kubectl describe pod -n config-demo -l app=file-demo
```

### Test the nginx configuration:
```bash
# Access the configured nginx
curl http://192.168.1.17:30880/

# Check nginx status page
curl http://192.168.1.17:30880/status
```

## Expected Output
- ConfigMaps with application settings
- Secrets with database credentials
- Pods using configs as env vars
- Pods using configs as mounted files
- Custom nginx configuration working

## Cleanup
```bash
terraform destroy
```

## Challenge
- Create a ConfigMap from a file on your laptop
- Implement config hot-reloading
- Use sealed-secrets for better security
- Create configs for different environments (dev/prod)
