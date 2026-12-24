-- The business table holds exactly the lots that were not deleted.
select coalesce(c.lot_id, q.lot_id) as lot_id
from (select lot_id from {{ ref('clean_lots') }} where not is_deleted) as c
full outer join {{ ref('lot_quality') }} as q on c.lot_id = q.lot_id
where c.lot_id is null or q.lot_id is null
