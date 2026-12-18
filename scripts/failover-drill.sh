#!/usr/bin/env bash
# Failover drill: delete the current primary, then watch writes until they recover.
set -uo pipefail

NS=redis

primary() {
  local addr
  addr=$(kubectl -n "$NS" exec redis-sentinel-0 -- redis-cli -p 26379 \
    SENTINEL get-master-addr-by-name mymaster 2>/dev/null | head -1)
  if [[ "$addr" == redis-* ]]; then
    echo "${addr%%.*}"
  else
    kubectl -n "$NS" get pods -o jsonpath="{.items[?(@.status.podIP==\"$addr\")].metadata.name}"
  fi
}

TARGET=$(primary)
if [ -z "$TARGET" ]; then
  echo "Could not find the primary. Stopping."
  exit 1
fi
LAST="$TARGET"

echo "Primary before the drill: $TARGET"
echo "Deleting $TARGET at $(date +%T)"
kubectl -n "$NS" delete pod "$TARGET" --wait=false

for i in $(seq 1 60); do
  p=$(primary)
  if [ -n "$p" ]; then
    LAST="$p"
  fi
  result=$(kubectl -n "$NS" exec "$LAST" -- redis-cli SET drill "$i" 2>&1 || true)
  echo "$(date +%T)  primary=$LAST  write=$i  result=$result"
  sleep 1
done