#!/bin/bash
# LoanBridge — Health Check Script

LOG="/var/www/loanbridge/logs/health.log"
DATE=$(date '+%F %T')
ERRORS=0

log() { echo "[$DATE] $1" >> "$LOG"; }

# Check 1: Apache running?
if systemctl is-active --quiet httpd; then
    log "OK: Apache running"
else
    log "ERROR: Apache DOWN — restarting"
    sudo systemctl start httpd
    ERRORS=$((ERRORS+1))
fi

# Check 2: Flask app responding?
STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost/health)
if [ "$STATUS" = "200" ]; then
    log "OK: Flask app responding (HTTP $STATUS)"
else
    log "ERROR: Flask not responding (HTTP $STATUS) — restarting"
    sudo systemctl restart loanbridge
    ERRORS=$((ERRORS+1))
fi

# Check 3: Disk usage under 80%?
DISK=$(df / | awk 'NR==2{print $5}' | tr -d '%')
if [ "$DISK" -lt 80 ]; then
    log "OK: Disk usage $DISK%"
else
    log "WARNING: Disk usage $DISK% (>80%)"
    ERRORS=$((ERRORS+1))
fi

# Check 4: Memory
MEM=$(free | awk '/Mem:/{printf "%d", $4/$2*100}')
log "INFO: Free memory $MEM%"

[ "$ERRORS" -eq 0 ] && log "HEALTH: ALL CHECKS PASSED" || log "HEALTH: $ERRORS issues found"
