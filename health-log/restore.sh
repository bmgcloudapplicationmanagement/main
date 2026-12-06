#!/usr/bin/env bash
# BR-2: restore the repair database from a backup.
#   sudo ./restore.sh                                     -> list backups
#   sudo ./restore.sh /opt/dee-backups/repairs-X.db --yes -> restore this backup
# WARNING: replaces ALL current repair requests with the backup's contents.

set -e
HERE="$(cd "$(dirname "$0")" && pwd)"

if [ $# -eq 0 ]; then
    echo "Backups available (newest first):"; ls -1t /opt/dee-backups/repairs-*.db; exit 0
fi
file=$1
[ -f "$file" ] || { echo "No such file: $file"; exit 1; }
[ "$2" = "--yes" ] || { echo "Add --yes to confirm. This replaces the current data."; exit 1; }

api=$(docker ps -q --filter "label=com.docker.compose.project=backend" \
                   --filter "label=com.docker.compose.service=api")
[ -n "$api" ] || { echo "API container is not running"; exit 1; }

# Copy the chosen backup aside first: the safety backup below may delete
# the oldest file, which could be the one being restored.
incoming=$(mktemp)
cp "$file" "$incoming"
chmod 644 "$incoming"    

echo "1/3 Backing up the current data first (just in case)"
# backup.sh exit 2 = local safety copy saved but off-site upload failed: still safe to restore.
# Any other failure means there is no safety copy, so stop.
rc=0; "$HERE/backup.sh" || rc=$?
if [ "$rc" -eq 2 ]; then
    echo "Warning: off-site upload failed, but the local safety copy was saved. Continuing."
elif [ "$rc" -ne 0 ]; then
    echo "Safety backup failed - restore cancelled, nothing was changed."; exit 1
fi

echo "2/3 Restoring $file"
docker cp "$incoming" "$api:/app/data/restore-copy.db"
rm -f "$incoming"
docker exec "$api" python -c "
import sqlite3, sys
src = sqlite3.connect('/app/data/restore-copy.db')
check = src.execute('PRAGMA integrity_check').fetchone()[0]
if check != 'ok':
    sys.exit('backup failed integrity check: ' + check)
dst = sqlite3.connect('/app/data/repairs.db')
src.backup(dst)
print('rows restored:', dst.execute('SELECT COUNT(*) FROM repair_requests').fetchone()[0])
"
docker exec "$api" rm -f /app/data/restore-copy.db

echo "3/3 Checking the app is still healthy"
"$HERE/health-check.sh"
