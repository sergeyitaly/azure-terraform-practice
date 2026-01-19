#!/bin/bash

#############################################
# Build and Deploy Progress Tracker
# Run this script on your Raspberry Pi
#############################################

set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN} Progress Tracker - Build & Deploy${NC}"
echo -e "${CYAN}========================================${NC}"
echo ""

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$SCRIPT_DIR/app"
TERRAFORM_DIR="$SCRIPT_DIR/terraform"

# Check if running on Pi or remotely
if [[ "$(uname -m)" == "aarch64" ]] || [[ "$(uname -m)" == "armv7l" ]]; then
    echo -e "${GREEN}Running on Raspberry Pi${NC}"
    KUBECTL_CMD="sudo k3s kubectl"
    DOCKER_CMD="docker"
else
    echo -e "${YELLOW}Running remotely - will use SSH${NC}"
    read -p "Enter Raspberry Pi IP: " PI_IP
    KUBECTL_CMD="kubectl"
    DOCKER_CMD="docker"
fi

#############################################
# Step 1: Build Docker Image
#############################################
echo ""
echo -e "${GREEN}[1/5] Building Docker image...${NC}"

cd "$APP_DIR"
$DOCKER_CMD build -t terraform-progress:latest .

echo -e "${GREEN}Docker image built successfully${NC}"

#############################################
# Step 2: Import image into K3s containerd
#############################################
echo ""
echo -e "${GREEN}[2/5] Importing image into K3s...${NC}"

# K3s uses containerd, not Docker. We need to import the image.
# Save Docker image and import to K3s
$DOCKER_CMD save terraform-progress:latest | sudo k3s ctr images import -

echo -e "${GREEN}Image imported into K3s${NC}"

#############################################
# Step 3: Install CLI tool
#############################################
echo ""
echo -e "${GREEN}[3/5] Installing CLI tool...${NC}"

# Make CLI script executable and copy to /usr/local/bin
chmod +x "$APP_DIR/cli.py"
sudo cp "$APP_DIR/cli.py" /usr/local/bin/terraform-progress
sudo chmod +x /usr/local/bin/terraform-progress

echo -e "${GREEN}CLI tool installed: terraform-progress${NC}"

#############################################
# Step 4: Deploy with Terraform
#############################################
echo ""
echo -e "${GREEN}[4/5] Deploying with Terraform...${NC}"

cd "$TERRAFORM_DIR"

# Initialize Terraform
terraform init

# Apply
terraform apply -auto-approve

echo -e "${GREEN}Terraform deployment complete${NC}"

#############################################
# Step 5: Verify deployment
#############################################
echo ""
echo -e "${GREEN}[5/5] Verifying deployment...${NC}"

sleep 10  # Wait for pod to start

$KUBECTL_CMD get pods -n progress-tracker
$KUBECTL_CMD get svc -n progress-tracker

#############################################
# Summary
#############################################
echo ""
echo -e "${CYAN}========================================${NC}"
echo -e "${CYAN} Deployment Complete!${NC}"
echo -e "${CYAN}========================================${NC}"
echo ""
echo -e "${YELLOW}Web Dashboard:${NC}"
echo "  http://$(hostname -I | awk '{print $1}'):30999"
echo ""
echo -e "${YELLOW}CLI Tool:${NC}"
echo "  Run: terraform-progress"
echo ""
echo -e "${YELLOW}API Endpoint:${NC}"
echo "  http://$(hostname -I | awk '{print $1}'):30999/api/progress"
echo ""

# Show CLI preview
echo -e "${YELLOW}Testing CLI...${NC}"
echo ""
terraform-progress
