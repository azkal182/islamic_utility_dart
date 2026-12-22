#!/usr/bin/env python3
"""Evaluate engine event instants against independent Skyfield solar altitude.

Run after analyze_f3_holdout.dart. Requires the pinned Skyfield environment and
DE421 cache. Residual is diagnostic: no angular acceptance threshold is assumed.
"""
import argparse
from datetime import datetime
import hashlib
import json
import math
import os
from pathlib import Path

import skyfield
from skyfield.api import Loader, wgs84


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", default="build/reference/astronomy/f3-jpl-holdout-report.json")
    parser.add_argument("--output", default="build/reference/astronomy/f3-angular-residual.json")
    args = parser.parse_args()
    report_path = Path(args.report)
    report = json.loads(report_path.read_text(encoding="utf-8"))
    loader = Loader(os.environ["SKYFIELD_CACHE_DIR"])
    ephemeris_path = Path(os.environ["SKYFIELD_CACHE_DIR"]) / "de421.bsp"
    digest = hashlib.sha256(ephemeris_path.read_bytes()).hexdigest()
    if digest != report["ephemeris_sha256"] or skyfield.__version__ != report["skyfield_version"]:
        raise ValueError("Skyfield or ephemeris differs from the frozen holdout")
    eph, ts = loader("de421.bsp"), loader.timescale()
    earth, sun = eph["earth"], eph["sun"]
    targets = {"sunrise": -0.833, "sunset": -0.833, "fajr_18": -18.0, "isha_17": -17.0, "dhuha_4_5": 4.5}
    rows = []
    for sample in report["samples"]:
        event = sample["event"]
        if event == "transit":
            continue  # Transit is evaluated by time, not by an altitude root.
        topos = wgs84.latlon(sample["latitude"], sample["longitude"], elevation_m=0)
        instant = datetime.fromisoformat(sample["engine_utc"].replace("Z", "+00:00"))
        altitude = (earth + topos).at(ts.from_datetime(instant)).observe(sun).apparent().altaz()[0].degrees
        if event == "asr_shafii":
            transit = datetime.fromisoformat(sample["reference_transit_utc"].replace("Z", "+00:00"))
            declination = earth.at(ts.from_datetime(transit)).observe(sun).apparent().radec(epoch="date")[1].degrees
            target = math.degrees(math.atan(1 / (1 + math.tan(math.radians(abs(sample["latitude"] - declination))))))
        else:
            target = targets[event]
        rows.append({"location": sample["location"], "date": sample["date"], "event": event, "engine_utc": sample["engine_utc"], "oracle_altitude_degrees": float(altitude), "target_degrees": target, "residual_arcseconds": float((altitude - target) * 3600)})
    metrics = {}
    for event in sorted({row["event"] for row in rows}):
        values = [row for row in rows if row["event"] == event]
        absolute = sorted(abs(row["residual_arcseconds"]) for row in values)
        worst = max(values, key=lambda row: abs(row["residual_arcseconds"]))
        metrics[event] = {"samples": len(values), "mean_signed_arcseconds": sum(row["residual_arcseconds"] for row in values) / len(values), "p95_abs_arcseconds": absolute[math.ceil(len(absolute) * .95) - 1], "max_abs_arcseconds": absolute[-1], "max_case": f"{worst['location']} {worst['date']}"}
    result = {"source_report_sha256": hashlib.sha256(report_path.read_bytes()).hexdigest(), "fixture_sha256": report["fixture_sha256"], "ephemeris_sha256": digest, "skyfield_version": skyfield.__version__, "definition": "Topocentric apparent altitude at engine raw event, minus oracle target. Asr target uses geocentric declination at oracle transit. No refraction beyond fixed target.", "threshold_status": "Diagnostic only; angular threshold depends on event conditioning and has not been approved.", "metrics": metrics, "samples": rows}
    out = Path(args.output)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(metrics, indent=2))


if __name__ == "__main__":
    main()
