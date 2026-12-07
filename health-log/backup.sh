#!/usr/bin/env bash
# Daily backup of the repair database.
#   1. Safe copy with SQLite's online backup API (consistent while the API is running)
#   2. Integrity check of the copy
#   3. Saved locally in /opt/dee-backups (newest 7 kept)
#   4. Uploaded to the group's private Cloud Storage bucket (off-site copy)
# Every run is logged with a timestamp (scheduled runs go to /var/log/dee-backup.log).
# Exit codes: 0 = local + off-site OK, 1 = local backup failed, 2 = local OK but off-site upload failed

set -e
BACKUP_DIR="${BACKUP_DIR:-/opt/dee-backups}"
KEEP=7
BACKUP_BUCKET="${BACKUP_BUCKET:-dbs-bike-school-project-backups}"   # agreed with Person 3

log() { echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*"; }

log "Backup started"
mkdir -p "$BACKUP_DIR"

api=$(docker ps -q --filter "label=com.docker.compose.project=backend" \
                   --filter "label=com.docker.compose.service=api")
[ -n "$api" ] || { log "ERROR: API container is not running - no backup taken"; exit 1; }

docker exec "$api" python -c "
import sqlite3, sys
src = sqlite3.connect('/app/data/repairs.db')
dst = sqlite3.connect('/app/data/backup-copy.db')
src.backup(dst)
check = dst.execute('PRAGMA integrity_check').fetchone()[0]
if check != 'ok':
    sys.exit('backup failed integrity check: ' + check)
print('rows backed up:', dst.execute('SELECT COUNT(*) FROM repair_requests').fetchone()[0])
" || { log "ERROR: database copy failed - no backup taken"; exit 1; }

file="$BACKUP_DIR/repairs-$(date -u +%Y%m%d-%H%M%S).db"
docker cp "$api:/app/data/backup-copy.db" "$file"
docker exec "$api" rm -f /app/data/backup-copy.db
log "Backup saved locally: $file"

ls -1t "$BACKUP_DIR"/repairs-*.db | tail -n +$((KEEP + 1)) | xargs -r rm -f

# Off-site copy, so the backup survives the loss of this VM's disk.
if gcloud storage cp "$file" "gs://$BACKUP_BUCKET/$(hostname)/"; then
    log "Off-site upload OK: gs://$BACKUP_BUCKET/$(hostname)/$(basename "$file")"
else
log "ERROR: off-site upload to gs://$BACKUP_BUCKET failed - local backup kept at $file"
    exit 2
fi
log "Backup finished"
