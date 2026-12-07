#!/usr/bin/env bash
# Daily backup of the repair database.
#   1. Safe copy with SQLite's online backup API (consistent while the API is running)
#   2. Integrity check of the copy
#   3. Saved locally in /opt/dee-backups
#   4. Uploaded to the group's private Cloud Storage bucket (off-site copy)
#   5. Older local backups pruned (newest 7 kept) only after a successful upload
# Every run is logged with a timestamp (scheduled runs go to /var/log/dee-backup.log).
# Only one backup runs at a time.
# Exit codes: 0 = local + off-site OK, 1 = local backup failed, 2 = local OK but off-site upload failed.

set -u
BACKUP_DIR="${BACKUP_DIR:-/opt/dee-backups}"
KEEP=7
BACKUP_BUCKET="${BACKUP_BUCKET:-dbs-bike-school-project-backups}"   # agreed with Person 3
LOCK="${LOCK:-/var/lock/dee-backup.lock}"

log()  { echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*"; }
fail() { log "ERROR: $*"; exit 1; }

log "Backup started"

# One backup at a time.
if command -v flock >/dev/null 2>&1; then
    exec 9>"$LOCK"
    flock -n 9 || fail "another backup is already running - this one was not started"
fi

mkdir -p "$BACKUP_DIR" || fail "cannot create $BACKUP_DIR - no backup taken"

api=$(docker ps -q --filter "label=com.docker.compose.project=backend" \
                   --filter "label=com.docker.compose.service=api" | head -1)
[ -n "$api" ] || fail "API container is not running - no backup taken"

# Temporary copy inside the container, unique to this run, always removed at the end.
tmp_copy="/app/data/backup-copy-$$.db"
trap 'docker exec "$api" rm -f "$tmp_copy" >/dev/null 2>&1 || true' EXIT

docker exec "$api" python -c "
import sqlite3, sys
src = sqlite3.connect('/app/data/repairs.db')
dst = sqlite3.connect('$tmp_copy')
src.backup(dst)
check = dst.execute('PRAGMA integrity_check').fetchone()[0]
if check != 'ok':
    sys.exit('backup failed integrity check: ' + check)
print('rows backed up:', dst.execute('SELECT COUNT(*) FROM repair_requests').fetchone()[0])
" || fail "database copy failed - no backup taken"

file="$BACKUP_DIR/repairs-$(date -u +%Y%m%d-%H%M%S).db"
if ! docker cp "$api:$tmp_copy" "$file"; then
    rm -f "$file"
    fail "could not copy the backup out of the container - no backup taken"
fi
if [ ! -s "$file" ]; then
    rm -f "$file"
    fail "backup file is empty - no backup taken"
fi
log "Backup saved locally: $file"

# Off-site copy, so the backup survives the loss of this VM's disk.
if gcloud storage cp "$file" "gs://$BACKUP_BUCKET/$(hostname)/"; then
    log "Off-site upload OK: gs://$BACKUP_BUCKET/$(hostname)/$(basename "$file")"
else
    log "ERROR: off-site upload to gs://$BACKUP_BUCKET failed - local backup kept at $file; older local backups not pruned"
    exit 2
fi

# Prune only after a successful upload, so nothing is lost while off-site copies are failing.
ls -1t "$BACKUP_DIR"/repairs-*.db | tail -n +$((KEEP + 1)) | xargs -r rm -f
log "Backup finished"
