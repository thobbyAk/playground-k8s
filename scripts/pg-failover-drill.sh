#!/usr/bin/env bash
# Postgres failover drill: delete the primary while inserting one row per second,
# then report which inserts were acknowledged.
set -uo pipefail

NS=postgres
START=$(date +%s)   

PRIMARY=$(kubectl -n "$NS" get cluster pg -o jsonpath='{.status.currentPrimary}')
echo "Primary before the drill: $PRIMARY"
echo "Deleting $PRIMARY at $(date +%T)"
kubectl -n "$NS" delete pod "$PRIMARY" --wait=false

OK_COUNT=0
LAST_OK=""
for i in $(seq 1 60); do
  id=$((START + i))
  result=$(kubectl -n "$NS" exec pg-client -- psql -h pg-rw -U app -d crm -tA \
    -c "INSERT INTO drill VALUES ($id);" 2>&1 || true)
  if echo "$result" | grep -q "INSERT 0 1"; then
    status=OK
    OK_COUNT=$((OK_COUNT + 1))
    LAST_OK=$id
  else
    status=FAILED
  fi
  now=$(kubectl -n "$NS" get cluster pg -o jsonpath='{.status.currentPrimary}')
  echo "$(date +%T)  primary=$now  id=$id  $status  $(echo "$result" | head -1)"
  sleep 1
done

echo "Acknowledged inserts: $OK_COUNT"
echo "Last acknowledged id: $LAST_OK"
echo "Run start id: $START"