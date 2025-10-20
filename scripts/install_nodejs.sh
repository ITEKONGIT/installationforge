#!/bin/bash

# install_nodejs.sh: Install Node.js 18 LTS - Remote Chaining Version
# This script is downloaded and executed by setup_exploit_forge.sh

set -e
SCRIPT_BASE_URL="https://installationforge.netlify.app"
LOG_FILE="install_nodejs.log"
DEBUG=0
INSTALL_DIR="$HOME/forgephish-install"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"; }
debug_log() { [ $DEBUG -eq 1 ] && log "DEBUG: $1"; }

# Parse args
while [ $# -gt 0 ]; do
    case "$1" in
        --debug=*) DEBUG=${1#*=}; shift ;;
        --base-url=*) SCRIPT_BASE_URL="${1#*=}"; shift ;;
        *) shift ;;
    esac
done

# Navigate to installation directory
cd "$INSTALL_DIR"
log "Working directory: $(pwd)"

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

# Detect OS (your existing code)
OS=$(uname -s)
case "$OS" in
    Linux*) OS_TYPE="Linux"; PKG_MANAGER=$(command -v apt >/dev/null && echo "apt" || echo "unknown") ;;
    Darwin*) OS_TYPE="macOS"; PKG_MANAGER="brew" ;;
    CYGWIN*|MINGW32*|MSYS*|MINGW*) OS_TYPE="Windows"; PKG_MANAGER="winget" ;;
    *) log "ERROR: Unsupported OS: $OS"; exit 1 ;;
esac
log "Detected OS: $OS_TYPE, Package Manager: $PKG_MANAGER"

# Check prerequisites (your existing code)
check_dep() {
    command -v "$1" >/dev/null 2>&1 || { log "ERROR: $1 is required"; exit 1; }
}
check_dep curl
[ "$OS_TYPE" = "Windows" ] && check_dep winget
[ "$OS_TYPE" = "macOS" ] && check_dep brew
[ "$OS_TYPE" = "Linux" ] && [ "$PKG_MANAGER" = "apt" ] || { log "ERROR: Only apt-based Linux supported"; exit 1; }

# Install Node.js (your existing function - keep as is)
install_nodejs() {
    if command -v node >/dev/null 2>&1 && [ "$(node -v | grep v18)" ]; then
        log "Node.js 18 already installed"
        return
    fi
    log "Installing Node.js 18 LTS..."
    if [ "$OS_TYPE" = "Linux" ]; then
        curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
        sudo apt update
        sudo apt install -y nodejs
    elif [ "$OS_TYPE" = "macOS" ]; then
        brew install node@18
        brew link node@18
    elif [ "$OS_TYPE" = "Windows" ]; then
        winget install -e --id OpenJS.NodeJS.LTS
        log "Node.js installed. Ensure it's in PATH (restart terminal if needed)."
    fi
    # Verify installation
    if command -v node >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
        log "Node.js $(node -v) and npm $(npm -v) installed successfully"
    else
        log "ERROR: Node.js installation failed"
        exit 1
    fi
}

main() {
    log "=== Starting Node.js Installation ==="
    
    install_nodejs
    
    log "✓ Node.js installation completed successfully"
    
    # Chain to next script - this REPLACES the current process
    chain_to_script "setup_auth.sh" "--debug=$DEBUG"
}

# Only run main if not sourced
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi