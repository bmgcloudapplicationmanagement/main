#!/usr/bin/env bash
# Restore the repair database from a backup.
#   sudo ./restore.sh                                       -> list backups
#   sudo ./restore.sh /opt/dee-backups/repairs-X.db --test  -> ISOLATED test: restores into a
#                                                              separate throwaway copy; the live
#                                                              database is not touched
#   sudo ./restore.sh /opt/dee-backups/repairs-X.db --yes   -> LIVE restore
# WARNING: --yes replaces ALL current repair requests with the backup's contents.
# Run --test first; only do a live restore once the team has agreed and a safety copy exists.

set -e
HERE="$(cd "$(dirname "$0")" && pwd)"

if [ $# -eq 0 ]; then
    echo "Backups available (newest first):"; ls -1t /opt/dee-backups/repairs-*.db; exit 0
fi
file=$1
mode=${2:-}
[ -f "$file" ] || { echo "No such file: $file"; exit 1; }
case "$mode" in
    --test|--yes) ;;
    *) echo "Add --test for an isolated test restore, or --yes to replace the live data."; exit 1 ;;
esac

if [ "$mode" = "--test" ]; then
    # Isolated test: a throwaway container (same image as the API, no network) restores the
    # backup into a separate SQLite file and checks it. The live database is never opened.
    api=$(docker ps -aq --filter "label=com.docker.compose.project=backend" \
                        --filter "label=com.docker.compose.service=api" | head -1)
    [ -n "$api" ] || { echo "API container not found - cannot find the image to test with"; exit 1; }
    image=$(docker inspect --format '{{.Config.Image}}' "$api")
    work=$(mktemp -d)
    trap 'rm -rf "$work"' EXIT
    cp "$file" "$work/backup.db"

    echo "Isolated restore test of $file (live database not touched)"
    docker run --rm --network none -u 0 -v "$work":/restore-test "$image" python -c "
import sqlite3, sys
src = sqlite3.connect('/restore-test/backup.db')
check = src.execute('PRAGMA integrity_check').fetchone()[0]
if check != 'ok':
    sys.exit('backup failed integrity check: ' + check)
dst = sqlite3.connect('/restore-test/restored.db')
src.backup(dst)
check = dst.execute('PRAGMA integrity_check').fetchone()[0]
if check != 'ok':
    sys.exit('restored copy failed integrity check: ' + check)
rows = dst.execute('SELECT COUNT(*) FROM repair_requests').fetchone()[0]
print('integrity: ok')
print('rows restored into the test copy:', rows)
for r in dst.execute('SELECT id, status, created_at FROM repair_requests ORDER BY id DESC LIMIT 5'):
    print('  id', r[0], '|', r[1], '|', r[2])
" || { echo "TEST FAILED - this backup could not be restored"; exit 1; }
    echo "TEST PASSED - the backup restores correctly. The live database was not changed."
    exit 0
fi

# ---- Live restore (--yes) ----
api=$(docker ps -q --filter "label=com.docker.compose.project=backend" \
                   --filter "label=com.docker.compose.service=api")
[ -n "$api" ] || { echo "API container is not running"; exit 1; }

# Copy the chosen backup aside first: the safety backup below may delete
# the oldest file, which could be the one being restored.
incoming=$(mktemp)
cp "$file" "$incoming"
chmod 644 "$incoming"    # the container's non-root user must be able to read it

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
