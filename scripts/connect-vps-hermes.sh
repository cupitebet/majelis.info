#!/bin/bash

################################################################################
# VPS Hermes AI Connection Script
#
# Script untuk connect ke VPS Hermes AI di Sumopod
#
# Usage:
#   ./scripts/connect-vps-hermes.sh              # Connect interactif
#   ./scripts/connect-vps-hermes.sh "command"    # Jalankan command
################################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# VPS Configuration
VPS_HOST="43.157.248.219"
VPS_USER="ubuntu"
VPS_PORT="22"

echo -e "${BLUE}================================${NC}"
echo -e "${BLUE}VPS Hermes AI Connection${NC}"
echo -e "${BLUE}================================${NC}"
echo ""
echo -e "${GREEN}VPS Details:${NC}"
echo "  Host: $VPS_HOST"
echo "  User: $VPS_USER"
echo "  Port: $VPS_PORT"
echo ""

################################################################################
# Check if command argument provided
################################################################################

if [ -n "$1" ]; then
    # Run command mode
    echo -e "${BLUE}🚀 Executing command on VPS...${NC}"
    echo -e "${YELLOW}Command: $1${NC}"
    echo ""

    ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_HOST}" "$1"

else
    # Interactive mode
    echo -e "${BLUE}🔌 Connecting to VPS Hermes AI...${NC}"
    echo ""
    echo -e "${YELLOW}Tip: To exit, type 'exit' or press Ctrl+D${NC}"
    echo ""

    ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_HOST}"
fi

echo ""
echo -e "${GREEN}✅ Connection closed${NC}"
