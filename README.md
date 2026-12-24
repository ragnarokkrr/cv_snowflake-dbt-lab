# Quality data lab

A personal learning project: a small dbt project that turns a change feed and ERP-style exports into governed quality data. All data is synthetic and describes no real company.

It answers one business question: **which suppliers deliver lots that fail inspection, and is it getting better or worse?**

It runs locally on DuckDB. Running the same models on Snowflake is the next step.

## Workflow

### The business process

A supplier delivers a lot of some material. The lot is received, inspected, and then released for use or rejected. A few lots are later cancelled, which arrives in the feed as a delete.

```mermaid
flowchart LR
    received --> in_inspection
    in_inspection --> released
    in_inspection --> rejected
    released -.-> cancelled
    rejected -.-> cancelled
```

Every step is one row in the change feed, `raw_lot_changes`. Suppliers, materials and inspection results come as separate exports.

### From source to answer

```mermaid
flowchart LR
    subgraph raw["raw: as received"]
        raw_lot_changes
        raw_suppliers
        raw_materials
        raw_inspections
    end
    subgraph clean["clean: one row per thing, current state"]
        clean_lots
        clean_suppliers
        clean_materials
        clean_inspections
        supplier_history
    end
    subgraph business["business: ready to use"]
        lot_quality
        supplier_quality_monthly
    end
    raw_lot_changes --> clean_lots
    raw_suppliers --> clean_suppliers
    raw_materials --> clean_materials
    raw_inspections --> clean_inspections
    clean_suppliers --> supplier_history
    clean_lots --> lot_quality
    clean_suppliers --> lot_quality
    clean_materials --> lot_quality
    clean_inspections --> lot_quality
    lot_quality --> supplier_quality_monthly
```

| Stage | What happens | Stored as |
|---|---|---|
| **raw** | The CSV files in `seeds/` are loaded unchanged, including duplicates and late changes | Tables, reloaded on each build |
| **clean** | The feed is reduced to the current state of each lot. Deleted lots stay, flagged `is_deleted` | `clean_lots` is incremental; the others are views |
| **business** | `lot_quality` drops deleted lots and joins everything into one row per lot. `supplier_quality_monthly` turns that into rejection rates | Tables |

`supplier_history` is a snapshot. It adds a new version whenever a supplier's approval status or country changes between builds, so a lot can be judged by the status at the time. The sample suppliers never change, so each has one version for now.

dbt prefixes the schema names, so the tables are in `main_raw`, `main_clean` and `main_business`.

### What one build does

`dbt build` works through the diagram from left to right and tests each step before moving on. If a test fails, everything that depends on that step is skipped, so a problem found in the clean layer does not reach the business tables.

| Check | What it protects |
|---|---|
| Keys are unique and never empty | One row per lot, supplier, material and inspection |
| Every lot has a known supplier, and every inspection a known lot | Joins do not silently lose rows |
| Lot status is one of five known values | An unexpected status stops the build |
| Unit test on `clean_lots` | A late change does not overwrite a newer one |
| `no_lots_lost_or_added` | `lot_quality` holds exactly the lots that were not deleted |
| `supplier_month_is_unique` | One row per supplier and month |

### Making a change

1. Edit a model, or edit `scripts/generate_seeds.py` and run it to change the data.
2. Run `.venv/bin/dbt build`. After changing `clean_lots` or the data, add `--full-refresh`: a normal build only revisits lots with newly arrived changes, so the others would keep their old values.
3. After changing `clean_lots` or the data, also run `scripts/check_incremental.sh`. A build alone cannot show that incremental loading is correct.
4. Look at the result in a [notebook](#notebooks).

## The interesting part

`raw_lot_changes` behaves like a real change feed: some changes arrive twice and some arrive days late, after newer ones. A simple incremental model that takes only new rows would let a late change overwrite the current state.

`clean_lots` finds the lots touched by new rows, then re-reads the full history of only those lots. Two columns share the work: `ingested_at` decides which lots to look at again, and `source_seq` decides which change is newest.

The cost is reading more of the feed on each run. In return, an incremental load ends in the same state as a full one, which `scripts/check_incremental.sh` verifies.

Known limit: a change ingested with a timestamp at or before the highest one already loaded is missed until the next change to that lot, or a `--full-refresh`.

## Run it

    python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
    .venv/bin/dbt build                 # load, build and test
    scripts/check_incremental.sh        # two batches against one full load
    .venv/bin/dbt docs generate && .venv/bin/dbt docs serve

If `python3 -m venv` fails because `python3-venv` is missing, create the environment without pip and install from outside it:

    python3 -m venv --without-pip .venv
    pip --python .venv/bin/python install -r requirements.txt

The database is a single file, `lab.duckdb`. Set `LAB_DB` to use another one.

## Notebooks

The notebooks explain and explore the data. They only read `lab.duckdb`; every transformation stays in dbt.

- `01_late_changes.ipynb`: why a simple incremental load goes wrong, and how `clean_lots` avoids it
- `02_sql_practice.ipynb`: the SQL exercises, with empty cells to fill in
- `03_supplier_quality.ipynb`: charts of supplier rejection rates

Install the packages, build the data, then open a notebook in an editor that supports Jupyter and select the `.venv` kernel:

    .venv/bin/pip install -r requirements-notebooks.txt
    .venv/bin/dbt build

DuckDB does not let dbt write while another process has the file open. If dbt reports a lock, shut down the notebook kernels and try again. Clear the outputs before committing:

    .venv/bin/jupyter nbconvert --clear-output --inplace notebooks/*.ipynb

## Where things are

| Path | Contents |
|---|---|
| `seeds/` | Synthetic source data, written by `scripts/generate_seeds.py` |
| `models/clean/`, `models/business/` | The dbt models, with their tests in the `.yml` files |
| `snapshots/` | Supplier history |
| `tests/` | Tests that are written as SQL queries |
| `scripts/` | The data generator and the incremental check |
| `analyses/` | SQL exercises with answers |
| `notebooks/` | Walkthrough, practice and charts |

## Next

1. Run on a Snowflake trial: roles, masking, warehouse sizing, query profile, sharing. `date_diff` in the practice queries is DuckDB syntax and will need changing.
2. Stream the change feed in from Kafka instead of loading it from a file.
