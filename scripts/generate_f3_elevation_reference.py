#!/usr/bin/env python3
"""Build an elevation diagnostic with matched horizon thresholds and DE421."""

from datetime import date, datetime, time, timedelta, timezone
from importlib.metadata import version
import hashlib
import json
import math
import os
from pathlib import Path
from zoneinfo import ZoneInfo, reset_tzpath

import skyfield
from skyfield import almanac
from skyfield.api import Loader, wgs84

from generate_jpl_solar_reference import all_crossings

ROOT = Path(__file__).resolve().parent.parent
CASES = [("Banda Aceh", 5.55, 95.32, "Asia/Jakarta"), ("Makassar", -5.14, 119.42, "Asia/Makassar")]
ELEVATIONS = [0, 64, 500, 1000, 2000, 3000]
DATES = [date(2025, 2, 15), date(2027, 8, 15)]


def iso(value):
    return value.astimezone(timezone.utc).isoformat(timespec="microseconds").replace("+00:00", "Z")


def main():
    reset_tzpath(())
    cache = Path(os.environ["SKYFIELD_CACHE_DIR"]).resolve()
    loader = Loader(str(cache))
    ts = loader.timescale()
    eph = loader("de421.bsp")
    earth, sun = eph["earth"], eph["sun"]
    records = []
    for name, lat, lon, zone_name in CASES:
        zone = ZoneInfo(zone_name)
        for elevation in ELEVATIONS:
            topos = wgs84.latlon(lat, lon, elevation_m=elevation)
            observer = earth + topos
            transit_function = almanac.meridian_transits(eph, sun, topos)
            threshold = -(50 + 1.76 * math.sqrt(elevation)) / 60
            for day in DATES:
                def boundary(offset):
                    return datetime.combine(day + timedelta(days=offset), time.min, tzinfo=zone).astimezone(timezone.utc)
                start, end = boundary(0), boundary(1)
                times, kinds = almanac.find_discrete(ts.from_datetime(start), ts.from_datetime(end), transit_function)
                upper = [instant.utc_datetime() for instant, kind in zip(times, kinds) if int(kind) == 1]
                if len(upper) != 1:
                    raise ValueError(f"Expected one transit for {name} {day}: {len(upper)}")
                transit = upper[0]
                instants = [transit - timedelta(hours=12) + timedelta(minutes=5 * i) for i in range(289)]
                altitudes = observer.at(ts.from_datetimes(instants)).observe(sun).apparent().altaz()[0].degrees
                samples = list(zip(instants, map(float, altitudes)))
                def altitude_at(instant):
                    return observer.at(ts.from_datetime(instant)).observe(sun).apparent().altaz()[0].degrees
                sunrise = [x for x in all_crossings(samples, threshold, True, altitude_at) if x < transit]
                sunset = [x for x in all_crossings(samples, threshold, False, altitude_at) if x > transit]
                records.append({"location": name, "latitude": lat, "longitude": lon, "elevation_m": elevation,
                                "civil_timezone": zone_name, "date": day.isoformat(), "horizon_degrees": threshold,
                                "civil_window_utc": {"previous_start": iso(boundary(-1)), "start": iso(start), "end": iso(end), "next_end": iso(boundary(2))},
                                "events_utc": {"transit": iso(transit), "sunrise": iso(sunrise[-1]) if sunrise else None, "sunset": iso(sunset[0]) if sunset else None}})
    result = {"role": "elevation diagnostic, not an independent horizon model validation",
              "source": "Skyfield topocentric apparent altitude and NASA JPL DE421",
              "skyfield_version": skyfield.__version__, "tzdata_version": version("tzdata"),
              "ephemeris_sha256": hashlib.sha256((cache / "de421.bsp").read_bytes()).hexdigest(),
              "generator_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "assumptions": "Engine horizon altitude used as the oracle target; validates solar solving with matched definitions, not the horizon formula or actual weather.",
              "records": records}
    destination = ROOT / "test/data/reference/astronomy/f3-jpl-elevation-diagnostic.json"
    destination.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(records)} records to {destination}")


if __name__ == "__main__":
    main()
