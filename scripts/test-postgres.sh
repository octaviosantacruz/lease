#!/usr/bin/env bash
# Creates a private disposable cluster; never uses the host's configured databases.
set -euo pipefail
cd "$(dirname "$0")/.."
pg_bin="${LEASE_PG_BIN:-/usr/lib/postgresql/18/bin}"
for tool in initdb pg_ctl psql; do
  if [[ ! -x "$pg_bin/$tool" ]]; then echo "Set LEASE_PG_BIN to a PostgreSQL 18+ bin directory" >&2; exit 1; fi
done
lab_dir="$(mktemp -d /tmp/lease-postgres.XXXXXX)"
mkdir -m 700 "$lab_dir/socket"
cleanup() {
  test_status=$?
  if [[ "$test_status" != 0 && -f "$lab_dir/server.log" ]]; then tail -n 30 "$lab_dir/server.log" >&2; fi
  "$pg_bin/pg_ctl" -D "$lab_dir/data" -m immediate -w stop > /dev/null 2>&1 || true
  rm -rf -- "$lab_dir"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
"$pg_bin/initdb" -D "$lab_dir/data" -U lease_lab_admin --auth=trust --no-locale > "$lab_dir/init.log"
if ! "$pg_bin/pg_ctl" -D "$lab_dir/data" -l "$lab_dir/server.log" -o "-k $lab_dir/socket -c listen_addresses=''" -w start > /dev/null; then
  cat "$lab_dir/server.log" >&2
  exit 1
fi
bash scripts/lib/mark-disposable.sh "$$" "$pg_bin/psql" -h "$lab_dir/socket" -U lease_lab_admin -d postgres
export LEASE_PG_BIN="$pg_bin"
export LEASE_PG_TEST_DIR="$lab_dir"
export LEASE_PG_TEST_DSN="host=$lab_dir/socket user=lease_lab_admin dbname=postgres sslmode=disable"
go run github.com/octaviosantacruz/productkit/cmd/testgate \
  -pkg ./internal/provider/postgres -race \
  -require TestDisposablePostgresContract,TestPreflightRejectsDangerousPathsWithoutBlockingCleanup,TestRestrictedOperatorBrokerLifecycle,TestCatalogPaths,TestPostgresURIStartupOptionEncoding
