# Quality data lab

A personal learning project: a small dbt project that turns a change feed and ERP-style exports into governed quality data. All data is synthetic and describes no real company.

It runs locally on DuckDB. Running the same models on Snowflake is the next step.

## Data flow

    raw (seeds)            clean                    business
    raw_lot_changes   ->   clean_lots         ->    lot_quality  ->  supplier_quality_monthly
    raw_suppliers     ->   clean_suppliers    ->
    raw_materials     ->   clean_materials    ->
    raw_inspections   ->   clean_inspections  ->

`supplier_history` is a snapshot that keeps every version of a supplier.

## The interesting part

`raw_lot_changes` behaves like a real change feed: some changes arrive twice and some arrive days late, after newer ones. A simple incremental model that takes only new rows would let a late change overwrite the current state.

`clean_lots` finds the lots touched by new rows, then re-reads the full history of only those lots. The cost is reading more of the feed on each run. In return, an incremental load ends in the same state as a full one, which `scripts/check_incremental.sh` verifies.

Known limit: a change ingested with a timestamp at or before the highest one already loaded is missed until the next change to that lot, or a `--full-refresh`.

## Run it

    python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
    .venv/bin/dbt build                 # load, build and test
    scripts/check_incremental.sh        # two batches against one full load
    .venv/bin/dbt docs generate && .venv/bin/dbt docs serve

`analyses/sql_practice.sql` holds SQL exercises. `scripts/generate_seeds.py` recreates the data.

## Next

1. Run on a Snowflake trial: roles, masking, warehouse sizing, query profile, sharing. `date_diff` in the practice queries is DuckDB syntax and will need changing.
2. Stream the change feed in from Kafka instead of loading it from a file.
