#!/bin/bash

# VitoDeploy Multi-Workstation Setup Script
# Install command: curl -fsSL https://your-domain.com/vitodeploy-install.sh | bash

set -e  # Exit on any error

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

print_header() {
    echo -e "${GREEN}================================${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}================================${NC}"
}

# Check if running with sudo
if [[ $EUID -eq 0 ]]; then
    print_error "This script should not be run as root. Run as a regular user."
    exit 1
fi

print_header "VitoDeploy Multi-Workstation Installer"

# Check prerequisites
print_status "Checking prerequisites..."

if ! command -v docker &> /dev/null; then
    print_error "Docker is not installed. Please install Docker Desktop first."
    print_status "Visit: https://www.docker.com/products/docker-desktop"
    exit 1
else
    print_status "✓ Docker is installed"
fi

if ! docker-compose --version &> /dev/null; then
    print_error "Docker Compose is not available"
    exit 1
else
    print_status "✓ Docker Compose is available"
fi

# Get installation directory from user
read -p "Enter installation directory (default: $HOME/vitodeploy-setup): " INSTALL_DIR
INSTALL_DIR=${INSTALL_DIR:-"$HOME/vitodeploy-setup"}

if [[ -d "$INSTALL_DIR" ]]; then
    print_warning "Directory $INSTALL_DIR already exists"
    read -p "Continue anyway? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_error "Installation cancelled"
        exit 1
    fi
else
    mkdir -p "$INSTALL_DIR"
    print_status "Created directory: $INSTALL_DIR"
fi

# Prepare for SSH key setup (this would typically be done by the user separately)
print_status "SSH key setup required:"
echo "1. You need to provide the VitoDeploy management SSH private key"
echo "2. Enter the path to your private key file when prompted"
echo ""

read -p "Enter path to SSH private key (e.g., /path/to/vitodeploy_management_key): " SSH_PRIVATE_KEY

if [[ ! -f "$SSH_PRIVATE_KEY" ]]; then
    print_error "SSH private key file not found: $SSH_PRIVATE_KEY"
    exit 1
fi

# Copy SSH key to installation directory
cp "$SSH_PRIVATE_KEY" "$INSTALL_DIR/vps_key"
chmod 600 "$INSTALL_DIR/vps_key"

# Create SSH directory structure
mkdir -p "$INSTALL_DIR/ssh_keys"
cp "$INSTALL_DIR/vps_key" "$INSTALL_DIR/ssh_keys/vps_key"
chmod 600 "$INSTALL_DIR/ssh_keys/vps_key"

# Create SSH config
cat > "$INSTALL_DIR/ssh_keys/config" << 'EOF'
Host *
    UserKnownHostsFile ~/.ssh/known_hosts
    StrictHostKeyChecking no
    IdentityFile ~/.ssh/vps_key
    IdentitiesOnly yes
    ServerAliveInterval 60
    ServerAliveCountMax 3
EOF

chmod 600 "$INSTALL_DIR/ssh_keys/config"

print_status "SSH configuration created"

# Create Docker Compose file
cat > "$INSTALL_DIR/docker-compose.vitodeploy.yml" << 'EOF'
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

print_status "Docker Compose configuration created"

# Create environment file
cat > "$INSTALL_DIR/.env.vitodeploy" << 'EOF'
# VitoDeploy Configuration
APP_KEY=base64:yBHBVCK4KbGhfhXhIhGyz4mTg+siOqWi/iAz3W0FqSk=
APP_URL=http://localhost:8083
ADMIN_NAME=admin
ADMIN_EMAIL=admin@localhost.local
ADMIN_PASSWORD=password123

# Auto-Configuration Settings (uncomment and set to enable)
# AUTO_CONFIG_VPS=1
# VPS_IP=your-vps-ip-here
# VPS_USERNAME=root
# VPS_PORT=22
EOF

print_status "Environment configuration created"

# Create VitoDeploy manager script
cat > "$INSTALL_DIR/vitodeploy-manager.sh" << 'EOF'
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
    echo "  configure - Run server auto-configuration"
    echo "  update    - Pull latest VitoDeploy image and restart"
    echo "  cleanup   - Remove stopped containers and unused volumes"
    echo "  help      - Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 start"
    echo "  $0 logs"
    echo "  $0 restart"
    echo "  $0 configure VPS_IP=username@192.168.1.100"
}

