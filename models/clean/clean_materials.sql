select material_id, material_name, material_group
from {{ ref('raw_materials') }}
