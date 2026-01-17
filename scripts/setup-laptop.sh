#!/bin/bash

#############################################
# Laptop Setup Script for Terraform Lab
# Run this script on your MacOS/Linux laptop
#############################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN} Laptop Terraform Lab Setup${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Detect OS
if [[ "$OSTYPE" == "darwin"* ]]; then
    OS="macos"
    echo -e "${BLUE}Detected: macOS${NC}"
elif [[ -f /etc/debian_version ]]; then
    OS="debian"
    echo -e "${BLUE}Detected: Debian/Ubuntu${NC}"
elif [[ -f /etc/redhat-release ]]; then
    OS="redhat"
    echo -e "${BLUE}Detected: RedHat/CentOS${NC}"
else
    OS="unknown"
    echo -e "${YELLOW}Warning: Unknown OS, some installations may fail${NC}"
fi

echo ""

# Ask for Raspberry Pi IP
read -p "Enter your Raspberry Pi IP address: " PI_IP
if [ -z "$PI_IP" ]; then
    echo -e "${RED}Error: IP address is required${NC}"
    exit 1
fi

echo ""

#############################################
# 1. Install Homebrew (macOS only)
#############################################
if [[ "$OS" == "macos" ]]; then
    echo -e "${GREEN}[1/7] Checking Homebrew...${NC}"
    if ! command -v brew &> /dev/null; then
        echo "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    else
        echo "Homebrew already installed"
    fi
fi

#############################################
# 2. Install Terraform
#############################################
echo -e "${GREEN}[2/7] Installing Terraform...${NC}"

if command -v terraform &> /dev/null; then
    echo "Terraform already installed: $(terraform --version | head -1)"
else
    case $OS in
        macos)
            brew tap hashicorp/tap
            brew install hashicorp/tap/terraform
            ;;
        debian)
            wget -O- https://apt.releases.hashicorp.com/gpg | \
                sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
            echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
                https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
                sudo tee /etc/apt/sources.list.d/hashicorp.list
            sudo apt update && sudo apt install -y terraform
            ;;
        redhat)
            sudo yum install -y yum-utils
            sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/RHEL/hashicorp.repo
            sudo yum -y install terraform
            ;;
    esac
    echo -e "${GREEN}Terraform installed successfully${NC}"
fi

#############################################
# 3. Install kubectl
#############################################
echo -e "${GREEN}[3/7] Installing kubectl...${NC}"

if command -v kubectl &> /dev/null; then
    echo "kubectl already installed: $(kubectl version --client --short 2>/dev/null || kubectl version --client)"
else
    case $OS in
        macos)
            brew install kubectl
            ;;
        debian)
            curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
            sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
            rm kubectl
            ;;
        redhat)
            curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
            sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
            rm kubectl
            ;;
    esac
    echo -e "${GREEN}kubectl installed successfully${NC}"
fi

#############################################
# 4. Install Helm (optional but useful)
#############################################
echo -e "${GREEN}[4/7] Installing Helm...${NC}"

if command -v helm &> /dev/null; then
    echo "Helm already installed: $(helm version --short)"
else
    case $OS in
        macos)
            brew install helm
            ;;
        *)
            curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
            ;;
    esac
    echo -e "${GREEN}Helm installed successfully${NC}"
fi

#############################################
# 5. Setup SSH Key
#############################################
echo -e "${GREEN}[5/7] Setting up SSH key...${NC}"

SSH_KEY="$HOME/.ssh/id_rsa"
if [ ! -f "$SSH_KEY" ]; then
    echo "Generating SSH key..."
    ssh-keygen -t rsa -b 4096 -f "$SSH_KEY" -N ""
    echo -e "${GREEN}SSH key generated${NC}"
else
    echo "SSH key already exists"
fi

# Copy SSH key to Raspberry Pi
echo ""
echo -e "${YELLOW}Copying SSH key to Raspberry Pi...${NC}"
echo "You may be prompted for the Pi password (default: raspberry)"
ssh-copy-id -i "$SSH_KEY.pub" "pi@$PI_IP" 2>/dev/null || {
    echo -e "${YELLOW}Could not auto-copy SSH key. Please run manually:${NC}"
    echo "ssh-copy-id pi@$PI_IP"
}

#############################################
# 6. Setup Kubeconfig
#############################################
echo -e "${GREEN}[6/7] Setting up kubeconfig...${NC}"

KUBE_DIR="$HOME/.kube/pi"
mkdir -p "$KUBE_DIR"

echo "Fetching kubeconfig from Raspberry Pi..."
if scp "pi@$PI_IP:~/k3s-config/kubeconfig.yaml" "$KUBE_DIR/config" 2>/dev/null; then
    echo -e "${GREEN}Kubeconfig copied successfully${NC}"

    # Ensure correct permissions
    chmod 600 "$KUBE_DIR/config"
else
    echo -e "${YELLOW}Could not fetch kubeconfig automatically.${NC}"
    echo "Please run on your Raspberry Pi first: ./setup-pi.sh"
    echo "Then manually copy:"
    echo "  scp pi@$PI_IP:~/k3s-config/kubeconfig.yaml $KUBE_DIR/config"
fi

#############################################
# 7. Create Project Structure
#############################################
echo -e "${GREEN}[7/7] Creating project structure...${NC}"

PROJECT_DIR="$HOME/terraform-homelab"
mkdir -p "$PROJECT_DIR"/{docker-practice,k8s-practice,local-practice,modules/webapp,scripts}

# Create Docker practice main.tf
cat > "$PROJECT_DIR/docker-practice/main.tf" << EOF
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {
  host = "ssh://pi@${PI_IP}:22"
}

resource "docker_image" "nginx" {
  name = "nginx:alpine"
}

