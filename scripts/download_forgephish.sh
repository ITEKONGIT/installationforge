#!/bin/bash

# download_forgephish.sh: Validate OTP and clone private repo
# This script is downloaded and executed by setup_auth.sh

set -e
SCRIPT_BASE_URL="https://installationforge.netlify.app"
LOG_FILE="download_forgephish.log"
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

# Check prerequisites
check_dep() {
    command -v "$1" >/dev/null 2>&1 || { log "ERROR: $1 is required"; exit 1; }
}
check_dep curl
check_dep git

# Validate OTP with Netlify Function
validate_otp() {
    log "Validating OTP with Netlify Function..."
    read -p "Enter OTP from your Google Authenticator app: " OTP_TOKEN
    
    # Netlify Functions URL
    VALIDATION_URL="https://installationforge.netlify.app/.netlify/functions/validate-otp"
    
    RESPONSE=$(curl -s -X POST "$VALIDATION_URL" \
        -H "Content-Type: application/json" \
        -d "{\"token\": \"$OTP_TOKEN\"}")
    
    if echo "$RESPONSE" | grep -q '"valid": true'; then
        log "✓ OTP validated successfully"
        
        # Extract the GitHub PAT from response
        GITHUB_PAT=$(echo "$RESPONSE" | grep -o '"github_token":"[^"]*' | cut -d'"' -f4)
        
        if [ -n "$GITHUB_PAT" ]; then
            export GITHUB_PAT
            log "GitHub token received successfully"
        else
            log "ERROR: No GitHub token received from server"
            exit 1
        fi
    else
        log "ERROR: OTP validation failed"
        exit 1
    fi
}

# Clone the private repository
clone_repo() {
    log "Cloning ForgePhish private repository..."
    
    # Your private GitHub repo
    GITHUB_REPO_OWNER="exploit-forge"
    GITHUB_REPO_NAME="forgephishsimauth"
    
    # Use the GitHub PAT for authentication
    REPO_URL="https://$GITHUB_PAT@github.com/$GITHUB_REPO_OWNER/$GITHUB_REPO_NAME.git"
    
    log "Cloning from: https://github.com/$GITHUB_REPO_OWNER/$GITHUB_REPO_NAME.git"
    
    if git clone "$REPO_URL" .; then
        log "✓ Private repository cloned successfully"
        
        # Remove the PAT from environment for security
        unset GITHUB_PAT
        
        # Verify the clone
        if [ -d ".git" ] && [ -f "package.json" ]; then
            log "✓ Repository verified - package.json found"
        else
            log "WARNING: Repository might be incomplete"
        fi
    else
        log "ERROR: Failed to clone private repository"
        log "This usually means:"
        log "1. The GitHub token is invalid or expired"
        log "2. You don't have access to the repository"
        log "3. The repository URL is incorrect"
        exit 1
    fi
}

main() {
    log "=== Starting Private Repository Download ==="
    
    validate_otp
    clone_repo
    
    log "✓ Private repository download completed successfully"
    
    # Chain to final script
    chain_to_script "start_forgephish.sh" "--debug=$DEBUG"
}

# Only run main if not sourced
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi