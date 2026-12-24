-- One row per lot that still exists, with its inspection result.
select
    l.lot_id,
    l.supplier_id,
    s.supplier_name,
    l.material_id,
    m.material_group,
    l.quantity,
    l.status,
    i.inspected_at,
    i.sample_size,
    i.defects_found,
    i.defects_found * 1.0 / nullif(i.sample_size, 0) as defect_rate
from {{ ref('clean_lots') }} as l
inner join {{ ref('clean_suppliers') }} as s on l.supplier_id = s.supplier_id
inner join {{ ref('clean_materials') }} as m on l.material_id = m.material_id
left join {{ ref('clean_inspections') }} as i on l.lot_id = i.lot_id
where not l.is_deleted
