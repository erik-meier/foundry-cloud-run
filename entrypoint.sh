#!/bin/bash
set -e

echo "=== Foundry VTT Entrypoint ==="

# Configuration
FOUNDRY_APP_DIR="/foundry/app"
FOUNDRY_DATA_DIR="${FOUNDRY_DATA:-/foundry/data}"
FOUNDRY_PORT="${FOUNDRY_PORT:-8080}"

# Function to download and install Foundry VTT
install_foundry() {
    echo "Checking Foundry VTT installation..."
    
    if [ -f "${FOUNDRY_APP_DIR}/resources/app/main.js" ]; then
        echo "Foundry VTT already installed"
        return 0
    fi
    
    echo "Installing Foundry VTT..."
    
    # Check required credentials
    if [ -z "${FOUNDRY_USERNAME}" ] || [ -z "${FOUNDRY_PASSWORD}" ]; then
        echo "ERROR: FOUNDRY_USERNAME and FOUNDRY_PASSWORD required for installation"
        exit 1
    fi
    
    # Create app directory
    mkdir -p "${FOUNDRY_APP_DIR}"
    
    # Get download URL from Foundry API
    echo "Authenticating with Foundry VTT..."
    
    # Build version parameter
    VERSION_PARAM=""
    if [ -n "${FOUNDRY_VERSION}" ]; then
        VERSION_PARAM="build=${FOUNDRY_VERSION}&"
    fi
    
    # Get signed download URL
    DOWNLOAD_URL=$(curl -s -X POST "https://api.foundryvtt.com/_api/signin" \
        -H "Content-Type: application/json" \
        -d "{\"username\":\"${FOUNDRY_USERNAME}\",\"password\":\"${FOUNDRY_PASSWORD}\"}" \
        | grep -o '"token":"[^"]*' | sed 's/"token":"//')
    
    if [ -z "${DOWNLOAD_URL}" ]; then
        echo "ERROR: Failed to authenticate with Foundry VTT"
        exit 1
    fi
    
    # Download Foundry VTT
    echo "Downloading Foundry VTT..."
    TEMP_ZIP="/tmp/foundry.zip"
    
    curl -s -o "${TEMP_ZIP}" \
        "https://foundryvtt.com/releases/download?${VERSION_PARAM}token=${DOWNLOAD_URL}"
    
    if [ ! -f "${TEMP_ZIP}" ]; then
        echo "ERROR: Failed to download Foundry VTT"
        exit 1
    fi
    
    # Extract Foundry VTT
    echo "Extracting Foundry VTT..."
    unzip -q "${TEMP_ZIP}" -d "${FOUNDRY_APP_DIR}"
    rm "${TEMP_ZIP}"
    
    echo "Foundry VTT installed successfully"
}

# Function to setup GCS mounting (if using gcsfuse)
setup_gcs() {
    if [ -n "${GCS_BUCKET_NAME}" ]; then
        echo "GCS bucket specified: ${GCS_BUCKET_NAME}"
        # Note: For Cloud Run, you'd typically use Cloud Storage FUSE or
        # implement a custom sync mechanism. This is a placeholder.
        # In production, you might want to:
        # 1. Use gcsfuse to mount the bucket
        # 2. Sync data on startup/shutdown
        # 3. Use a sidecar container for syncing
        echo "Note: GCS integration requires additional setup"
    fi
}

# Function to configure Foundry VTT
configure_foundry() {
    echo "Configuring Foundry VTT..."
    
    # Ensure data directory exists
    mkdir -p "${FOUNDRY_DATA_DIR}"
    mkdir -p "${FOUNDRY_DATA_DIR}/Config"
    mkdir -p "${FOUNDRY_DATA_DIR}/Data"
    mkdir -p "${FOUNDRY_DATA_DIR}/Logs"
    
    # Create options.json if it doesn't exist
    OPTIONS_FILE="${FOUNDRY_DATA_DIR}/Config/options.json"
    
    if [ ! -f "${OPTIONS_FILE}" ]; then
        echo "Creating options.json..."
        
        cat > "${OPTIONS_FILE}" <<EOF
{
  "port": ${FOUNDRY_PORT},
  "upnp": false,
  "fullscreen": false,
  "hostname": "${FOUNDRY_HOSTNAME:-}",
  "routePrefix": "${FOUNDRY_ROUTE_PREFIX:-}",
  "sslCert": null,
  "sslKey": null,
  "awsConfig": null,
  "dataPath": "${FOUNDRY_DATA_DIR}/Data",
  "proxySSL": ${FOUNDRY_PROXY_SSL:-false},
  "proxyPort": ${FOUNDRY_PROXY_PORT:-null},
  "minifyStaticFiles": true,
  "updateChannel": "stable",
  "language": "en.core",
  "upnpLeaseDuration": null,
  "world": null
}
EOF
    fi
    
    # Set license key if provided
    if [ -n "${FOUNDRY_LICENSE_KEY}" ]; then
        echo "Setting license key..."
        LICENSE_FILE="${FOUNDRY_DATA_DIR}/Config/license.json"
        echo "{\"license\": \"${FOUNDRY_LICENSE_KEY}\"}" > "${LICENSE_FILE}"
    fi
    
    # Set admin key if provided
    if [ -n "${FOUNDRY_ADMIN_KEY}" ]; then
        echo "Admin key configured"
        export FOUNDRY_ADMIN_PASSWORD="${FOUNDRY_ADMIN_KEY}"
    fi
}

# Function to start Foundry VTT
start_foundry() {
    echo "Starting Foundry VTT..."
    echo "Data directory: ${FOUNDRY_DATA_DIR}"
    echo "Port: ${FOUNDRY_PORT}"
    echo "Hostname: ${FOUNDRY_HOSTNAME:-not set}"
    
    # Start Foundry VTT
    cd "${FOUNDRY_APP_DIR}"
    exec node resources/app/main.js \
        --dataPath="${FOUNDRY_DATA_DIR}" \
        --port="${FOUNDRY_PORT}" \
        ${FOUNDRY_ADMIN_KEY:+--adminKey="${FOUNDRY_ADMIN_KEY}"}
}

# Main execution
main() {
    echo "Starting Foundry VTT initialization..."
    
    # Install Foundry if needed
    install_foundry
    
    # Setup GCS integration if configured
    setup_gcs
    
    # Configure Foundry
    configure_foundry
    
    # Start Foundry VTT
    start_foundry
}

# Handle signals for graceful shutdown
trap 'echo "Received shutdown signal, stopping Foundry VTT..."; exit 0' SIGTERM SIGINT

# Run main function
main
