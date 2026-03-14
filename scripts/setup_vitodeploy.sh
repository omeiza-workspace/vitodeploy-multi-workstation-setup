#!/bin/bash

# VitoDeploy Multi-Workstation Setup Script
# This script sets up VitoDeploy management environment on a new workstation

set -e  # Exit on any error

echo "=== VitoDeploy Multi-Workstation Setup ==="

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if running on macOS/Linux
if [[ "$OSTYPE" == "darwin"* ]]; then
    PLATFORM="macOS"
elif [[ "$OSTYPE" == "linux-gnu"* ]]; then
    PLATFORM="linux"
else
    print_error "Unsupported platform: $OSTYPE"
    exit 1
fi

print_status "Detected platform: $PLATFORM"

# Check prerequisites
print_status "Checking prerequisites..."

# Check if Docker is installed
if ! command -v docker &> /dev/null; then
    print_error "Docker is not installed. Please install Docker Desktop first."
    exit 1
else
    print_status "Docker is installed"
fi

# Check if Docker Compose is available
if ! docker-compose --version &> /dev/null; then
    print_error "Docker Compose is not available"
    exit 1
else
    print_status "Docker Compose is available"
fi

# Check if the setup files exist
SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../setup-files" && pwd)"
PRIVATE_KEY="$SETUP_DIR/vitodeploy_management_key"
PUBLIC_KEY="$SETUP_DIR/vitodeploy_management_key.pub"

if [[ ! -f "$PRIVATE_KEY" ]]; then
    print_error "Private key not found: $PRIVATE_KEY"
    exit 1
fi

if [[ ! -f "$PUBLIC_KEY" ]]; then
    print_error "Public key not found: $PUBLIC_KEY"
    exit 1
fi

print_status "Setup files found"

# Get VPS information from user
echo
read -p "Enter your VPS IP address: " VPS_IP
read -s -p "Enter your VPS root password (if needed): " VPS_ROOT_PASSWORD
echo
read -p "Enter the local directory for VitoDeploy setup: " -e -i "$HOME/vitodeploy-setup" LOCAL_SETUP_DIR

# Create local setup directory
if [[ ! -d "$LOCAL_SETUP_DIR" ]]; then
    mkdir -p "$LOCAL_SETUP_DIR"
    print_status "Created directory: $LOCAL_SETUP_DIR"
else
    print_warning "Directory $LOCAL_SETUP_DIR already exists"
    read -p "Continue with existing directory? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_error "Setup cancelled"
        exit 1
    fi
fi

# Copy SSH key to local directory and set permissions
cp "$PRIVATE_KEY" "$LOCAL_SETUP_DIR/vps_key"
cp "$PUBLIC_KEY" "$LOCAL_SETUP_DIR/vps_key.pub"

chmod 600 "$LOCAL_SETUP_DIR/vps_key"
chmod 644 "$LOCAL_SETUP_DIR/vps_key.pub"

print_status "Copied and set permissions for SSH keys"

# Create Docker Compose file
cat > "$LOCAL_SETUP_DIR/docker-compose.vitodeploy.yml" << 'EOF'
version: '3.8'

