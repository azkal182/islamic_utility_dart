"""Generate a pinned F1 civil-date transit oracle using Skyfield and DE421.

Run from the repository root with Skyfield 1.55, tzdata and DE421 available.
The ephemeris is downloaded to SKYFIELD_CACHE_DIR when absent.
"""

from datetime import date, datetime, time, timedelta, timezone
from importlib.metadata import version
from pathlib import Path
from zoneinfo import ZoneInfo, reset_tzpath
import hashlib
import json
import os
import sys

import skyfield
from skyfield import almanac
from skyfield.api import Loader, wgs84


CASES = [
    ("Dateline East", 0.0, 179.9, "Pacific/Tarawa"),
    ("Dateline West", 0.0, -179.9, "Etc/GMT+12"),
    ("Apia", -13.833, -171.75, "Pacific/Apia"),
    ("Kiritimati", 1.87, -157.43, "Pacific/Kiritimati"),
    ("Chatham", -43.95, -176.56, "Pacific/Chatham"),
    ("Suva", -18.14, 178.44, "Pacific/Fiji"),
    ("Kathmandu", 27.72, 85.32, "Asia/Kathmandu"),
    ("New York", 40.7128, -74.006, "America/New_York"),
    ("Jakarta", -6.2, 106.8, "Asia/Jakarta"),
]
DATES = [date(2024, 2, 29), date(2026, 3, 8), date(2026, 4, 17),
         date(2026, 4, 18), date(2026, 6, 11), date(2026, 6, 12),
         date(2026, 11, 1), date(2026, 12, 31)]


def iso(value):
    return value.astimezone(timezone.utc).isoformat().replace("+00:00", "Z")


def main():
    # Force the recorded tzdata package instead of a machine-specific TZPATH.
    reset_tzpath(())
    cache = Path(os.environ.get("SKYFIELD_CACHE_DIR", ".dart_tool/f1-skyfield"))
    loader = Loader(str(cache))
    timescale = loader.timescale()
    eph = loader("de421.bsp")
    rows = []
    for name, lat, lon, zone_name in CASES:
        zone = ZoneInfo(zone_name)
        observer = wgs84.latlon(lat, lon)
        transit = almanac.meridian_transits(eph, eph["sun"], observer)
        for day in DATES:
            start = datetime.combine(day, time.min, tzinfo=zone).astimezone(timezone.utc)
            end = datetime.combine(day + timedelta(days=1), time.min, tzinfo=zone).astimezone(timezone.utc)
            previous_start = datetime.combine(day - timedelta(days=1), time.min, tzinfo=zone).astimezone(timezone.utc)
            next_end = datetime.combine(day + timedelta(days=2), time.min, tzinfo=zone).astimezone(timezone.utc)
            times, states = almanac.find_discrete(timescale.from_datetime(start), timescale.from_datetime(end), transit)
            upper = [t.utc_datetime() for t, state in zip(times, states) if int(state) == 1]
            if len(upper) != 1:
                raise ValueError(f"Expected one transit for {name} {day}: {len(upper)}")
            rows.append({"location": name, "latitude": lat, "longitude": lon,
                         "timezone": zone_name, "date": day.isoformat(),
                         "start_utc": iso(start), "end_utc": iso(end),
                         "previous_start_utc": iso(previous_start), "next_end_utc": iso(next_end),
                         "transit_utc": iso(upper[0])})
    path = Path("test/data/reference/astronomy/f1-civil-transits.json")
    data = {"source": "Skyfield meridian transits and NASA JPL DE421",
            "skyfield": skyfield.__version__, "tzdata": version("tzdata"),
            "python": sys.version.split()[0], "numpy": version("numpy"),
            "jplephem": version("jplephem"), "sgp4": version("sgp4"),
            "generator_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
            "ephemeris_sha256": hashlib.sha256((cache / "de421.bsp").read_bytes()).hexdigest(),
            "records": rows}
    path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(rows)} records to {path}")


if __name__ == "__main__":
    main()
