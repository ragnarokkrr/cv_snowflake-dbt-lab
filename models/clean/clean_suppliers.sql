select supplier_id, supplier_name, country, approval_status, updated_at
from {{ ref('raw_suppliers') }}