services:
  vitodeploy:
    image: vitodeploy/vito:latest
    container_name: vitodeploy-app
    ports:
      - "8083:80"
    environment:
      APP_KEY: ${APP_KEY:-base64:yBHBVCK4KbGhfhXhIhGyz4mTg+siOqWi/iAz3W0FqSk=}
      APP_URL: ${APP_URL:-http://localhost:8083}
      NAME: ${ADMIN_NAME:-admin}
      EMAIL: ${ADMIN_EMAIL:-admin@localhost.local}
      PASSWORD: ${ADMIN_PASSWORD:-password123}
      DB_CONNECTION: sqlite
      REDIS_HOST: redis
      QUEUE_CONNECTION: redis
    volumes:
      - vitodeploy_storage:/var/www/html/storage
      - vitodeploy_plugins:/var/www/html/app/Vito/Plugins
      - ./ssh_keys:/root/.ssh:rw
    depends_on:
      - redis
    restart: unless-stopped
    extra_hosts:
      - "host.docker.internal:host-gateway"

  redis:
    image: redis:alpine
    container_name: vitodeploy-redis
    volumes:
      - vitodeploy_redis_data:/data
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  vitodeploy_storage:
    driver: local
  vitodeploy_plugins:
    driver: local
  vitodeploy_redis_data:
    driver: local
EOF

print_status "Created Docker Compose file"

# Create SSH directory structure
mkdir -p "$LOCAL_SETUP_DIR/ssh_keys"
cp "$PRIVATE_KEY" "$LOCAL_SETUP_DIR/ssh_keys/vps_key"
chmod 600 "$LOCAL_SETUP_DIR/ssh_keys/vps_key"

cat > "$LOCAL_SETUP_DIR/ssh_keys/config" << EOF
Host *
    UserKnownHostsFile ~/.ssh/known_hosts
    StrictHostKeyChecking no
    IdentityFile ~/.ssh/vps_key
    IdentitiesOnly yes
    ServerAliveInterval 60
    ServerAliveCountMax 3
EOF

chmod 600 "$LOCAL_SETUP_DIR/ssh_keys/config"

print_status "Created SSH configuration"

# Create environment file
cat > "$LOCAL_SETUP_DIR/.env.vitodeploy" << EOF
# VitoDeploy Configuration
APP_KEY=base64:yBHBVCK4KbGhfhXhIhGyz4mTg+siOqWi/iAz3W0FqSk=
APP_URL=http://localhost:8083
ADMIN_NAME=admin
ADMIN_EMAIL=admin@localhost.local
ADMIN_PASSWORD=password123
EOF

print_status "Created environment file"

# Create VitoDeploy manager script
cat > "$LOCAL_SETUP_DIR/vitodeploy-manager.sh" << 'EOF'
#!/bin/bash

# VitoDeploy Manager Script
# Simple script to manage VitoDeploy Docker Compose services

DOCKER_COMPOSE_FILE="$(dirname "$0")/docker-compose.vitodeploy.yml"
ENV_FILE="$(dirname "$0")/.env.vitodeploy"

show_help() {
    echo "VitoDeploy Manager"
    echo ""
    echo "Usage: $0 [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  start     - Start VitoDeploy services"
    echo "  stop      - Stop VitoDeploy services"
    echo "  restart   - Restart VitoDeploy services"
    echo "  status    - Show status of VitoDeploy services"
    echo "  logs      - Show VitoDeploy logs (follow mode)"
    echo "  logs-once - Show VitoDeploy logs (once)"
    echo "  update    - Pull latest VitoDeploy image and restart"
    echo "  cleanup   - Remove stopped containers and unused volumes"
    echo "  help      - Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 start"
    echo "  $0 logs"
    echo "  $0 restart"
}

start_services() {
    echo "Starting VitoDeploy services..."
    cd "$(dirname "$0")" && docker-compose -f "$DOCKER_COMPOSE_FILE" --env-file "$ENV_FILE" up -d
    echo "VitoDeploy services started!"
    echo "Access at: http://localhost:8083"
}

stop_services() {
    echo "Stopping VitoDeploy services..."
    cd "$(dirname "$0")" && docker-compose -f "$DOCKER_COMPOSE_FILE" --env-file "$ENV_FILE" down
    echo "VitoDeploy services stopped!"
}

restart_services() {
    echo "Restarting VitoDeploy services..."
    stop_services
    sleep 2
    start_services
}

show_status() {
    echo "Status of VitoDeploy services:"
    docker ps | grep vitodeploy
}

show_logs() {
    echo "Showing VitoDeploy logs (press Ctrl+C to exit)..."
    docker logs -f vitodeploy-app
}

show_logs_once() {
    echo "Showing VitoDeploy logs..."
    docker logs vitodeploy-app
}

update_services() {
    echo "Updating VitoDeploy to latest version..."
    stop_services
    echo "Pulling latest VitoDeploy image..."
    docker pull vitodeploy/vito:latest
    start_services
    echo "VitoDeploy updated and restarted!"
}

cleanup_resources() {
    echo "Cleaning up unused Docker resources..."
    docker system prune -f
    echo "Cleanup complete!"
}

case "$1" in
    start)
        start_services
        ;;
    stop)
        stop_services
        ;;
    restart)
        restart_services
        ;;
    status)
        show_status
        ;;
    logs)
        show_logs
        ;;
    "logs-once")
        show_logs_once
        ;;
    update)
        update_services
        ;;
    cleanup)
        cleanup_resources
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        if [ -z "$1" ]; then
            show_help
        else
            echo "Unknown command: $1"
            echo ""
            show_help
        fi
        ;;
esac
EOF

chmod +x "$LOCAL_SETUP_DIR/vitodeploy-manager.sh"

print_status "Created VitoDeploy manager script"

# Create documentation
cat > "$LOCAL_SETUP_DIR/VITODEPLOY_SETUP.md" << EOF
# VitoDeploy Multi-Workstation Setup

## Overview
This setup is configured for managing your VPS server from this workstation.

## Connection Information
- **VPS IP**: $VPS_IP
- **SSH Key**: Automatically configured
- **VitoDeploy Interface**: http://localhost:8083

## Quick Start

1. **Start Services**:
   \`\`\`
   cd $LOCAL_SETUP_DIR
   ./vitodeploy-manager.sh start
   \`\`\`

2. **Access Interface**: Visit http://localhost:8083

3. **Add Server**: In VitoDeploy, add server with:
   - Host: $VPS_IP
   - User: root
   - Authentication: SSH Key (automatic)

## Important Notes

- The SSH key is pre-configured for VPS access
- Do not share the private key file with unauthorized users
- Contact administrator for access to the VPS
- Only one person should perform major operations at a time
EOF

print_status "Created documentation"

# Test SSH connection
print_status "Testing SSH connection to VPS..."
if ssh -i "$LOCAL_SETUP_DIR/ssh_keys/vps_key" -o "StrictHostKeyChecking=no" -o "ConnectTimeout=5" root@$VPS_IP "echo 'SSH connection successful'" 2>/dev/null; then
    print_status "SSH connection successful!"
else
    print_warning "SSH connection failed. Please verify the key was added to the VPS."
    echo "Manually add the public key to your VPS:"
    echo "cat $LOCAL_SETUP_DIR/ssh_keys/vps_key.pub | ssh root@$VPS_IP \"mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys\""
fi

print_status "Setup completed!"
echo
print_status "To start VitoDeploy, run:"
echo "  cd $LOCAL_SETUP_DIR"
echo "  ./vitodeploy-manager.sh start"
echo
print_status "Access VitoDeploy at: http://localhost:8083"