resource "docker_container" "nginx" {
  name  = "practice-nginx"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8080
  }
}

output "nginx_url" {
  value = "http://${PI_IP}:8080"
}
EOF

# Create K8s practice main.tf
cat > "$PROJECT_DIR/k8s-practice/main.tf" << EOF
terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
  }
}

provider "kubernetes" {
  config_path = "/home/pi/.kube/config"
}

resource "kubernetes_namespace" "practice" {
  metadata {
    name = "terraform-practice"
  }
}

resource "kubernetes_deployment" "nginx" {
  metadata {
    name      = "nginx"
    namespace = kubernetes_namespace.practice.metadata[0].name
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        app = "nginx"
      }
    }

    template {
      metadata {
        labels = {
          app = "nginx"
        }
      }

      spec {
        container {
          name  = "nginx"
          image = "nginx:alpine"

          port {
            container_port = 80
          }

          resources {
            limits = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "nginx" {
  metadata {
    name      = "nginx"
    namespace = kubernetes_namespace.practice.metadata[0].name
  }

  spec {
    selector = {
      app = "nginx"
    }

    port {
      port        = 80
      target_port = 80
      node_port   = 30080
    }

    type = "NodePort"
  }
}

output "app_url" {
  value = "http://${PI_IP}:30080"
}
EOF

# Create Local practice main.tf
cat > "$PROJECT_DIR/local-practice/main.tf" << 'EOF'
terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

resource "random_pet" "name" {
  length = 2
}

resource "random_password" "secret" {
  length  = 16
  special = true
}

resource "local_file" "config" {
  filename = "${path.module}/output/config.json"
  content = jsonencode({
    app_name    = random_pet.name.id
    environment = var.environment
    created_at  = timestamp()
  })
}

variable "environment" {
  default = "development"
}

output "generated_name" {
  value = random_pet.name.id
}

output "password" {
  value     = random_password.secret.result
  sensitive = true
}
EOF

# Create shell aliases file
cat > "$PROJECT_DIR/scripts/aliases.sh" << EOF
# Terraform Homelab Aliases
# Source this file: source ~/terraform-homelab/scripts/aliases.sh

export KUBECONFIG=/home/pi/.kube/config
alias k='kubectl'
alias tf='terraform'
alias tfi='terraform init'
alias tfp='terraform plan'
alias tfa='terraform apply'
alias tfd='terraform destroy'
alias tfv='terraform validate'
alias tff='terraform fmt'

# SSH to Raspberry Pi
alias sshpi='ssh pi@${PI_IP}'

# Quick Docker check on Pi
alias pidocker='ssh pi@${PI_IP} docker ps'

# Quick K8s check
alias pikube='kubectl get pods -A'

echo "Terraform Homelab aliases loaded!"
echo "Pi IP: ${PI_IP}"
EOF

#############################################
# Add to shell profile
#############################################
SHELL_PROFILE=""
if [ -f "$HOME/.zshrc" ]; then
    SHELL_PROFILE="$HOME/.zshrc"
elif [ -f "$HOME/.bashrc" ]; then
    SHELL_PROFILE="$HOME/.bashrc"
elif [ -f "$HOME/.bash_profile" ]; then
    SHELL_PROFILE="$HOME/.bash_profile"
fi

if [ -n "$SHELL_PROFILE" ]; then
    if ! grep -q "terraform-homelab/scripts/aliases.sh" "$SHELL_PROFILE" 2>/dev/null; then
        echo "" >> "$SHELL_PROFILE"
        echo "# Terraform Homelab" >> "$SHELL_PROFILE"
        echo "[ -f ~/terraform-homelab/scripts/aliases.sh ] && source ~/terraform-homelab/scripts/aliases.sh" >> "$SHELL_PROFILE"
        echo -e "${GREEN}Aliases added to $SHELL_PROFILE${NC}"
    fi
fi

#############################################
# Summary
#############################################
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN} Setup Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "${YELLOW}Installed Tools:${NC}"
echo "  - Terraform: $(terraform --version 2>/dev/null | head -1 || echo 'installed')"
echo "  - kubectl: $(kubectl version --client --short 2>/dev/null || echo 'installed')"
echo "  - Helm: $(helm version --short 2>/dev/null || echo 'installed')"
echo ""
echo -e "${YELLOW}Configuration:${NC}"
echo "  - Raspberry Pi IP: ${PI_IP}"
echo "  - Kubeconfig: /home/pi/.kube/config"
echo "  - Project dir: ~/terraform-homelab"
echo ""
echo -e "${YELLOW}Quick Start:${NC}"
echo "  1. Reload your shell or run:"
echo "     source ~/terraform-homelab/scripts/aliases.sh"
echo ""
echo "  2. Test K8s connection:"
echo "     export KUBECONFIG=/home/pi/.kube/config"
echo "     kubectl get nodes"
echo ""
echo "  3. Test SSH to Pi:"
echo "     ssh pi@${PI_IP}"
echo ""
echo "  4. Try Docker practice:"
echo "     cd ~/terraform-homelab/docker-practice"
echo "     terraform init && terraform plan"
echo ""
echo "  5. Try K8s practice:"
echo "     cd ~/terraform-homelab/k8s-practice"
echo "     terraform init && terraform plan"
echo ""
echo -e "${GREEN}Useful aliases (after shell reload):${NC}"
echo "  tf    = terraform"
echo "  tfi   = terraform init"
echo "  tfp   = terraform plan"
echo "  tfa   = terraform apply"
echo "  tfd   = terraform destroy"
echo "  sshpi = ssh to raspberry pi"
echo "  k     = kubectl"
echo ""
echo -e "${BLUE}Happy Terraforming!${NC}"
