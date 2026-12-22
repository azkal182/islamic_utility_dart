#!/usr/bin/env python3
"""Generate a Skyfield/DE421 holdout fixture without overwriting history.

Requires Skyfield 1.55, tzdata and a local DE421 cache. Run from repo root.
The holdout cases are frozen here before checking candidate model outcomes.
"""

from datetime import date, datetime, time, timedelta, timezone
from importlib.metadata import version
import hashlib
import json
import os
from pathlib import Path
import tempfile
from zoneinfo import ZoneInfo, reset_tzpath

import generate_jpl_solar_reference as source
from skyfield.api import Loader, wgs84

ROOT = Path(__file__).resolve().parent.parent
CASES = [
    ("Banda Aceh", 5.55, 95.32, "Asia/Jakarta"),
    ("Padang", -0.95, 100.35, "Asia/Jakarta"),
    ("Makassar", -5.14, 119.42, "Asia/Makassar"),
    ("Jayapura", -2.53, 140.72, "Asia/Jayapura"),
    ("Kathmandu", 27.72, 85.32, "Asia/Kathmandu"),
    ("Lisbon", 38.72, -9.14, "Europe/Lisbon"),
    ("Buenos Aires", -34.60, -58.38, "America/Argentina/Buenos_Aires"),
    ("Auckland", -36.85, 174.76, "Pacific/Auckland"),
]
DATES = [date(2025, 2, 15), date(2025, 5, 15), date(2027, 8, 15), date(2027, 11, 15)]


def main():
    reset_tzpath(())
    source.LOCATIONS = CASES
    source.DATES = DATES
    source.PROFILES = [source.PROFILES[0]]
    # Preserve the independent oracle's fractional seconds; cases and model
    # are unchanged from the archived whole-second fixture.
    source.iso_utc = lambda value: value.astimezone(timezone.utc).isoformat(timespec="microseconds").replace("+00:00", "Z")
    cache = Path(os.environ["SKYFIELD_CACHE_DIR"]).resolve()
    with tempfile.TemporaryDirectory(prefix="f3-oracle-") as tmp:
        output_dir = Path(tmp) / "test/data/reference/astronomy"
        output_dir.mkdir(parents=True)
        old = Path.cwd()
        try:
            os.chdir(tmp)
            source.main()
        finally:
            os.chdir(old)
        result = json.loads((output_dir / "jpl-de421-2026.json").read_text(encoding="utf-8"))
    result["fixture_role"] = "F3 holdout: locations/dates frozen before model tuning"
    result["assumptions"]["rounding"] = "UTC oracle timestamps preserved to microsecond representation; no event-minute rounding."
    result["coordinate_source"] = "Approximate representative city coordinates; not surveyed observer locations."
    result["assumptions"]["dhuha_solar_center_altitude_degrees"] = 4.5
    result["tzdata_version"] = version("tzdata")
    result["ephemeris_sha256"] = hashlib.sha256((cache / "de421.bsp").read_bytes()).hexdigest()
    result["generator_sha256"] = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
    result["source_generator_sha256"] = hashlib.sha256(Path(source.__file__).read_bytes()).hexdigest()
    loader = Loader(str(cache))
    ts = loader.timescale()
    eph = loader("de421.bsp")
    earth, sun = eph["earth"], eph["sun"]
    for row in result["records"]:
        civil = date.fromisoformat(row["date"])
        zone = ZoneInfo(row["civil_timezone"])
        def boundary(offset):
            return datetime.combine(civil + timedelta(days=offset), time.min, tzinfo=zone).astimezone(timezone.utc).isoformat().replace("+00:00", "Z")
        row["civil_window_utc"] = {"previous_start": boundary(-1), "start": boundary(0), "end": boundary(1), "next_end": boundary(2)}
        transit = datetime.fromisoformat(row["events_utc"]["transit"].replace("Z", "+00:00"))
        observer = earth + wgs84.latlon(row["latitude"], row["longitude"], elevation_m=0)
        instants = [transit - timedelta(hours=12) + timedelta(minutes=5 * i) for i in range(289)]
        altitudes = observer.at(ts.from_datetimes(instants)).observe(sun).apparent().altaz()[0].degrees
        samples = list(zip(instants, map(float, altitudes)))
        def altitude_at(instant):
            return observer.at(ts.from_datetime(instant)).observe(sun).apparent().altaz()[0].degrees
        crossings = [instant for instant in source.all_crossings(samples, 4.5, True, altitude_at) if instant < transit]
        row["events_utc"]["dhuha_4_5"] = source.iso_utc(crossings[-1]) if crossings else None
    destination = ROOT / "test/data/reference/astronomy/f3-jpl-holdout.json"
    destination.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(result['records'])} holdout records to {destination}")


if __name__ == "__main__":
    main()
