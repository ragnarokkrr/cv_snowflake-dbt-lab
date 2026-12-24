select supplier_id, inspection_month
from {{ ref('supplier_quality_monthly') }}
group by 1, 2
having count(*) > 1
