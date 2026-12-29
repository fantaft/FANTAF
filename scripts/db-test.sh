#!/usr/bin/env bash
# Runs the database tests on a LOCAL Postgres only: creates a fresh test database, applies the local Supabase
# stub, applies every migration twice (to prove they re-run), then runs supabase/db-tests/*.test.sql.
set -euo pipefail

BASE_URL="${DB_TEST_BASE_URL:-postgresql://postgres@127.0.0.1:55432}"
case "$BASE_URL" in
  postgresql://*@127.0.0.1:*|postgresql://*@localhost:*|postgresql://127.0.0.1:*|postgresql://localhost:*) ;;
  *) echo "Refusing to run: DB_TEST_BASE_URL must point at a local database." >&2; exit 1 ;;
esac

DB_NAME="fantaf_db_test"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

psql "$BASE_URL/postgres" -v ON_ERROR_STOP=1 -q -c "drop database if exists $DB_NAME" -c "create database $DB_NAME"
TEST_URL="$BASE_URL/$DB_NAME"

psql "$TEST_URL" -v ON_ERROR_STOP=1 -q -f "$ROOT/supabase/db-tests/00_local_supabase_stub.sql"
for pass in first second; do
  echo "Applying migrations ($pass pass)..."
  for file in "$ROOT"/supabase/migrations/*.sql; do
    psql "$TEST_URL" -v ON_ERROR_STOP=1 -q -f "$file"
  done
done

for file in "$ROOT"/supabase/db-tests/*.test.sql; do
  echo "Running $(basename "$file")..."
  psql "$TEST_URL" -v ON_ERROR_STOP=1 -q -f "$file"
done
echo "DB tests passed."
