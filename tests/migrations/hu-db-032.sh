#!/usr/bin/env bash
set -euo pipefail

# Preserve the Linux container paths when running from Git Bash on Windows.
export MSYS2_ARG_CONV_EXCL='--search-path=;--classpath='

db() {
  docker compose exec -T postgres psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -v ON_ERROR_STOP=1 "$@"
}

migrate() {
  docker compose --profile tooling run --rm --entrypoint liquibase liquibase \
    --search-path=/workspace --classpath=/liquibase/liquibase_libs/postgresql-42.7.8.jar \
    --changelog-file="tests/migrations/$1" "${@:2}"
}

db -c "CREATE SCHEMA hu032_migration; CREATE TABLE hu032_migration.fixture (value text); INSERT INTO hu032_migration.fixture VALUES ('preserved');"

if ! output="$(migrate hu-db-032-invalid.yaml update 2>&1)"; then
  printf '%s\n' "$output"
  [[ "$output" == *"division by zero"* ]]
else
  printf '%s\n' 'Expected the fixture migration to fail.' >&2
  exit 1
fi
test "$(db -Atc "SELECT to_regclass('hu032_migration.failed_probe') IS NULL")" = t
test "$(db -Atc "SELECT count(*) FROM public.databasechangelog WHERE id = 'hu-db-032-fixture-failure'")" = 0
test "$(db -Atc 'SELECT value FROM hu032_migration.fixture')" = preserved

migrate hu-db-032-valid.yaml update
test "$(db -Atc "SELECT to_regclass('hu032_migration.probe') IS NOT NULL")" = t
test "$(db -Atc 'SELECT value FROM hu032_migration.fixture')" = preserved
migrate hu-db-032-valid.yaml rollback-count --count=1
test "$(db -Atc "SELECT to_regclass('hu032_migration.probe') IS NULL")" = t
db -c 'DROP TABLE hu032_migration.fixture; DROP SCHEMA hu032_migration;'
