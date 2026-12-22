#!/usr/bin/env python3
"""Generate a pinned independent high-latitude crossing diagnostic.

One-minute sampling plus bisection; extremely short grazing crossings can be
missed. The fixture is diagnostic, not a proof of physical unavailability.
"""
from datetime import datetime, timedelta, timezone
import argparse
import hashlib
from importlib.metadata import version
import json
import os
from pathlib import Path

import skyfield
from skyfield import almanac
from skyfield.api import Loader, wgs84
from generate_jpl_solar_reference import all_crossings

ROOT = Path(__file__).resolve().parent.parent
LATITUDES = [-75, -67, -60, -55, 55, 60, 67, 75]
DATES = [(2026, 3, 20), (2026, 6, 21), (2026, 9, 22), (2026, 12, 21)]
TARGETS = {"sunrise": (-50 / 60, True), "sunset": (-50 / 60, False), "fajr_18": (-18, True), "isha_17": (-17, False)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--near-grazing', action='store_true', help='use a fixed near-polar-circle diagnostic deck')
    args = parser.parse_args()
    cache = Path(os.environ["SKYFIELD_CACHE_DIR"])
    loader = Loader(str(cache))
    eph = loader("de421.bsp")
    ts = loader.timescale()
    earth, sun = eph["earth"], eph["sun"]
    records = []
    latitudes = [-67.42, -67.40, -65.75, -65.73, 65.73, 65.75, 67.40, 67.42] if args.near_grazing else LATITUDES
    dates = [(2026, 6, 21), (2026, 12, 21)] if args.near_grazing else DATES
    for latitude in latitudes:
        topos = wgs84.latlon(latitude, 0, elevation_m=0)
        observer = earth + topos
        for year, month, day in dates:
            start = datetime(year, month, day, tzinfo=timezone.utc)
            end = start + timedelta(days=1)
            transit_times, kinds = almanac.find_discrete(ts.from_datetime(start), ts.from_datetime(end), almanac.meridian_transits(eph, sun, topos))
            upper = [t.utc_datetime() for t, kind in zip(transit_times, kinds) if int(kind) == 1]
            if len(upper) != 1:
                raise ValueError(f"Expected one transit: {latitude} {start}")
            transit = upper[0]
            instants = [transit - timedelta(hours=12) + timedelta(minutes=i) for i in range(1441)]
            altitudes = observer.at(ts.from_datetimes(instants)).observe(sun).apparent().altaz()[0].degrees
            samples = list(zip(instants, map(float, altitudes)))
            def altitude_at(instant):
                return observer.at(ts.from_datetime(instant)).observe(sun).apparent().altaz()[0].degrees
            events = {}
            for name, (target, rising) in TARGETS.items():
                crossings = all_crossings(samples, target, rising, altitude_at)
                selected = [value for value in crossings if value < transit] if rising else [value for value in crossings if value > transit]
                event = (selected[-1] if rising else selected[0]) if selected else None
                half = samples[:721] if rising else samples[720:]
                values = [altitude - target for _, altitude in half]
                margin = min(values) if min(values) > 0 else max(values) if max(values) < 0 else 0.0
                events[name] = {"time_utc": event.isoformat().replace("+00:00", "Z") if event else None, "sampled_extremum_margin_deg": margin}
            records.append({"latitude": latitude, "longitude": 0, "date": start.date().isoformat(), "transit_utc": transit.isoformat().replace("+00:00", "Z"), "events": events})
    output = {"source": "Skyfield topocentric apparent altitude, JPL DE421", "skyfield_version": skyfield.__version__, "numpy_version": version("numpy"), "ephemeris_sha256": hashlib.sha256((cache / "de421.bsp").read_bytes()).hexdigest(), "generator_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(), "assumptions": "UTC civil dates, longitude 0, sea level, no atmospheric correction except fixed horizon target; one-minute sampling; no corrections from published schedules.", "records": records}
    path = ROOT / ("test/data/reference/astronomy/f4-near-grazing-oracle.json" if args.near_grazing else "test/data/reference/astronomy/f4-polar-oracle.json")
    path.write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(records)} location-days, {len(records) * len(TARGETS)} events to {path}")


if __name__ == "__main__":
    main()
