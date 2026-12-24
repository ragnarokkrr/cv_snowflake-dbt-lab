{{ config(materialized='incremental', unique_key='lot_id') }}

-- Current state of each lot, rebuilt from the change feed.
-- An incremental run finds the lots with newly ingested changes, then re-reads the
-- full history of only those lots. A late change therefore cannot overwrite a newer one.
with visible_changes as (
    select *
    from {{ ref('raw_lot_changes') }}
    where ingested_at <= cast('{{ var("load_through") }}' as timestamp)
),

affected_lots as (
    select distinct lot_id
    from visible_changes
    {% if is_incremental() %}
    where ingested_at > (
        select coalesce(max(last_ingested_at), cast('1900-01-01' as timestamp)) from {{ this }}
    )
    {% endif %}
)

select
    c.lot_id,
    c.supplier_id,
    c.material_id,
    c.quantity,
    c.status,
    c.op = 'D' as is_deleted,
    c.changed_at,
    c.source_seq,
    max(c.ingested_at) over (partition by c.lot_id) as last_ingested_at
from visible_changes as c
inner join affected_lots as a on c.lot_id = a.lot_id
qualify row_number() over (
    partition by c.lot_id
    order by c.source_seq desc, c.ingested_at desc
) = 1
