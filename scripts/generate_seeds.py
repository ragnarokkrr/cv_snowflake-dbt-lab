"""Generate the synthetic seed files. Same seed, same data. Nothing here is real."""
import csv
import random
from datetime import datetime, timedelta
from pathlib import Path

rng = random.Random(42)
OUT = Path(__file__).resolve().parent.parent / "seeds"
START = datetime(2026, 1, 1)


def write(name, header, rows):
    with open(OUT / f"{name}.csv", "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)


suppliers = [(f"S{i:02}", f"Supplier {i:02}", rng.choice(["IE", "US", "DE", "CR"]),
              rng.choice(["approved", "conditional"]), START) for i in range(1, 9)]
materials = [(f"M{i:02}", f"Component {i:02}", rng.choice(["polymer", "metal", "electronic"]))
             for i in range(1, 13)]

changes, inspections = [], []
seq = 0
for n in range(1, 401):
    lot = f"L{n:04}"
    supplier, material = rng.choice(suppliers)[0], rng.choice(materials)[0]
    qty = rng.randrange(100, 1000, 50)
    at = START + timedelta(hours=rng.randrange(0, 24 * 170))
    failed = rng.random() < (0.16 if supplier in ("S03", "S07") else 0.05)
    steps = [("I", "received"), ("U", "in_inspection"), ("U", "rejected" if failed else "released")]
    if rng.random() < 0.02:
        steps.append(("D", "cancelled"))
    for op, status in steps:
        seq += 1
        # Some changes arrive days after they happened, behind newer ones.
        delay = timedelta(days=rng.randrange(2, 6)) if rng.random() < 0.05 else timedelta(minutes=5)
        row = (seq, op, lot, supplier, material, qty, status, at, at + delay)
        changes.append(row)
        if rng.random() < 0.03:  # at-least-once delivery
            changes.append((*row[:-1], at + delay + timedelta(minutes=1)))
        if status == "in_inspection":
            defects = rng.randrange(5, 30) if failed else rng.randrange(0, 4)
            inspections.append((f"I{n:04}", lot, at + timedelta(hours=2), 50, defects))
        at += timedelta(hours=rng.randrange(6, 60))

changes.sort(key=lambda r: (r[-1], r[0]))
write("raw_suppliers", ["supplier_id", "supplier_name", "country", "approval_status", "updated_at"], suppliers)
write("raw_materials", ["material_id", "material_name", "material_group"], materials)
write("raw_lot_changes", ["source_seq", "op", "lot_id", "supplier_id", "material_id", "quantity",
                          "status", "changed_at", "ingested_at"], changes)
write("raw_inspections", ["inspection_id", "lot_id", "inspected_at", "sample_size", "defects_found"], inspections)
