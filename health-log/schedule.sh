#!/usr/bin/env bash
# One-time setup of the cron schedule (run with sudo):
#   auto-heal.sh every 5 minutes, backup.sh daily at 02:00 in the VM's timezone.

set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
chmod +x "$HERE"/*.sh

# Prerequisites
for cmd in docker curl gcloud flock; do
    command -v "$cmd" >/dev/null 2>&1 || { echo "Missing prerequisite: $cmd - schedule not installed"; exit 1; }
done

# Cron runs with a very short PATH; gcloud on Google Cloud Ubuntu images lives in /snap/bin.
GCLOUD_DIR="$(dirname "$(command -v gcloud)")"

cat > /etc/cron.d/dee-cycles-basic <<EOF
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:$GCLOUD_DIR
*/5 * * * * root $HERE/auto-heal.sh >> /var/log/dee-health.log 2>&1
0 2 * * * root $HERE/backup.sh >> /var/log/dee-backup.log 2>&1
EOF
chmod 644 /etc/cron.d/dee-cycles-basic

tz=$(timedatectl show -p Timezone --value 2>/dev/null || date +%Z)
echo "Installed. Cron uses the VM's timezone: $tz (the daily backup runs at 02:00 $tz)."
echo "Running a first health check now:"
"$HERE/health-check.sh"
echo "Logs: /var/log/dee-health.log and /var/log/dee-backup.log"
