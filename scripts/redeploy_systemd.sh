#!/bin/bash
set -e
set -o pipefail

LOG_FILE="/var/www/loanbridge/logs/redeploy.log"

# Ensure the log directory exists
mkdir -p "$(dirname "$LOG_FILE")"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

trap 'log "FAILURE: Script encountered an error and stopped prematurely." ; exit 1' ERR

log "Starting Systemd Redeployment..."

# Navigate to the correct directory
cd /var/www/loanbridge/.loanbridge-repo

log "Pulling latest code from origin main..."
git pull origin main 2>&1 | while IFS= read -r line; do log "  $line"; done

log "Restarting loanbridge systemd service..."
sudo systemctl restart loanbridge 2>&1 | while IFS= read -r line; do log "  $line"; done

log "Waiting a few seconds for the service to initialize..."
sleep 3

log "Running health check..."
HEALTH_OUT=$(curl -s http://localhost/health || echo "CURL_FAILED")
log "Health output: $HEALTH_OUT"

# Check if response contains "status":"healthy" (with or without space)
if echo "$HEALTH_OUT" | grep -qE '"status":\s*"healthy"'; then
    log "SUCCESS: Systemd redeployment completed successfully."
else
    log "FAILURE: Health check failed to return healthy status."
    exit 1
fi
