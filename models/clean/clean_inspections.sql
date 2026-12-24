select inspection_id, lot_id, inspected_at, sample_size, defects_found
from {{ ref('raw_inspections') }}
