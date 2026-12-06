#!/usr/bin/env bash

set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
chmod +x "$HERE"/*.sh

cat > /etc/cron.d/dee-cycles-basic <<EOF
*/5 * * * * root $HERE/auto-heal.sh
0 2 * * * root $HERE/backup.sh >> /var/log/dee-backup.log 2>&1
EOF
chmod 644 /etc/cron.d/dee-cycles-basic

echo "Installed. Running a first health check now:"
"$HERE/health-check.sh"
echo "Logs: /var/log/dee-health.log and /var/log/dee-backup.log"
