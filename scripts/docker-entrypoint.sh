#!/bin/sh
# Apply database migrations (retrying while the database starts), then start the API.
set -e
cd /app/backend
if [ -n "${DATABASE_SCHEMA:-}" ]; then
  # Optional schema isolation (see DATABASE_SCHEMA in app/core/config.py).
  for i in $(seq 1 30); do
    if python - <<'PY'
import os, re, sys
import psycopg
schema = os.environ["DATABASE_SCHEMA"]
if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", schema):
    sys.exit("invalid DATABASE_SCHEMA")
url = re.sub(r"^postgres(ql)?(\+psycopg)?://", "postgresql://", os.environ["DATABASE_URL"])
with psycopg.connect(url, autocommit=True) as conn:
    conn.execute(f'create schema if not exists "{schema}"')
PY
    then break; fi
    [ "$i" = 30 ] && { echo "could not create schema ${DATABASE_SCHEMA}" >&2; exit 1; }
    sleep 2
  done
fi
for i in $(seq 1 30); do
  if alembic upgrade head; then break; fi
  [ "$i" = 30 ] && { echo "database not reachable after 30 attempts" >&2; exit 1; }
  echo "waiting for database ($i/30)..."; sleep 2
done
cd /app
exec "$@"
