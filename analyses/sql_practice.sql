-- Interview SQL practice. Try each question before reading the query.
-- Compile with `dbt compile`, then run from target/compiled.

-- 1. How long does each status last? (lead over the change feed, duplicates removed)
with changes as (
    select distinct source_seq, lot_id, status, changed_at
    from {{ ref('raw_lot_changes') }}
),
durations as (
    select status, changed_at,
           lead(changed_at) over (partition by lot_id order by source_seq) as next_change_at
    from changes
)
select status, avg(date_diff('hour', changed_at, next_change_at)) as avg_hours
from durations
where next_change_at is not null
group by status;

-- 2. The three lots with the highest defect rate per material group, ties included.
select material_group, lot_id, defect_rate
from {{ ref('lot_quality') }}
where defect_rate is not null
qualify dense_rank() over (partition by material_group order by defect_rate desc) <= 3
order by material_group, defect_rate desc;

-- 3. Suppliers whose rejection rate rose two months in a row.
with trend as (
    select supplier_id, inspection_month, rejection_rate,
           lag(rejection_rate, 1) over w as previous_rate,
           lag(rejection_rate, 2) over w as rate_before_that
    from {{ ref('supplier_quality_monthly') }}
    window w as (partition by supplier_id order by inspection_month)
)
select supplier_id, inspection_month
from trend
where rejection_rate > previous_rate and previous_rate > rate_before_that;
