#!/bin/bash

#############################################
# Raspberry Pi Setup Script for Terraform Lab
# Run this script ON your Raspberry Pi
#############################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN} Raspberry Pi Terraform Lab Setup${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Check if running as root
if [ "$EUID" -eq 0 ]; then
    echo -e "${RED}Please do not run this script as root${NC}"
    echo "Run as regular user: ./setup-pi.sh"
    exit 1
fi

# Get Pi's IP address
PI_IP=$(hostname -I | awk '{print $1}')
echo -e "${YELLOW}Detected IP address: ${PI_IP}${NC}"
echo ""

#############################################
# 1. System Update
#############################################
echo -e "${GREEN}[1/6] Updating system packages...${NC}"
sudo apt update && sudo apt upgrade -y

#############################################
# 2. Install Essential Tools
#############################################
echo -e "${GREEN}[2/6] Installing essential tools...${NC}"
sudo apt install -y \
    curl \
    wget \
    git \
    vim \
    htop \
    net-tools \
    ca-certificates \
    gnupg \
    lsb-release \
    jq

#############################################
# 3. Install Docker
#############################################
echo -e "${GREEN}[3/6] Installing Docker...${NC}"

if command -v docker &> /dev/null; then
    echo "Docker already installed: $(docker --version)"
else
    # Install Docker using official script
    curl -fsSL https://get.docker.com | sh

    # Add current user to docker group
    sudo usermod -aG docker $USER

    # Enable Docker to start on boot
    sudo systemctl enable docker
    sudo systemctl start docker

    echo -e "${GREEN}Docker installed successfully${NC}"
fi

# Install Docker Compose
if command -v docker-compose &> /dev/null; then
    echo "Docker Compose already installed"
else
    echo "Installing Docker Compose..."
    sudo apt install -y docker-compose
fi

#############################################
# 4. Install K3s (Lightweight Kubernetes)
#############################################
echo -e "${GREEN}[4/6] Installing K3s...${NC}"

if command -v k3s &> /dev/null; then
    echo "K3s already installed: $(k3s --version)"
else
    # Install K3s with Docker as container runtime
    curl -sfL https://get.k3s.io | sh -s - \
        --write-kubeconfig-mode 644 \
        --disable traefik \
        --docker

    # Wait for K3s to be ready
    echo "Waiting for K3s to start..."
    sleep 10

    # Check K3s status
    sudo systemctl status k3s --no-pager

    echo -e "${GREEN}K3s installed successfully${NC}"
fi

# Create alias for kubectl
if ! grep -q "alias kubectl" ~/.bashrc; then
    echo "alias kubectl='k3s kubectl'" >> ~/.bashrc
fi

#############################################
# 5. Configure K3s for Remote Access
#############################################
echo -e "${GREEN}[5/6] Configuring K3s for remote access...${NC}"

# Create directory for sharing kubeconfig
mkdir -p ~/k3s-config

# Copy and modify kubeconfig for remote access
sudo cp /etc/rancher/k3s/k3s.yaml ~/k3s-config/kubeconfig.yaml
sudo chown $USER:$USER ~/k3s-config/kubeconfig.yaml

# Replace localhost with actual IP
sed -i "s/127.0.0.1/${PI_IP}/g" ~/k3s-config/kubeconfig.yaml

echo -e "${GREEN}Kubeconfig ready at: ~/k3s-config/kubeconfig.yaml${NC}"

#############################################
# 6. Install Terraform (Optional - for local use)
#############################################
echo -e "${GREEN}[6/6] Installing Terraform...${NC}"

if command -v terraform &> /dev/null; then
    echo "Terraform already installed: $(terraform --version | head -1)"
else
    # Add HashiCorp GPG key
    wget -O- https://apt.releases.hashicorp.com/gpg | \
        sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg

    # Add HashiCorp repository
    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
        https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
        sudo tee /etc/apt/sources.list.d/hashicorp.list

    # Install Terraform
    sudo apt update && sudo apt install -y terraform

    echo -e "${GREEN}Terraform installed successfully${NC}"
fi

#############################################
# 7. Create Practice Directory Structure
#############################################
echo -e "${GREEN}Creating practice directory structure...${NC}"

mkdir -p ~/terraform-practice/{docker-practice,k8s-practice,local-practice,modules/webapp}

# Create sample Docker practice file
cat > ~/terraform-practice/docker-practice/main.tf << 'EOF'
terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

resource "docker_image" "nginx" {
  name = "nginx:alpine"
}

resource "docker_container" "nginx" {
  name  = "terraform-nginx"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = 8080
  }
}

output "container_id" {
  value = docker_container.nginx.id
}
EOF

#############################################
# Summary
#############################################
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN} Setup Complete!${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""
echo -e "${YELLOW}Installed Components:${NC}"
echo "  - Docker: $(docker --version 2>/dev/null || echo 'pending restart')"
echo "  - K3s: $(k3s --version 2>/dev/null | head -1 || echo 'installed')"
echo "  - Terraform: $(terraform --version 2>/dev/null | head -1 || echo 'installed')"
echo ""
echo -e "${YELLOW}Raspberry Pi IP Address: ${PI_IP}${NC}"
echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "1. Log out and log back in (for Docker group permissions)"
echo "   Or run: newgrp docker"
echo ""
echo "2. Copy kubeconfig to your laptop:"
echo "   scp pi@${PI_IP}:~/k3s-config/kubeconfig.yaml /home/pi/.kube/config"
echo ""
echo "3. Test K3s locally:"
echo "   k3s kubectl get nodes"
echo ""
echo "4. Test Docker:"
echo "   docker run hello-world"
echo ""
echo -e "${GREEN}Kubeconfig file location: ~/k3s-config/kubeconfig.yaml${NC}"
echo ""

# Verify installations
echo -e "${YELLOW}Verification:${NC}"
echo -n "  K3s nodes: "
sudo k3s kubectl get nodes --no-headers 2>/dev/null || echo "Run after restart"
echo ""
