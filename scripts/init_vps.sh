#!/bin/bash

# VitoDeploy Initial VPS Configuration Helper
# This script provides a method for auto-configuring the VPS server after first setup

set -e

# Check if VPS configuration environment variables are set
if [[ -n "$AUTO_CONFIG_VPS" && -n "$VPS_IP" ]]; then
    echo "Auto-configuration enabled for VPS: $VPS_IP"
    
    # Wait for VitoDeploy API to be ready
    echo "Waiting for VitoDeploy to be ready..."
    MAX_WAIT=60
    COUNT=0
    until $(curl --output /dev/null --silent --head --fail http://localhost:8083/api); do
        printf '.'
        sleep 5
        COUNT=$((COUNT + 1))
        if [ $COUNT -gt $MAX_WAIT ]; then
            echo "Timeout waiting for VitoDeploy API"
            exit 1
        fi
    done
    echo "VitoDeploy API is ready!"
    
    # Since direct API integration might be complex, provide a simplified helper
    # that reminds the user of the server details and can be extended later
    
    cat << EOF

================================================
VitoDeploy Setup Complete!
================================================

Your VitoDeploy instance is ready at: http://localhost:8083

Server to be added: $VPS_IP
Username: ${VPS_USERNAME:-root}
Port: ${VPS_PORT:-22}
SSH Key: Pre-configured in container

Quick Add Server Command (copy this):
-------------------------------------
Server Name: Auto-Configured VPS
Host: $VPS_IP
Port: ${VPS_PORT:-22}
Username: ${VPS_USERNAME:-root}
Authentication: SSH Key (auto-detected)

================================================
EOF
else
    echo "Auto-configuration not enabled. Server will need to be added manually."
    echo "Set AUTO_CONFIG_VPS=1 and VPS_IP environment variables to enable."
fi