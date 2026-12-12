#!/usr/bin/env bash
# Is the Dee Cycles app answering? Prints HEALTHY or NOT HEALTHY with the time.
# Exit codes: 0 = healthy, 1 = not healthy (for monitoring and automation tools).
if curl -fs --max-time 5 http://127.0.0.1:8080/api/health | grep -q healthy; then
    echo "$(date -u '+%Y-%m-%d %H:%M:%S') HEALTHY"
    exit 0
else
    echo "$(date -u '+%Y-%m-%d %H:%M:%S') NOT HEALTHY"
    exit 1
fi
