# !/usr/bin/env bash
# Is the Dee Cycles app answering? Prints HEALTHY or NOT HEALTHY with the time.
if curl -fs --max-time 5 http://127.0.0.1:8080/api/health | grep -q healthy; then
    echo "$(date -u '+%Y-%m-%d %H:%M:%S') HEALTHY"
else
    echo "$(date -u '+%Y-%m-%d %H:%M:%S') NOT HEALTHY"
fi
