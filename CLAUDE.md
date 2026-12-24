# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A personal project for learning dbt and Snowflake. Assume the owner knows SQL, Kafka and integration well. `README.md` covers the data flow and next steps.

- **Teach, don't just deliver.** The goal is that the owner can explain every line. When asked for a new model, offer a hint or a review of their attempt first, unless they ask for the code. Explain why, and name the trade-off.
- **Don't answer the exercises** in `analyses/sql_practice.sql` unasked; let the owner try first.
- **Synthetic data only.** The repository is public: no company names, real identifiers or personal notes.
- Always describe it as a personal learning project.

## Commands

dbt lives in `.venv` and is not on the PATH. Run from the repository root, where `profiles.yml` is.

```bash
.venv/bin/dbt build                              # seeds, models, snapshot and tests
.venv/bin/dbt build --select clean_lots+         # one model and everything after it
.venv/bin/dbt test --select clean_lots           # tests for one model
.venv/bin/dbt test --select test_type:unit       # unit tests only
.venv/bin/dbt run --full-refresh --select clean_lots
.venv/bin/dbt show --inline "select * from {{ ref('lot_quality') }}" --limit 5
scripts/check_incremental.sh                     # two batches against one full load
.venv/bin/jupyter nbconvert --to notebook --execute --output-dir /tmp/nb notebooks/*.ipynb   # check that the notebooks run
.venv/bin/jupyter nbconvert --clear-output --inplace notebooks/*.ipynb                      # before committing
```

- `python3 -m venv` fails on the owner's machine because `python3-venv` is missing. To recreate the environment: `python3 -m venv --without-pip .venv && pip --python .venv/bin/python install -r requirements.txt`.
- DuckDB allows one writing process. If a build reports a lock, something else has `lab.duckdb` open. Set `LAB_DB` to use another file.
- Notebooks only read the database, through `query()` in `notebooks/lab.py`. Transformations belong in dbt. Their packages are in `requirements-notebooks.txt`. Each notebook lists the commands to run in a terminal; keep those lists in step with this file.
- `scripts/generate_seeds.py` rewrites `seeds/`. Its random seed is fixed, so change the script, not the CSV files.

## Design

Layers are `raw` (seeds), `clean` (one row per thing, current state) and `business` (ready to use). dbt prefixes the schema names, so tables are in `main_raw`, `main_clean` and `main_business`.

`clean_lots` is the point of the project. The change feed contains duplicates, deletes and changes that arrive after newer ones. These rules must keep holding:

- `source_seq` decides which change is newest. `ingested_at` only decides which lots to look at again.
- An incremental run re-reads the full history of each affected lot. Filtering straight to new rows looks simpler, but lets a late change overwrite a newer state.
- Deleted lots stay in `clean_lots`, flagged `is_deleted`, and are dropped in `lot_quality`.
- Any incremental load must end in the same state as a full one.

After changing `clean_lots` or the seeds, run both `dbt build` and `scripts/check_incremental.sh`. A plain build does not prove that incremental loading is correct. The `load_through` variable hides later changes, to simulate an earlier load.

In a unit test, give `input: this` as `format: sql`; dict rows need the table to exist already.

## Snowflake (not started)

- The owner creates the trial account, accepts its terms and enters credentials. Read them from environment variables, and never write them to a file in this repository.
- Add Snowflake as a second target and keep `local` as the default, so tests still run without an account.
- Check current dbt and Snowflake docs before writing configuration.
- The trial has limited credit: smallest warehouse, short auto-suspend.
- Expect to change: `date_diff` in the practice queries, and the subquery filter in `clean_lots`, which Snowflake can't use to skip partitions.
