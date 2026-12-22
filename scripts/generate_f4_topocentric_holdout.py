#!/usr/bin/env python3
"""Generate independent holdout cases for the isolated F4 candidate.

Cases were fixed after the model equations were chosen and are not used for
parameter fitting. This does not establish universal accuracy.
"""
from datetime import date
import hashlib
import json
from pathlib import Path
import tempfile

import generate_f3_holdout_reference as generator

ROOT = Path(__file__).resolve().parent.parent
CASES = [
    ("Medan", 3.595, 98.672, "Asia/Jakarta"),
    ("Semarang", -6.966, 110.416, "Asia/Jakarta"),
    ("Denpasar", -8.650, 115.216, "Asia/Makassar"),
    ("Merauke", -8.493, 140.401, "Asia/Jayapura"),
    ("Cape Town", -33.925, 18.424, "Africa/Johannesburg"),
    ("Tokyo", 35.676, 139.650, "Asia/Tokyo"),
]
DATES = [date(2024, 4, 15), date(2025, 10, 15), date(2028, 2, 29), date(2029, 7, 15)]


def main():
    generator.CASES = CASES
    generator.DATES = DATES
    with tempfile.TemporaryDirectory(prefix="f4-holdout-") as tmp:
        temp_root = Path(tmp)
        (temp_root / "test/data/reference/astronomy").mkdir(parents=True)
        generator.ROOT = temp_root
        generator.main()
        data = json.loads((temp_root / "test/data/reference/astronomy/f3-jpl-holdout.json").read_text(encoding="utf-8"))
    data["fixture_role"] = "F4 second holdout; cases frozen after selecting physical candidate; no fitted parameters"
    data["wrapper_generator_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    path = ROOT / "test/data/reference/astronomy/f4-topocentric-holdout.json"
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(data['records'])} second holdout cases to {path}")


if __name__ == "__main__":
    main()
