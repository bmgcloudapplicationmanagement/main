#!/usr/bin/env bash

set -e
BACKUP_DIR="/opt/dee-backups"
KEEP=7
mkdir -p "$BACKUP_DIR"

api=$(docker ps -q --filter "label=com.docker.compose.project=backend" \
                   --filter "label=com.docker.compose.service=api")
[ -n "$api" ] || { echo "API container is not running - no backup taken"; exit 1; }

docker exec "$api" python -c "
import sqlite3
src = sqlite3.connect('/app/data/repairs.db')
dst = sqlite3.connect('/app/data/backup-copy.db')
src.backup(dst)
assert dst.execute('PRAGMA integrity_check').fetchone()[0] == 'ok', 'backup is damaged'
print('rows backed up:', dst.execute('SELECT COUNT(*) FROM repair_requests').fetchone()[0])
"

file="$BACKUP_DIR/repairs-$(date -u +%Y%m%d-%H%M%S).db"
docker cp "$api:/app/data/backup-copy.db" "$file"
docker exec "$api" rm -f /app/data/backup-copy.db
echo "Backup saved: $file"

ls -1t "$BACKUP_DIR"/repairs-*.db | tail -n +$((KEEP + 1)) | xargs -r rm -f
