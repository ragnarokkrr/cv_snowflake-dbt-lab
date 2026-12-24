-- Rejection rate per supplier and month, with a three-month rolling rate.
-- The rolling rate divides summed counts; averaging monthly rates would weight small months too heavily.
with monthly as (
    select
        supplier_id,
        supplier_name,
        cast(date_trunc('month', inspected_at) as date) as inspection_month,
        count(*) as lots_decided,
        sum(case when status = 'rejected' then 1 else 0 end) as lots_rejected
    from {{ ref('lot_quality') }}
    where status in ('released', 'rejected')
      and inspected_at is not null
    group by 1, 2, 3
)

select
    *,
    lots_rejected * 1.0 / lots_decided as rejection_rate,
    sum(lots_rejected) over w * 1.0 / sum(lots_decided) over w as rejection_rate_3m
from monthly
window w as (
    partition by supplier_id
    order by inspection_month
    range between interval '2 months' preceding and current row
)
