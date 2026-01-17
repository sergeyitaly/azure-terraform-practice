#!/bin/bash

#############################################
# Install CLI Tool Only (No Docker/K8s needed)
# Run this on Raspberry Pi for quick CLI access
#############################################

set -e

GREEN='\033[0;32m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}Installing Terraform Progress CLI...${NC}"

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Check for Python3
if ! command -v python3 &> /dev/null; then
    echo "Installing Python3..."
    sudo apt-get update && sudo apt-get install -y python3
fi

# Install CLI script
sudo cp "$SCRIPT_DIR/app/cli.py" /usr/local/bin/terraform-progress
sudo chmod +x /usr/local/bin/terraform-progress

echo -e "${GREEN}Installation complete!${NC}"
echo ""
echo "Run: terraform-progress"
echo ""

# Run it
terraform-progress
