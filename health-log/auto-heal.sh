#!/usr/bin/env bash
# Run health check; if it fails, restart the containers and log it.

HERE="$(cd "$(dirname "$0")" && pwd)"
LOG="/var/log/dee-health.log"
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

if "$HERE/health-check.sh" > /tmp/dee-health-last.txt 2>&1; then
    echo "$(now) OK" >> "$LOG"
    exit 0
fi

echo "$(now) FAILED: $(grep FAIL /tmp/dee-health-last.txt | tr '\n' ' ')" >> "$LOG"

# Find Backend API container
api=$(docker ps -aq --filter "label=com.docker.compose.project=backend" \
                    --filter "label=com.docker.compose.service=api")

echo "$(now) Restarting API and Nginx containers" >> "$LOG"
docker restart $api dee-cycles-proxy >> "$LOG" 2>&1

sleep 30   # give the API time to start (its own health check allows 10s+)

if "$HERE/health-check.sh" > /tmp/dee-health-last.txt 2>&1; then
    echo "$(now) RECOVERED after restart" >> "$LOG"
else
    echo "$(now) STILL FAILING after restart - needs a person to look at it" >> "$LOG"
    cat /tmp/dee-health-last.txt >> "$LOG"
fi
