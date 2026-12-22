#!/usr/bin/env python3
"""Refine independent extrema for the three previously found disagreements."""
from datetime import datetime, timedelta
import hashlib
import json
import os
from pathlib import Path

import skyfield
from skyfield.api import Loader, wgs84

CASES = {("2026-06-21", 65.73, "sunrise"), ("2026-06-21", 65.73, "sunset"), ("2026-12-21", -65.73, "sunset")}


def main():
    path = Path("test/data/reference/astronomy/f4-near-grazing-oracle.json")
    payload = path.read_bytes()
    fixture = json.loads(payload)
    cache = Path(os.environ["SKYFIELD_CACHE_DIR"])
    if hashlib.sha256((cache / "de421.bsp").read_bytes()).hexdigest() != fixture["ephemeris_sha256"] or skyfield.__version__ != fixture["skyfield_version"]:
        raise ValueError("Oracle environment does not match fixture")
    loader = Loader(str(cache))
    eph, ts = loader("de421.bsp"), loader.timescale()
    earth, sun = eph["earth"], eph["sun"]
    result = []
    for row in fixture["records"]:
        for event, value in row["events"].items():
            if (row["date"], row["latitude"], event) not in CASES:
                continue
            transit = datetime.fromisoformat(row["transit_utc"].replace("Z", "+00:00"))
            observer = earth + wgs84.latlon(row["latitude"], 0, elevation_m=0)
            def difference(instant):
                return observer.at(ts.from_datetime(instant)).observe(sun).apparent().altaz()[0].degrees + 50 / 60
            left, right = (transit - timedelta(hours=12), transit) if event == "sunrise" else (transit, transit + timedelta(hours=12))
            for _ in range(55):
                delta = (right - left) / 3
                a, b = left + delta, right - delta
                if difference(a) < difference(b):
                    right = b
                else:
                    left = a
            instant = left + (right - left) / 2
            root = datetime.fromisoformat(value["time_utc"].replace("Z", "+00:00"))
            result.append({"date": row["date"], "latitude": row["latitude"], "event": event, "minimum_utc": instant.isoformat(), "minimum_minus_target_degrees": difference(instant), "oracle_root_utc": root.isoformat(), "root_residual_arcseconds": difference(root) * 3600})
    if len(result) != 3:
        raise ValueError("Expected exactly three disagreement cases")
    out = {"fixture_sha256": hashlib.sha256(payload).hexdigest(), "method": "Skyfield topocentric altitude; ternary search of minimum on the owner half-day; fixed horizon -50/60 deg. Ternary search assumes local unimodality.", "cases": result}
    Path("doc/audit/f4-oracle-extrema.json").write_text(json.dumps(out, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(out, indent=2))


if __name__ == "__main__":
    main()
