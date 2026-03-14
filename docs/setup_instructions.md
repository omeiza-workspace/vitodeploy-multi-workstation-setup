# VitoDeploy Multi-Workstation Setup Guide

## Overview
This guide provides instructions for setting up VitoDeploy management environment on new workstations. The setup allows multiple team members to manage the shared VPS server.

## Prerequisites

### Required Software
- **Docker Desktop** (with Docker Compose)
- **macOS or Linux** (Windows WSL2 also supported)
- **SSH client** (standard on macOS/Linux)
- **Git** (optional, for version control)

### Pre-requisites Checklist
- [ ] Docker is installed and running
- [ ] Docker Compose is available (`docker-compose --version`)
- [ ] Internet connection
- [ ] Access to the VitoDeploy setup package

## Package Contents

### Files Included
```
vitodeploy_distribution/
├── setup-files/
│   ├── vitodeploy_management_key        # SSH private key
│   └── vitodeploy_management_key.pub    # SSH public key
├── scripts/
│   └── setup_vitodeploy.sh              # Setup script
└── docs/
    └── setup_instructions.md            # This document
```

## Setup Process

### Automatic Setup (Recommended)

1. **Extract the Package**
   ```bash
   tar -xzf vitodeploy_setup_package.tar.gz
   cd vitodeploy_distribution
   ```

2. **Run the Setup Script**
   ```bash
   ./scripts/setup_vitodeploy.sh
   ```

3. **Follow the Prompts**
   - Enter your VPS IP address
   - Enter your VPS root password (if prompted)
   - Choose the local setup directory (default: `~/vitodeploy-setup`)

4. **Verify Setup**
   - The script will test SSH connectivity
   - It will create all necessary configuration files

### Manual Setup (Alternative)

1. **Create Setup Directory**
   ```bash
   mkdir ~/vitodeploy-setup
   cd ~/vitodeploy-setup
   ```

2. **Copy SSH Key**
   ```bash
   cp ../path/to/vitodeploy_management_key ~/vitodeploy-setup/vps_key
   chmod 600 ~/vitodeploy-setup/vps_key
   ```

3. **Create SSH Configuration**
   ```bash
   mkdir -p ~/vitodeploy-setup/ssh_keys
   cp ~/vitodeploy-setup/vps_key ~/vitodeploy-setup/ssh_keys/vps_key
   chmod 600 ~/vitodeploy-setup/ssh_keys/vps_key
   ```

4. **Create SSH Config File**
   ```bash
   cat > ~/vitodeploy-setup/ssh_keys/config << EOF
   Host *
       UserKnownHostsFile ~/.ssh/known_hosts
       StrictHostKeyChecking no
       IdentityFile ~/.ssh/vps_key
       IdentitiesOnly yes
       ServerAliveInterval 60
       ServerAliveCountMax 3
   EOF
   chmod 600 ~/vitodeploy-setup/ssh_keys/config
   ```

5. **Create Docker Compose File**
   Copy the `docker-compose.vitodeploy.yml` file as provided in the setup files.

## Configuration Files

### Environment File
An `.env.vitodeploy` file will be created with:
- `APP_KEY`: Encryption key for Laravel application
- `APP_URL`: URL for accessing VitoDeploy interface
- Admin credentials (to be changed after first login)

### Docker Compose Configuration
The `docker-compose.vitodeploy.yml` file includes:
- VitoDeploy service (on port 8083)
- Redis service for caching/queues
- Proper volume mounts for persistence
- SSH key volume mounting

## Starting VitoDeploy

### Using the Manager Script
```bash
cd ~/vitodeploy-setup
./vitodeploy-manager.sh start
```

### Accessing the Interface
- Open browser to: `http://localhost:8083`
- Login with default credentials:
  - Username: `admin`
  - Email: `admin@localhost.local`
  - Password: `password123`

### Changing Default Credentials
1. Log in to VitoDeploy
2. Go to Profile → Change Password
3. Update the email and username as needed

## Adding the VPS Server

### Manual Addition (Default Method)
1. **Navigate to Servers** → Add New Server
2. **Server Details**:
   - Hostname: VPS IP address provided during setup
   - Port: 22
   - Username: root
3. **Authentication Method**:
   - Select "SSH Key"
   - The key is pre-configured
4. **Save and Test Connection**

### Automatic Configuration (Advanced Method)
1. **Edit Environment File**:
   ```bash
   nano ~/vitodeploy-setup/.env.vitodeploy
   ```

2. **Uncomment and Configure Auto-Settings**:
   ```bash
   # Enable auto-configuration
   AUTO_CONFIG_VPS=1
   VPS_IP=your-vps-ip-here
   VPS_USERNAME=root
   VPS_PORT=22
   ```

3. **Restart Services**:
   ```bash
   ./vitodeploy-manager.sh restart
   ```

4. **Check Configuration Status**:
   ```bash
   ./vitodeploy-manager.sh configure
   ```

The auto-configuration will be available in future versions of this package to fully automate server setup.

## Security Considerations

### SSH Key Security
- **Protect the private key** (`vps_key`)
- **Do not commit** the key to version control
- **Use file permissions** (600 for private key)
- **Distribute keys securely** (encrypted channels)

### VitoDeploy Security
- **Change default passwords** immediately
- **Use strong, unique passwords**
- **Enable two-factor authentication** if available
- **Limit concurrent modifications** to prevent conflicts

## Troubleshooting

### SSH Connection Issues
- Verify the SSH key was added to the VPS
- Check file permissions: `chmod 600 ~/vitodeploy-setup/vps_key`
- Test manually: `ssh -i ~/vitodeploy-setup/vps_key root@your.vps.ip`

### Docker Issues
- Ensure Docker Desktop is running
- Check Docker daemon status
- Clear Docker cache if needed: `docker system prune`

### VitoDeploy Interface Not Loading
- Check port 8083 availability
- Verify Docker containers are running: `docker ps`
- Check VitoDeploy logs: `docker logs vitodeploy-app`

## Team Collaboration Guidelines

### Best Practices
- **Communicate major changes** before implementing
- **Avoid simultaneous server modifications**
- **Test changes on staging** before applying to production
- **Keep documentation updated**

### Operation Protocols
- One person "owns" a deployment at a time
- Use ticketing system to track server changes
- Schedule maintenance windows for major updates
- Maintain shared runbooks for common operations

## Package Distribution

### Secure Distribution Methods
- **Encrypted zip/tar** packages
- **Secure file transfer** (SFTP, encrypted cloud storage)
- **Hash verification** (provide checksums)
- **Expiry dates** for temporary access

### Revocation Procedures
- Generate new SSH keys when team members leave
- Update authorized_keys on VPS with new keys
- Distribute new setup packages
- Document key rotation procedures