start_services() {
    echo "Starting VitoDeploy services..."
    cd "$(dirname "$0")" && docker-compose -f "$DOCKER_COMPOSE_FILE" --env-file "$ENV_FILE" up -d
    echo "VitoDeploy services started!"
    echo "Access at: http://localhost:8083"
    echo ""
    # Check if auto-configuration is enabled
    if grep -q "^AUTO_CONFIG_VPS=1" "$ENV_FILE" 2>/dev/null; then
        echo "Auto-configuration is enabled in .env.vitodeploy"
        echo "After services start, run: $0 configure"
    fi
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

configure_server() {
    echo "Server auto-configuration settings:"
    echo "- Check .env.vitodeploy for configuration variables"
    echo "- Uncomment AUTO_CONFIG_VPS=1 to enable"
    echo "- Set VPS_IP, VPS_USERNAME, VPS_PORT as needed"
    echo ""
    echo "Manual server configuration:"
    echo "- Visit http://localhost:8083"
    echo "- Go to Servers -> Add New Server"
    echo "- SSH key is pre-configured for easy setup"
    
    # Check if auto-config vars are set
    if [ -f "$ENV_FILE" ]; then
        AUTO_CONFIG=$(grep "^AUTO_CONFIG_VPS=" "$ENV_FILE" | cut -d'=' -f2)
        if [ "$AUTO_CONFIG" = "1" ]; then
            VPS_IP=$(grep "^VPS_IP=" "$ENV_FILE" | cut -d'=' -f2)
            VPS_USER=$(grep "^VPS_USERNAME=" "$ENV_FILE" | cut -d'=' -f2)
            if [ -n "$VPS_IP" ]; then
                echo ""
                echo "Auto-configuration will attempt to add:"
                echo "- Server: $VPS_IP"
                echo "- Username: ${VPS_USER:-root}"
                echo ""
                echo "Note: Automatic server API integration coming in future version."
                echo "For now, please add the server manually via the web interface."
            fi
        else
            echo ""
            echo "Auto-configuration is not enabled in .env.vitodeploy"
            echo "To enable: uncomment AUTO_CONFIG_VPS=1 in .env.vitodeploy"
        fi
    fi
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
    configure)
        configure_server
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

chmod +x "$INSTALL_DIR/vitodeploy-manager.sh"

print_status "Manager script created and made executable"

# Create quick start documentation
cat > "$INSTALL_DIR/README.md" << EOF
# VitoDeploy Management Setup

## Quick Start

1. **Start Services**:
   \`\`\`bash
   cd $INSTALL_DIR
   ./vitodeploy-manager.sh start
   \`\`\`

2. **Access Interface**: Visit http://localhost:8083

3. **Login Credentials**:
   - Username: admin
   - Email: admin@localhost.local
   - Password: password123

## Auto-Configuration Setup

For automated server setup, edit the \`.env.vitodeploy\` file:

\`\`\`bash
# Enable auto-configuration
AUTO_CONFIG_VPS=1

# Set your VPS details
VPS_IP=your-vps-ip-address
VPS_USERNAME=root
VPS_PORT=22
\`\`\`

## Management Commands

- Start: \`./vitodeploy-manager.sh start\`
- Stop: \`./vitodeploy-manager.sh stop\`
- Restart: \`./vitodeploy-manager.sh restart\`
- Status: \`./vitodeploy-manager.sh status\`
- Logs: \`./vitodeploy-manager.sh logs\`
- Configure: \`./vitodeploy-manager.sh configure\`

## Next Steps

1. Change default admin password
2. Add your VPS server (auto-configured if enabled, or manual via UI)
3. Review security settings
4. Set up team access as needed

## Important Notes

- SSH key is configured in \`ssh_keys/\` directory
- Data is persisted in Docker volumes
- Change default credentials immediately
- Only perform operations during approved maintenance windows
- Auto-configuration is available via environment variables
EOF

print_status "Quick start documentation created"

print_header "Installation Complete!"

echo "To start using VitoDeploy:"
echo ""
echo "1. Navigate to the installation directory:"
echo "   cd $INSTALL_DIR"
echo ""
echo "2. Start the services:"
echo "   ./vitodeploy-manager.sh start"
echo ""
echo "3. Access the interface at: http://localhost:8083"
echo ""
echo "4. Login with the default credentials and change them"
echo ""
echo "For help with commands: ./vitodeploy-manager.sh help"
echo ""
print_status "Remember: Change default credentials immediately!"