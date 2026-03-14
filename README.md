# VitoDeploy Multi-Workstation Setup

This repository contains the complete distribution package for setting up VitoDeploy management environment on multiple workstations to manage VPS servers.

## 📦 Package Contents

### Files Included:
- `install.sh` - Main installation script
- `setup-files/` - Configuration templates and advanced Docker Compose
- `scripts/` - Helper scripts for setup and configuration
- `docs/` - Comprehensive documentation

### Pre-requisites:
- Docker Desktop installed and running
- Docker Compose available
- SSH client (standard on macOS/Linux)

## 🚀 Quick Installation

Run the following command to install VitoDeploy management environment:

```bash
curl -fsSL https://raw.githubusercontent.com/omeiza-workspace/vitodeploy-multi-workstation-setup/main/install.sh | bash
```

## 🔧 Manual Setup

1. Clone this repository
2. Run the installation script:
   ```bash
   ./install.sh
   ```
3. Follow the prompts to complete setup

## 🛡️ Security Notes

⚠️ **Important**: 
- The `install.sh` script requires you to provide your own SSH private key
- SSH private keys are **NOT** included in this repository for security
- Only public keys and configuration templates are provided

## 📋 Configuration

After installation, you can enable auto-configuration by:
1. Editing `.env.vitodeploy`
2. Uncommenting `AUTO_CONFIG_VPS=1`
3. Setting your VPS details

## 🤝 Multi-Workstation Setup

For teams managing servers from multiple workstations:
1. Generate a shared SSH key pair
2. Add the public key to your VPS
3. Distribute the private key securely to team members
4. Each member can run the installation script

## 📖 Documentation

Full documentation is available in:
- `docs/setup_instructions.md` - Setup instructions
- `docs/workflow.md` - Multi-workstation workflow

## ⚙️ Auto-Configuration

Environment variables available for auto-setup:
- `AUTO_CONFIG_VPS` - Enable/disable auto-configuration
- `VPS_IP` - Target VPS IP address
- `VPS_USERNAME` - SSH username (default: root)
- `VPS_PORT` - SSH port (default: 22)

## 🔗 Links

- [VitoDeploy Official](https://vitodeploy.com/)
- [Original Installation](https://vitodeploy.com/docs/getting-started/installation)

---

Made with ❤️ for DevOps Teams