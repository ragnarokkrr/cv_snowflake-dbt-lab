#!/usr/bin/env bash
# Prove that loading in two batches gives the same lots as one full load.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
dbt=.venv/bin/dbt
batches() {
  export LAB_DB="$tmp/batches.duckdb"
  $dbt build -q --target-path "$tmp/t1" --exclude "test_type:data" --vars '{load_through: "2026-03-15"}'
  $dbt run -q --target-path "$tmp/t1"
}
full() { export LAB_DB="$tmp/single.duckdb"; $dbt build -q --target-path "$tmp/t2"; }
batches & a=$!
full & b=$!
wait $a; wait $b
.venv/bin/python - "$tmp" <<'PY'
import sys, duckdb
c = duckdb.connect()
for n in ("batches", "single"):
    c.execute(f"attach '{sys.argv[1]}/{n}.duckdb' as {n} (read_only)")
diff = c.execute("""select count(*) from (
  (from batches.main_clean.clean_lots except from single.main_clean.clean_lots) union all
  (from single.main_clean.clean_lots except from batches.main_clean.clean_lots))""").fetchone()[0]
rows = c.execute('select count(*) from single.main_clean.clean_lots').fetchone()[0]
print(f"{rows} lots, {diff} differences")
sys.exit(bool(diff) or rows == 0)
PY
