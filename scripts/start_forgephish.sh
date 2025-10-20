#!/bin/bash

# start_forgephish.sh: Start ForgePhish server - Remote Chaining Version
# This script is downloaded and executed by download_forgephish.sh

set -e
SCRIPT_BASE_URL="https://installationforge.netlify.app"
LOG_FILE="start_forgephish.log"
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

# Check prerequisites
check_dep() {
    command -v "$1" >/dev/null 2>&1 || { log "ERROR: $1 is required"; exit 1; }
}
check_dep npm
check_dep node
check_dep curl

# Install dependencies
install_deps() {
    log "Installing npm dependencies..."
    if npm install; then
        log "✓ Dependencies installed successfully"
    else
        log "ERROR: npm install failed"
        exit 1
    fi
}

# Start server
start_server() {
    log "Starting ForgePhish server..."
    
    # Try different server entry points
    local server_started=false
    local SERVER_PID=""
    
    if [ -f "server.js" ]; then
        node server.js &
        SERVER_PID=$!
        server_started=true
    elif [ -f "app.js" ]; then
        node app.js &
        SERVER_PID=$!
        server_started=true
    elif [ -f "index.js" ]; then
        node index.js &
        SERVER_PID=$!
        server_started=true
    elif [ -f "package.json" ]; then
        # Check for start script in package.json
        if npm run | grep -q "start"; then
            npm start &
            SERVER_PID=$!
            server_started=true
        else
            log "ERROR: No start script found in package.json"
            exit 1
        fi
    else
        log "ERROR: No recognizable server file found"
        exit 1
    fi
    
    if [ "$server_started" = true ] && [ -n "$SERVER_PID" ]; then
        log "Server started with PID: $SERVER_PID"
        
        # Wait for server to start
        sleep 8
        
        # Test if server is running
        if ps -p $SERVER_PID > /dev/null; then
            log "✓ Server process is running"
        else
            log "ERROR: Server process died"
            exit 1
        fi
        
        # Verify health endpoint
        log "Testing server health..."
        if curl -s -f http://localhost:3000/health >/dev/null 2>&1; then
            log "✓ Health check passed at http://localhost:3000/health"
        elif curl -s -f http://localhost:3000 >/dev/null 2>&1; then
            log "✓ Server responding at http://localhost:3000"
        else
            log "WARNING: Could not verify server endpoint"
            log "Server might be running on a different port - check your application"
        fi
    else
        log "ERROR: Failed to start server"
        exit 1
    fi
}

# Clean up installer scripts (keep the application)
cleanup() {
    log "Cleaning up installer scripts..."
    rm -f install_mongodb.sh setup_exploit_forge.sh install_nodejs.sh setup_auth.sh download_forgephish.sh start_forgephish.sh
    log "✓ Installer scripts cleaned up"
}

main() {
    log "=== Starting ForgePhish Server Setup ==="
    
    # Verify we're in the cloned repository
    if [ ! -f "package.json" ]; then
        log "ERROR: package.json not found - repository might not have cloned properly"
        exit 1
    fi
    
    install_deps
    start_server
    cleanup
    
    log "🎉 === FORGEPHISH INSTALLATION COMPLETE ==="
    log "📍 Access your application: http://localhost:3000"
    log "🔐 Use the admin credentials you created earlier"
    log "📁 Application location: $INSTALL_DIR"
    log "💡 Check logs in: $INSTALL_DIR/*.log files"
    log "🛑 To stop server: pkill -f 'node.*server' or restart your terminal"
}

# Only run main if not sourced
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi