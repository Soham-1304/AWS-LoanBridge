#!/bin/bash
set -e
set -o pipefail

LOG_FILE="/var/www/loanbridge/logs/redeploy.log"
mkdir -p "$(dirname "$LOG_FILE")"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

trap 'log "FAILURE: Script encountered an error and stopped prematurely." ; exit 1' ERR

log "Starting Docker Redeployment..."

cd /var/www/loanbridge/.loanbridge-repo

log "Pulling latest code from origin main..."
git pull origin main 2>&1 | while IFS= read -r line; do log "  $line"; done

TIMESTAMP=$(date '+%Y%m%d%H%M%S')
IMAGE_NAME="loanbridge-app:$TIMESTAMP"
CONTAINER_NAME="loanbridge-container"

log "Building new Docker image: $IMAGE_NAME from app/ directory..."
cd app
docker build -t "$IMAGE_NAME" . 2>&1 | while IFS= read -r line; do log "  $line"; done

log "Extracting environment variables from existing container..."
if docker inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    DB_HOST=$(docker inspect --format='{{range .Config.Env}}{{println .}}{{end}}' "$CONTAINER_NAME" | grep '^DB_HOST=' | cut -d= -f2- || true)
    DB_USER=$(docker inspect --format='{{range .Config.Env}}{{println .}}{{end}}' "$CONTAINER_NAME" | grep '^DB_USER=' | cut -d= -f2- || true)
    DB_PASS=$(docker inspect --format='{{range .Config.Env}}{{println .}}{{end}}' "$CONTAINER_NAME" | grep '^DB_PASS=' | cut -d= -f2- || true)
    SECRET_KEY=$(docker inspect --format='{{range .Config.Env}}{{println .}}{{end}}' "$CONTAINER_NAME" | grep '^SECRET_KEY=' | cut -d= -f2- || true)
fi

# Fallback to prompt if missing (e.g. if container didn't exist or vars were not set)
if [ -z "$DB_HOST" ]; then read -p "Enter DB_HOST: " DB_HOST; fi
if [ -z "$DB_USER" ]; then read -p "Enter DB_USER: " DB_USER; fi
if [ -z "$DB_PASS" ]; then read -p "Enter DB_PASS: " DB_PASS; fi
if [ -z "$SECRET_KEY" ]; then read -p "Enter SECRET_KEY: " SECRET_KEY; fi

log "Stopping and removing existing container..."
if docker ps -a --format '{{.Names}}' | grep -Eq "^${CONTAINER_NAME}\$"; then
    docker stop "$CONTAINER_NAME" 2>&1 | while IFS= read -r line; do log "  $line"; done
    docker rm "$CONTAINER_NAME" 2>&1 | while IFS= read -r line; do log "  $line"; done
else
    log "Container $CONTAINER_NAME does not exist. Skipping stop/rm."
fi

log "Running new container..."
docker run -d \
    --name "$CONTAINER_NAME" \
    -p 5001:5000 \
    -e DB_HOST="$DB_HOST" \
    -e DB_USER="$DB_USER" \
    -e DB_PASS="$DB_PASS" \
    -e SECRET_KEY="$SECRET_KEY" \
    "$IMAGE_NAME" 2>&1 | while IFS= read -r line; do log "  $line"; done

log "Waiting a few seconds for the new container to start..."
sleep 5

log "Running health check on port 5001..."
HEALTH_OUT=$(curl -s http://localhost:5001/health || echo "CURL_FAILED")
log "Health output: $HEALTH_OUT"

if echo "$HEALTH_OUT" | grep -qE '"status":\s*"healthy"'; then
    log "SUCCESS: Docker redeployment completed successfully."
else
    log "FAILURE: Health check failed to return healthy status."
    exit 1
fi
