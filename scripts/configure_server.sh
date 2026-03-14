#!/bin/bash

# VitoDeploy Server Auto-Configuration Script
# This script automatically configures the VPS server in VitoDeploy after startup

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_status "Waiting for VitoDeploy to become ready..."

# Wait for VitoDeploy to be ready
MAX_ATTEMPTS=30
ATTEMPT=0
while [ $ATTEMPT -lt $MAX_ATTEMPTS ]; do
    if curl -s -o /dev/null "http://localhost:8083"; then
        print_status "VitoDeploy is ready!"
        break
    else
        print_status "Waiting for VitoDeploy... ($((ATTEMPT + 1))/$MAX_ATTEMPTS)"
        sleep 10
        ATTEMPT=$((ATTEMPT + 1))
    fi
done

if [ $ATTEMPT -eq $MAX_ATTEMPTS ]; then
    print_error "VitoDeploy did not become ready in time"
    exit 1
fi

# Check if we have the required environment variables
if [[ -z "$VITODEPLOY_ADMIN_PASSWORD" ]] || [[ -z "$VPS_IP" ]] || [[ -z "$VPS_USERNAME" ]]; then
    print_error "Missing required environment variables:"
    echo "  VITODEPLOY_ADMIN_PASSWORD - Admin password for VitoDeploy"
    echo "  VPS_IP - IP address of the VPS to manage"
    echo "  VPS_USERNAME - Username for VPS (usually root)"
    echo ""
    echo "Usage: VITODEPLOY_ADMIN_PASSWORD='password' VPS_IP='xxx.xxx.xxx.xxx' VPS_USERNAME='root' $0"
    exit 1
fi

VITODEPLOY_PASSWORD="$VITODEPLOY_ADMIN_PASSWORD"
VPS_IP="${VPS_IP}"
VPS_USERNAME="${VPS_USERNAME:-root}"
VPS_PORT="${VPS_PORT:-22}"
VPS_NAME="${VPS_NAME:-Managed VPS}"

print_status "Starting server configuration..."
print_status "VPS: $VPS_USERNAME@$VPS_IP:$VPS_PORT"
print_status "Server Name: $VPS_NAME"

# Get CSRF token and login session
print_status "Getting authentication tokens..."
TEMP_FILE=$(mktemp)

# Get the login page to extract CSRF token
curl -s -c cookies.txt -b cookies.txt "http://localhost:8083/login" -o page.html

# Try to extract CSRF token (VitoDeploy is Laravel-based)
CSRF_TOKEN=$(grep -oP 'name="_token" value="\K[^"]*' page.html 2>/dev/null || echo "")

if [[ -z "$CSRF_TOKEN" ]]; then
    # Alternative: look for meta tag
    CSRF_TOKEN=$(grep -oP '<meta name="csrf-token" content="\K[^"]*' page.html 2>/dev/null || echo "")
fi

print_status "Attempting to login to VitoDeploy..."

# Attempt login
LOGIN_RESPONSE=$(curl -s -c cookies.txt -b cookies.txt \
    -X POST "http://localhost:8083/login" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    -H "Referer: http://localhost:8083/login" \
    -d "_token=$CSRF_TOKEN&email=admin@localhost.local&password=$VITODEPLOY_PASSWORD&remember=1" \
    -w "%{http_code}" -o login_response.txt)

HTTP_CODE=$(echo "$LOGIN_RESPONSE" | tail -c 4)
RESPONSE_BODY=$(echo "$LOGIN_RESPONSE" | head -n -3)

if [[ "$HTTP_CODE" != "302" && "$HTTP_CODE" != "200" ]]; then
    print_error "Login failed with HTTP code: $HTTP_CODE"
    cat login_response.txt
    exit 1
fi

# Check if login was redirected (successful) or if there was an error
if grep -q "dashboard\|home\|welcome" login_response.txt 2>/dev/null || [ "$HTTP_CODE" = "302" ]; then
    print_status "Successfully logged into VitoDeploy"
else
    if grep -q "incorrect\|error\|failed\|password\|credentials" login_response.txt 2>/dev/null; then
        print_error "Login failed - incorrect credentials"
        exit 1
    fi
    print_warning "Login response may indicate issues, but continuing..."
fi

# Small delay to ensure session is established
sleep 3

print_status "Attempting to add server: $VPS_NAME ($VPS_USERNAME@$VPS_IP)"

# If direct server API is available, use it
# Otherwise, provide instructions for alternative methods
print_status "Adding server to VitoDeploy..."

# Try to get the server creation page to extract CSRF token
curl -s -c cookies.txt -b cookies.txt "http://localhost:8083/servers/create" -o server_page.html

# Extract CSRF token from server creation page
SERVER_CSRF_TOKEN=$(grep -oP 'name="_token" value="\K[^"]*' server_page.html 2>/dev/null || echo "")
if [[ -z "$SERVER_CSRF_TOKEN" ]]; then
    SERVER_CSRF_TOKEN=$(grep -oP '<meta name="csrf-token" content="\K[^"]*' server_page.html 2>/dev/null || echo "")
fi

# Attempt to add server via API or form submission
ADD_SERVER_RESPONSE=$(curl -s -c cookies.txt -b cookies.txt \
    -X POST "http://localhost:8083/servers" \
    -H "Content-Type: application/x-www-form-urlencoded" \
    -H "Referer: http://localhost:8083/servers/create" \
    -d "_token=$SERVER_CSRF_TOKEN&name=$VPS_NAME&host=$VPS_IP&port=$VPS_PORT&user=$VPS_USERNAME&private_key_path=/root/.ssh/vps_key&identity_file=/root/.ssh/vps_key" \
    -w "%{http_code}" -o server_response.txt)

ADD_HTTP_CODE=$(echo "$ADD_SERVER_RESPONSE" | tail -c 4)

if [[ "$ADD_HTTP_CODE" = "200" || "$ADD_HTTP_CODE" = "302" || "$ADD_HTTP_CODE" = "201" ]]; then
    print_status "✅ Server successfully added to VitoDeploy!"
    print_status "Server: $VPS_NAME ($VPS_IP)"
    print_status "Access your server management at: http://localhost:8083"
else
    print_warning "⚠️  Server addition may have failed (HTTP $ADD_HTTP_CODE)"
    print_status "Current servers will need to be added manually through the UI"
    print_status "Server details:"
    echo "  - Name: $VPS_NAME"
    echo "  - Host: $VPS_IP"
    echo "  - Port: $VPS_PORT" 
    echo "  - User: $VPS_USERNAME"
    echo "  - SSH Key: Auto-configured"
fi

# Cleanup
rm -f cookies.txt page.html login_response.txt server_page.html server_response.txt 2>/dev/null

print_status "Server configuration process completed!"
print_status "Server dashboard: http://localhost:8083/servers"