#!/usr/bin/env bash
# Auto-heal: run the health check; if it fails, restart only the part that
# failed (API or Nginx proxy), re-check and log the outcome.
# Runs every 5 minutes from cron (see schedule.sh). Log: /var/log/dee-health.log
# Exit codes: 0 = healthy or recovered, 1 = recovery failed (needs a person).

set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
LOG="${LOG:-/var/log/dee-health.log}"
LOCK="${LOCK:-/var/lock/dee-auto-heal.lock}"
PROXY="dee-cycles-proxy"
WAIT_SECS="${WAIT_SECS:-60}"   # how long to wait for recovery after a restart

log() { echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*" >> "$LOG"; }

# One run at a time: if the previous run is still recovering, skip this one.
if command -v flock >/dev/null 2>&1; then
    exec 9>"$LOCK"
    flock -n 9 || { log "SKIPPED: previous auto-heal run still in progress"; exit 0; }
fi

# Each run uses its own temporary file for the check result.
result=$(mktemp)
trap 'rm -f "$result"' EXIT
run_check() { "$HERE/health-check.sh" > "$result" 2>&1; }

if run_check; then
    log "OK"
    exit 0
fi
log "FAILED: $(grep FAIL "$result" | tr '\n' ' ')"

if ! timeout 15 docker info >/dev/null 2>&1; then
    log "ERROR: Docker is not responding - cannot restart containers; needs a person to look at it"
    exit 1
fi

restart_api() {
    local api
    api=$(docker ps -aq --filter "label=com.docker.compose.project=backend" \
                        --filter "label=com.docker.compose.service=api" | head -1)
    if [ -z "$api" ]; then
        log "ERROR: API container not found - it cannot be restarted and must be redeployed"
        return 1
    fi
    log "Restarting API container ($api)"
    docker restart "$api" >/dev/null 2>>"$LOG" || { log "ERROR: API container restart failed"; return 1; }
}

restart_proxy() {
    if ! docker inspect "$PROXY" >/dev/null 2>&1; then
        log "ERROR: proxy container $PROXY not found - it cannot be restarted and must be redeployed"
        return 1
    fi
    log "Restarting proxy container ($PROXY)"
    docker restart "$PROXY" >/dev/null 2>>"$LOG" || { log "ERROR: proxy container restart failed"; return 1; }
}

# Re-check every 5 seconds until healthy or WAIT_SECS have passed.
wait_healthy() {
    local waited=0
    while [ "$waited" -lt "$WAIT_SECS" ]; do
        sleep 5
        waited=$((waited + 5))
        run_check && return 0
    done
    return 1
}

if grep -q "FAIL  API direct" "$result"; then
    # The API itself is down; Nginx cannot work without it, so fix the API first.
    if restart_api; then
        if wait_healthy; then
            log "RECOVERED after restarting the API"
            exit 0
        fi
        # API answers again but Nginx still fails (it may hold the API's old address).
        if ! grep -q "FAIL  API direct" "$result" && restart_proxy && wait_healthy; then
            log "RECOVERED after restarting the API and the proxy"
            exit 0
        fi
    fi
else
    # The API answers directly, so only the Nginx proxy is broken.
    if restart_proxy && wait_healthy; then
        log "RECOVERED after restarting the proxy"
        exit 0
    fi
fi

log "STILL FAILING after recovery attempt - needs a person to look at it"
cat "$result" >> "$LOG"
exit 1
