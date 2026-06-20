#!/bin/bash
# LoanBridge — Automated Database Backup Script

DB_HOST="${DB_HOST:-loanbridge-db-1.cf6iqwowg106.eu-north-1.rds.amazonaws.com}"
DB_USER="${DB_USER:-lbadmin}"
DB_PASS="${DB_PASS:-LoanBridge2026}"
DB_NAME="loanbridge"
BACKUP_DIR="/var/www/loanbridge/backups"
S3_BUCKET="s3://loanbridge-storage/backups"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_FILE="$BACKUP_DIR/backup_$DATE.sql.gz"
LOG="/var/www/loanbridge/logs/backup.log"

log() { echo "[$(date '+%F %T')] $1" | tee -a "$LOG"; }

log "=== Starting backup ==="
mkdir -p "$BACKUP_DIR"

log "Dumping database..."
mysqldump -h "$DB_HOST" -u "$DB_USER" -p"$DB_PASS" "$DB_NAME" | gzip > "$BACKUP_FILE"

if [ $? -eq 0 ]; then
    log "Dump OK: $BACKUP_FILE"
    aws s3 cp "$BACKUP_FILE" "$S3_BUCKET/"
    if [ $? -eq 0 ]; then
        log "Uploaded to S3"
        rm -f "$BACKUP_FILE"
    else
        log "ERROR: S3 upload failed"
    fi
else
    log "ERROR: mysqldump failed"
    exit 1
fi

log "=== Backup complete ==="
