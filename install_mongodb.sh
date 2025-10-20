#!/bin/bash

# install_mongodb.sh: Install MongoDB 7.0 - Netlify Hosting Version
# Usage: curl -sSL https://installationforge.netlify.app/install_mongodb.sh | bash

set -e
SCRIPT_BASE_URL="https://installationforge.netlify.app"
LOG_FILE="install_mongodb.log"
DEBUG=0
INSTALL_DIR="$HOME/forgephish-install"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"; }
debug_log() { [ $DEBUG -eq 1 ] && log "DEBUG: $1"; }

# Parse args
while [ $# -gt 0 ]; do
    case "$1" in
        --debug) DEBUG=1; shift ;;
        --base-url=*) SCRIPT_BASE_URL="${1#*=}"; shift ;;
        *) shift ;;
    esac
done

# Create installation directory
mkdir -p "$INSTALL_DIR"
cd "$INSTALL_DIR"
log "Installation directory: $INSTALL_DIR"
log "Script source: $SCRIPT_BASE_URL"

# Universal script downloader
download_script() {
    local script_name="$1"
    local url="$SCRIPT_BASE_URL/scripts/$script_name"
    
    log "Downloading next script: $script_name"
    
    if command -v curl >/dev/null 2>&1; then
        if ! curl -fsSL -o "$script_name" "$url"; then
            log "ERROR: Failed to download $script_name from $url"
            exit 1
        fi
    elif command -v wget >/dev/null 2>&1; then
        if ! wget -q -O "$script_name" "$url"; then
            log "ERROR: Failed to download $script_name from $url"
            exit 1
        fi
    else
        log "ERROR: Neither curl nor wget available"
        exit 1
    fi
    
    chmod +x "$script_name"
    log "✓ Downloaded and made executable: $script_name"
}

# Verify script integrity
verify_script() {
    local script_name="$1"
    if [ ! -s "$script_name" ]; then
        log "ERROR: Downloaded script is empty: $script_name"
        exit 1
    fi
    if ! head -n 1 "$script_name" | grep -q "bash"; then
        log "ERROR: Downloaded file doesn't appear to be a bash script: $script_name"
        exit 1
    fi
}

# Chain to next script
chain_to_script() {
    local next_script="$1"
    local args="${2:-}"
    
    download_script "$next_script"
    verify_script "$next_script"
    
    log "Chaining to $next_script..."
    log "=== TRANSITIONING TO $next_script ==="
    
    # Execute the next script with same arguments and environment
    exec "./$next_script" --base-url="$SCRIPT_BASE_URL" ${args}
}

# Detect OS
OS=$(uname -s)
case "$OS" in
    Linux*) OS_TYPE="Linux"; PKG_MANAGER=$(command -v apt >/dev/null && echo "apt" || echo "unknown") ;;
    Darwin*) OS_TYPE="macOS"; PKG_MANAGER="brew" ;;
    CYGWIN*|MINGW32*|MSYS*|MINGW*) OS_TYPE="Windows"; PKG_MANAGER="winget" ;;
    *) log "ERROR: Unsupported OS: $OS"; exit 1 ;;
esac
log "Detected OS: $OS_TYPE, Package Manager: $PKG_MANAGER"

# Check prerequisites
check_dep() {
    command -v "$1" >/dev/null 2>&1 || { log "ERROR: $1 is required"; exit 1; }
}
check_dep curl
[ "$OS_TYPE" = "Windows" ] && check_dep winget
[ "$OS_TYPE" = "macOS" ] && check_dep brew
[ "$OS_TYPE" = "Linux" ] && [ "$PKG_MANAGER" = "apt" ] || { log "ERROR: Only apt-based Linux supported"; exit 1; }

# Install MongoDB
install_mongodb() {
    if command -v mongod >/dev/null 2>&1; then
        log "MongoDB already installed"
        return
    fi
    log "Installing MongoDB 7.0..."
    if [ "$OS_TYPE" = "Linux" ]; then
        sudo apt update
        sudo apt install -y gnupg curl
        curl -fsSL https://www.mongodb.org/static/pgp/server-7.0.asc | sudo gpg --dearmor -o /usr/share/keyrings/mongodb-server-7.0.gpg
        echo "deb [arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-7.0.gpg] https://repo.mongodb.org/apt/ubuntu jammy/mongodb-org/7.0 multiverse" | sudo tee /etc/apt/sources.list.d/mongodb-org-7.0.list
        sudo apt update
        sudo apt install -y mongodb-org
        sudo systemctl start mongod
        sudo systemctl enable mongod
    elif [ "$OS_TYPE" = "macOS" ]; then
        brew tap mongodb/brew
        brew install mongodb-community@7.0
        brew services start mongodb/brew/mongodb-community@7.0
    elif [ "$OS_TYPE" = "Windows" ]; then
        winget install -e --id MongoDB.Server
        log "MongoDB installed. Ensure it's running (check Services app)."
    fi
    # Verify installation
    if command -v mongod >/dev/null 2>&1; then
        log "MongoDB installed successfully"
    else
        log "ERROR: MongoDB installation failed"
        exit 1
    fi
}

# Test MongoDB
test_mongodb() {
    log "Testing MongoDB connection..."
    if mongo --port 27017 --eval 'db.runCommand({ ping: 1 })' >/dev/null 2>&1; then
        log "MongoDB is running"
    else
        log "ERROR: MongoDB not running"
        exit 1
    fi
}

main() {
    log "=== Starting ForgePhish Installation ==="
    log "Script Source: $SCRIPT_BASE_URL"
    
    install_mongodb
    test_mongodb
    
    log "✓ MongoDB phase completed successfully"
    
    # Chain to next script - this REPLACES the current process
    chain_to_script "setup_exploit_forge.sh" "--debug=$DEBUG"
}

# Only run main if not sourced
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi