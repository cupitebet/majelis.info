#!/bin/bash

################################################################################
# VPS Hermes AI Information Script
#
# Script untuk cek info dan status VPS Hermes AI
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
echo -e "${BLUE}VPS Hermes AI System Info${NC}"
echo -e "${BLUE}================================${NC}"
echo ""

# Run comprehensive info command
ssh -p "$VPS_PORT" "${VPS_USER}@${VPS_HOST}" bash << 'ENDSSH'

# Colors for remote
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}=== SYSTEM INFO ===${NC}"
echo "Hostname: $(hostname)"
echo "Kernel: $(uname -r)"
echo "OS: $(cat /etc/os-release | grep PRETTY_NAME | cut -d'"' -f2)"
echo "Uptime: $(uptime -p)"

echo -e "\n${BLUE}=== CPU INFO ===${NC}"
lscpu | grep "Model name" | sed 's/Model name:/CPU:/'
echo "CPU Cores: $(nproc)"
echo "Load Average: $(uptime | awk -F'load average:' '{print $2}')"

echo -e "\n${BLUE}=== MEMORY INFO ===${NC}"
free -h | grep -v "^Swap"

echo -e "\n${BLUE}=== DISK USAGE ===${NC}"
df -h | grep -E "^/dev|Filesystem"

echo -e "\n${BLUE}=== NETWORK INFO ===${NC}"
echo "Public IP: $(curl -s ifconfig.me || echo 'Unable to fetch')"
echo "Interfaces:"
ip -br addr | grep -v "^lo"

echo -e "\n${BLUE}=== WEB SERVER STATUS ===${NC}"
if systemctl is-active --quiet nginx 2>/dev/null; then
    echo -e "${GREEN}✅ Nginx: Running${NC}"
    nginx -v 2>&1 | sed 's/nginx version: /Version: /'
elif systemctl is-active --quiet apache2 2>/dev/null; then
    echo -e "${GREEN}✅ Apache: Running${NC}"
    apache2 -v | head -1 | sed 's/Server version: /Version: /'
else
    echo -e "${YELLOW}⚠️  No web server detected${NC}"
fi

echo -e "\n${BLUE}=== DATABASE STATUS ===${NC}"
if systemctl is-active --quiet mysql 2>/dev/null; then
    echo -e "${GREEN}✅ MySQL: Running${NC}"
    mysql --version | sed 's/mysql  Ver /Version: /'
elif systemctl is-active --quiet mariadb 2>/dev/null; then
    echo -e "${GREEN}✅ MariaDB: Running${NC}"
    mysql --version | sed 's/mysql  Ver /Version: /'
elif systemctl is-active --quiet postgresql 2>/dev/null; then
    echo -e "${GREEN}✅ PostgreSQL: Running${NC}"
    psql --version
else
    echo -e "${YELLOW}⚠️  No database server detected${NC}"
fi

echo -e "\n${BLUE}=== INSTALLED SOFTWARE ===${NC}"
for cmd in php node python3 docker git; do
    if command -v $cmd &> /dev/null; then
        version=$($cmd --version 2>&1 | head -1)
        echo -e "${GREEN}✅${NC} $cmd: $version"
    else
        echo -e "${RED}❌${NC} $cmd: Not installed"
    fi
done

echo -e "\n${BLUE}=== ACTIVE SERVICES ===${NC}"
systemctl list-units --type=service --state=running --no-pager | \
    grep -E "nginx|apache|mysql|mariadb|postgresql|docker|redis|memcached" | \
    awk '{print $1}' || echo "No major services found"

echo -e "\n${BLUE}=== SECURITY ===${NC}"
echo "Firewall (UFW): $(sudo ufw status | head -1 | awk '{print $2}')"
echo "Fail2Ban: $(systemctl is-active fail2ban 2>/dev/null || echo 'Not installed')"

echo -e "\n${BLUE}=== LAST LOGINS ===${NC}"
last -n 5 -a | head -6

ENDSSH

echo ""
echo -e "${GREEN}✅ Info retrieved successfully${NC}"
