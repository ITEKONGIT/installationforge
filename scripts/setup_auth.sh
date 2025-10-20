#!/bin/bash

# setup_auth.sh: Setup admin user with 2FA - Remote Chaining Version
# This script is downloaded and executed by install_nodejs.sh

set -e
SCRIPT_BASE_URL="https://installationforge.netlify.app"
LOG_FILE="setup_auth.log"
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

# Check prerequisites (your existing code)
check_dep() {
    command -v "$1" >/dev/null 2>&1 || { log "ERROR: $1 is required"; exit 1; }
}
check_dep mongo
check_dep node
check_dep npm

# Generate random secrets (your existing function - keep as is)
generate_secrets() {
    log "Generating session and encryption secrets..."
    SESSION_SECRET=$(openssl rand -hex 32)
    ENCRYPTION_KEY=$(openssl rand -hex 32)
    echo "SESSION_SECRET=$SESSION_SECRET" > .env
    echo "ENCRYPTION_KEY=$ENCRYPTION_KEY" >> .env
    echo "MONGODB_URI=mongodb://localhost:27017/exploit_forge" >> .env
    echo "DB_NAME=exploit_forge" >> .env
    echo "PORT=3000" >> .env
    echo "MONGO_POOL_SIZE=10" >> .env
}

# Setup admin user (your existing function - keep as is)
setup_user() {
    log "Setting up admin user..."
    read -p "Enter admin username: " USERNAME
    read -s -p "Enter admin password: " PASSWORD
    echo
    if [ -z "$USERNAME" ] || [ -z "$PASSWORD" ]; then
        log "ERROR: Username and password are required"
        exit 1
    fi

    # Install required npm packages if not present
    if ! npm list speakeasy bcrypt mongodb >/dev/null 2>&1; then
        log "Installing required npm packages..."
        npm install speakeasy bcrypt mongodb
    fi

    # Generate TOTP secret
    TOTP_SECRET=$(node -e "console.log(require('speakeasy').generateSecret({length: 20}).base32)")
    node <<EOF
const bcrypt = require('bcrypt');
const crypto = require('crypto');
const { MongoClient } = require('mongodb');

async function setup() {
    const client = new MongoClient('mongodb://localhost:27017');
    try {
        await client.connect();
        const db = client.db('exploit_forge');
        const existingUser = await db.collection('users').findOne({ username: '$USERNAME' });
        if (existingUser) {
            console.log('ERROR: Username already exists');
            process.exit(1);
        }
        const hashedPassword = await bcrypt.hash('$PASSWORD', 10);
        const keyBuffer = Buffer.from('$ENCRYPTION_KEY', 'hex');
        const iv = crypto.randomBytes(16);
        const cipher = crypto.createCipheriv('aes-256-gcm', keyBuffer, iv);
        let encrypted = cipher.update('$TOTP_SECRET', 'utf8', 'hex');
        encrypted += cipher.final('hex');
        const tag = cipher.getAuthTag();
        await db.collection('users').insertOne({
            username: '$USERNAME',
            password: hashedPassword,
            role: 'admin',
            teamId: null,
            twofa_enabled: true,
            otp_secret: { iv: iv.toString('hex'), content: encrypted, tag: tag.toString('hex') },
            createdAt: new Date()
        });
        console.log('Admin user created successfully');
        console.log('TOTP Secret (save this): $TOTP_SECRET');
    } catch (e) {
        console.error('ERROR: Failed to setup user:', e.message);
        process.exit(1);
    } finally {
        await client.close();
    }
}
setup();
EOF
    if [ $? -eq 0 ]; then
        log "Admin user setup complete. Save the TOTP secret displayed above."
    else
        log "ERROR: User setup failed"
        exit 1
    fi
}

main() {
    log "=== Starting Authentication Setup ==="
    
    # Check if MongoDB is running
    if ! mongo --port 27017 --eval 'db.runCommand({ ping: 1 })' >/dev/null 2>&1; then
        log "ERROR: MongoDB is not running. Please start MongoDB first."
        exit 1
    fi
    
    generate_secrets
    setup_user
    
    log "✓ Authentication setup completed successfully"
    
    # Chain to next script - this REPLACES the current process
    chain_to_script "download_forgephish.sh" "--debug=$DEBUG"
}

# Only run main if not sourced
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi