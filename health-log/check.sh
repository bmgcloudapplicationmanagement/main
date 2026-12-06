# check if DNS is answering or not
if curl -fs --max-time 5 http://127.0.0.1:8080/api/health | grep -q healthy; then
    echo "$(date -u '+%Y-%m-%d %H:%M:%S') HEALTHY"
else
    echo "$(date -u '+%Y-%m-%d %H:%M:%S') NOT HEALTHY"
fi
