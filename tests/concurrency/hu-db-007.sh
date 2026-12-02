#!/usr/bin/env bash
set -euo pipefail

# Run against a disposable database with HU-DB-007 applied.
psql_ci() {
  docker compose exec -T -e "PGAPPNAME=${TEST_SESSION:-hu007-check}" -e "TEST_DATABASE=${POSTGRES_DB:-}" postgres \
    sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "${TEST_DATABASE:-$POSTGRES_DB}" "$@"' sh "$@"
}

logs=$(mktemp -d)
first_pid=
cleanup() {
  if [[ -n $first_pid ]]; then wait "$first_pid" || true; fi
  rm -f -- "$logs/first" "$logs/second"
  rmdir -- "$logs"
}
trap cleanup EXIT

psql_ci <<'SQL'
INSERT INTO stores.stores (name) VALUES ('HU-007 Concurrent Store');
SQL

TEST_SESSION=hu007-first psql_ci >"$logs/first" 2>&1 <<'SQL' &
BEGIN;
INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id)
SELECT 'hu007-race-first', 'Test', 'First', 'hu007-first@example.test', 'fixture-only', store_id
FROM stores.stores WHERE name = 'HU-007 Concurrent Store';
INSERT INTO identity.user_roles (user_id, role_id)
SELECT u.user_id, r.role_id FROM identity.users AS u CROSS JOIN identity.roles AS r
WHERE u.document_number = 'hu007-race-first' AND r.name = 'manager';
SELECT pg_sleep(10);
COMMIT;
SQL
first_pid=$!

ready=0
for ((attempt=0; attempt<40; attempt++)); do
  if [[ $(psql_ci -Atc "SELECT count(*) FROM pg_stat_activity WHERE application_name = 'hu007-first' AND wait_event = 'PgSleep'") == 1 ]]; then
    ready=1
    break
  fi
  sleep 0.25
done
if [[ $ready != 1 ]]; then cat "$logs/first"; exit 1; fi

if TEST_SESSION=hu007-second psql_ci >"$logs/second" 2>&1 <<'SQL'
BEGIN;
SET LOCAL lock_timeout = '20s';
INSERT INTO identity.users (document_number, first_names, last_names, email, password_hash, store_id)
SELECT 'hu007-race-second', 'Test', 'Second', 'hu007-second@example.test', 'fixture-only', store_id
FROM stores.stores WHERE name = 'HU-007 Concurrent Store';
INSERT INTO identity.user_roles (user_id, role_id)
SELECT u.user_id, r.role_id FROM identity.users AS u CROSS JOIN identity.roles AS r
WHERE u.document_number = 'hu007-race-second' AND r.name = 'manager';
COMMIT;
SQL
then
  echo 'The competing registration unexpectedly committed.'
  exit 1
fi

wait "$first_pid"
first_pid=
grep -q 'users_one_active_manager_per_store' "$logs/second"
[[ $(psql_ci -Atc "SELECT count(*) FROM identity.users WHERE document_number IN ('hu007-race-first', 'hu007-race-second')") == 1 ]]
[[ $(psql_ci -Atc "SELECT count(*) FROM stores.stores_with_current_manager WHERE name = 'HU-007 Concurrent Store' AND manager_user_id IS NOT NULL") == 1 ]]
echo 'HU-007 concurrency: exactly one registration committed.'
