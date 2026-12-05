#!/usr/bin/env bash
set -euo pipefail

source_db="hu034_source_$$"
restored_db="hu034_restored_$$"
rejected_db="hu034_rejected_$$"
archive="/tmp/hu034_$$.dump"
partial="/tmp/hu034_$$.partial"

pg() {
  docker compose exec -T postgres "$@"
}

query() {
  local database="$1"
  shift
  pg psql -X -U "$POSTGRES_USER" -d "$database" -v ON_ERROR_STOP=1 "$@"
}

cleanup() {
  for database in "$rejected_db" "$restored_db" "$source_db"; do
    pg dropdb -U "$POSTGRES_USER" --if-exists "$database" || true
  done
  pg rm -f "$archive" "$partial" || true
}
trap cleanup EXIT

pg createdb -U "$POSTGRES_USER" -T "$POSTGRES_DB" "$source_db"
query "$source_db" < tests/migrations/hu-db-034-fixture.sql

snapshot() {
  query "$1" -Atc "
    SELECT concat_ws('|', b.quantity_on_hand, r.receipt_total, s.sale_total, c.amount,
                     (SELECT count(*) FROM public.databasechangelog))
    FROM inventory.stock_balances b
    JOIN stores.stores l USING (store_id)
    JOIN inventory.stock_receipt_totals r USING (store_id)
    JOIN sales.sale_history s USING (store_id)
    JOIN sales.cash_movements c USING (sale_number)
    WHERE l.name = 'HU-034 Recovery Store';"
}
original="$(snapshot "$source_db")"
[[ "$original" =~ ^3\|150\.00\|100\.00\|100\.00\|[1-9][0-9]*$ ]]
pg pg_dump -U "$POSTGRES_USER" -d "$source_db" --format=custom --no-owner --no-acl -f "$archive"
pg pg_restore --list "$archive" >/dev/null

pg createdb -U "$POSTGRES_USER" "$restored_db"
pg pg_restore -U "$POSTGRES_USER" -d "$restored_db" --single-transaction --exit-on-error --no-owner --no-acl "$archive"
test "$(snapshot "$restored_db")" = "$original"
query "$restored_db" < tests/migrations/hu-db-034-verify.sql

# Compare changeset identities and checksums across the restore.
history_sql='SELECT id, author, filename, md5sum FROM public.databasechangelog ORDER BY orderexecuted'
history="$(query "$source_db" -Atc "$history_sql")"
test "$(query "$restored_db" -Atc "$history_sql")" = "$history"
for task in validate update; do
  docker compose --profile tooling run --rm \
    -e "LIQUIBASE_COMMAND_URL=jdbc:postgresql://postgres:5432/$restored_db" liquibase "$task"
done
test "$(query "$restored_db" -Atc "$history_sql")" = "$history"
test "$(snapshot "$restored_db")" = "$original"

# Leave a valid archive header while removing the end of the archive.
pg sh -ec 'size=$(wc -c < "$1"); head -c "$((size / 2))" "$1" > "$2"' sh "$archive" "$partial"
pg createdb -U "$POSTGRES_USER" "$rejected_db"
if output="$(pg pg_restore -U "$POSTGRES_USER" -d "$rejected_db" --single-transaction --exit-on-error "$partial" 2>&1)"; then
  printf '%s\n' 'Incomplete archive unexpectedly restored.' >&2
  exit 1
fi
printf '%s\n' "$output"
test "$(query "$rejected_db" -Atc "SELECT to_regclass('public.databasechangelog') IS NULL")" = t
test "$(snapshot "$source_db")" = "$original"
printf '%s\n' "HU-34 restore verified: $original" "Incomplete backup rejected; source preserved."
