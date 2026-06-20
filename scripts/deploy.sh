#!/bin/bash
# LoanBridge — Deployment Script

APP_DIR="/var/www/loanbridge/app"
LOG="/var/www/loanbridge/logs/deploy.log"
DATE=$(date '+%F %T')

log() { echo "[$DATE] $1" | tee -a "$LOG"; }

log "=== Starting deployment ==="
cd "$APP_DIR"

log "Updating code..."
git pull origin main 2>&1 | tee -a "$LOG" || log "WARN: git pull failed (no repo?)"

log "Installing dependencies..."
pip3 install -q -r requirements.txt

log "Restarting services..."
sudo systemctl restart loanbridge
sleep 3

STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/health)
[ "$STATUS" = "200" ] && log "DEPLOY SUCCESS (HTTP $STATUS)" || log "DEPLOY WARN: HTTP $STATUS"
log "=== Deployment done ==="
