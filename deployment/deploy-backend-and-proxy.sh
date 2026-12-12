#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BACKEND_DIR="$PROJECT_ROOT/backend"
NGINX_CONF="$SCRIPT_DIR/nginx/default.conf"

echo "Deploying Dee Cycles backend and Nginx proxy..."

# The backend is maintained in a separate Git branch.
if [ ! -f "$BACKEND_DIR/compose.yaml" ]; then
    echo "ERROR: Backend checkout not found at $BACKEND_DIR"
    exit 1
fi

if [ ! -f "$BACKEND_DIR/.env" ]; then
    echo "ERROR: Private backend .env file is missing"
    exit 1
fi

# Build and start the backend.
sudo docker compose \
    --project-name backend \
    --project-directory "$BACKEND_DIR" \
    --env-file "$BACKEND_DIR/.env" \
    -f "$BACKEND_DIR/compose.yaml" \
    up -d --build

# Confirm that the backend Docker network exists.
sudo docker network inspect backend_default >/dev/null

# Validate the Nginx configuration.
sudo docker run --rm \
    -v "$NGINX_CONF:/etc/nginx/conf.d/default.conf:ro" \
    nginx:alpine nginx -t

# Start Nginx or reload its configuration if it exists.
if sudo docker container inspect dee-cycles-proxy >/dev/null 2>&1; then
    sudo docker start dee-cycles-proxy >/dev/null
    sudo docker exec dee-cycles-proxy nginx -s reload
else
    sudo docker run -d \
        --name dee-cycles-proxy \
        --network backend_default \
        --restart unless-stopped \
        -p 127.0.0.1:8080:80 \
        -v "$NGINX_CONF:/etc/nginx/conf.d/default.conf:ro" \
        nginx:alpine
fi

# Check the API through the reverse proxy.
curl --fail --silent --show-error \
    --retry 5 \
    --retry-connrefused \
    --retry-delay 2 \
    http://127.0.0.1:8080/api/health

echo
echo "Backend and proxy deployment verified."
