#!/usr/bin/env bash
# Health check for the Dee Cycles VM. Prints PASS or FAIL

API_URL="http://127.0.0.1:5000/api/health" 
PROXY_URL="http://127.0.0.1:8080/api/health"

failed=0

check() {
    local name=$1 url=$2
    # -f: treat HTTP errors as failure, --max-time: give up after 5 seconds
    if curl -fsS --max-time 5 "$url" | grep -q '"healthy"'; then
        echo "PASS  $name"
    else
        echo "FAIL  $name ($url)"
        failed=1
    fi
}

echo "Health check at $(date -u +%Y-%m-%dT%H:%M:%SZ)"
check "API direct" "$API_URL"
check "API through Nginx" "$PROXY_URL"
exit $failed
