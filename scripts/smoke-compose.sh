#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for port in 8080 8081; do
  for attempt in {1..45}; do
    if curl -fsS --max-time 3 "http://127.0.0.1:$port/" >/dev/null; then break; fi
    if [[ "$attempt" == 45 ]]; then echo "Port $port unavailable"; exit 1; fi
    sleep 2
  done
done
# Fresh client: require growth in the SQL vote count, not merely existing data.
baseline="$(docker compose exec -T db psql -U postgres -d postgres -tAc 'SELECT COUNT(*) FROM votes;' 2>/dev/null | tr -d '[:space:]' || true)"
[[ "$baseline" =~ ^[0-9]+$ ]] || baseline=0
curl -fsS --max-time 10 -X POST -d 'vote=a' http://127.0.0.1:8080/ >/dev/null
for attempt in {1..45}; do
  count="$(docker compose exec -T db psql -U postgres -d postgres -tAc 'SELECT COUNT(*) FROM votes;' 2>/dev/null | tr -d '[:space:]' || true)"
  if [[ "$count" =~ ^[0-9]+$ ]] && ((count > baseline)); then
    echo "PASS: both frontends responded and PostgreSQL contains $count vote(s)."
    exit 0
  fi
  sleep 2
done
echo "FAIL: worker did not persist vote. Inspect docker compose logs worker db."
exit 1
