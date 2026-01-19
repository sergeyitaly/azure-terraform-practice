# Task 02: Monitoring Stack (Prometheus & Grafana)

## Objective
Deploy a complete monitoring stack with Prometheus and Grafana to monitor your K3s cluster.

## Learning Objectives
- Deploying complex multi-component applications
- ConfigMaps for application configuration
- Service discovery in Kubernetes
- Persistent storage basics

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Monitor | Prometheus |
| Azure Dashboards | Grafana |
| Application Insights | Prometheus metrics |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `monitoring` | Isolated environment |
| `kubernetes_config_map` | `prometheus-config` | Prometheus scrape configuration |
| `kubernetes_deployment` | `prometheus` | Metrics collection server |
| `kubernetes_deployment` | `grafana` | Visualization dashboards |
| `kubernetes_service` | `prometheus` (NodePort) | Expose Prometheus UI |
| `kubernetes_service` | `grafana` (NodePort) | Expose Grafana UI |

### Resource Diagram
```
┌──────────────────────────────────────────────────────────────┐
│ Namespace: monitoring                                         │
│                                                               │
│  ┌─────────────────────┐      ┌─────────────────────┐       │
│  │ ConfigMap           │      │ ConfigMap           │       │
│  │ prometheus-config   │      │ grafana-datasource  │       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│  ┌──────────▼──────────┐      ┌──────────▼──────────┐       │
│  │ Deployment          │      │ Deployment          │       │
│  │ prometheus          │◄─────│ grafana             │       │
│  │ (scrapes metrics)   │      │ (queries prometheus)│       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│  ┌──────────▼──────────┐      ┌──────────▼──────────┐       │
│  │ Service: prometheus │      │ Service: grafana    │       │
│  │ NodePort: 30090     │      │ NodePort: 30030     │       │
│  └─────────────────────┘      └─────────────────────┘       │
└──────────────────────────────────────────────────────────────┘
              │                             │
              ▼                             ▼
    http://<PI_IP>:30090          http://<PI_IP>:30030
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Prometheus | 30090 | `http://<PI_IP>:30090` | Prometheus UI - query metrics |
| Grafana | 30030 | `http://<PI_IP>:30030` | Grafana dashboards (admin/admin) |

---

## Instructions

1. Review the Terraform files
2. Update variables with your Pi's IP
3. Deploy:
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

# Check all monitoring pods
kubectl get pods -n monitoring

# Check services
kubectl get svc -n monitoring

# Check ConfigMaps
kubectl get configmap -n monitoring
```

### Access Prometheus:
```bash
# Open in browser
open http://192.168.1.17:30090

# Or curl to check it's running
curl http://192.168.1.17:30090/api/v1/status/config
```

### Access Grafana:
```bash
# Open in browser
open http://192.168.1.17:30030

# Default credentials: admin / admin
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check Prometheus is scraping targets
curl -s http://localhost:30090/api/v1/targets | jq '.data.activeTargets[].labels'

# Check Prometheus metrics
curl -s http://localhost:30090/api/v1/query?query=up

# Check Grafana health
curl -s http://localhost:30030/api/health

# View container resource usage
sudo k3s kubectl top pods -n monitoring
```

---

## Expected Output
- Prometheus UI at `http://192.168.1.17:30090`
- Grafana UI at `http://192.168.1.17:30030`
- Prometheus scraping kubernetes metrics

---

## Grafana Setup
1. Login with admin/admin
2. Add Prometheus data source: `http://prometheus:9090`
3. Import dashboard ID: 315 (Kubernetes cluster monitoring)

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Add Node Exporter for host metrics
- Create a custom Grafana dashboard
- Set up alerting rules in Prometheus
- Add persistent storage for Grafana dashboards
