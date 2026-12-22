#!/usr/bin/env python3
"""Generate a brand-new unseen Skyfield/JPL DE421 holdout fixture for F5.

Uses locations, years (1995-2040), and elevations (5m-3640m) not present in
F1, F3, or F4 fixtures. Run with:
  uv run --with skyfield==1.55 --with tzdata python scripts/generate_f5_unseen_holdout.py
"""

from datetime import date, datetime, time, timedelta, timezone
from importlib.metadata import version
import hashlib
import json
import math
import os
from pathlib import Path
from zoneinfo import ZoneInfo, reset_tzpath

from skyfield import almanac
from skyfield.api import Loader, wgs84

ROOT = Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "test/data/reference/astronomy/f5-unseen-jpl-holdout.json"

# Completely unseen locations (diverse latitudes -54.8..+64.1 and elevations 5..3640m)
LOCATIONS = [
    ("Quito", -0.1807, -78.4678, 2850.0, "America/Guayaquil"),
    ("La Paz", -16.4897, -68.1193, 3640.0, "America/La_Paz"),
    ("Ushuaia", -54.8019, -68.3030, 20.0, "America/Argentina/Ushuaia"),
    ("Reykjavik", 64.1466, -21.9426, 14.0, "Atlantic/Reykjavik"),
    ("Denver", 39.7392, -104.9903, 1609.0, "America/Denver"),
    ("Nairobi", -1.2921, 36.8219, 1795.0, "Africa/Nairobi"),
    ("Anchorage", 61.2181, -149.9003, 31.0, "America/Anchorage"),
    ("Surabaya", -7.2575, 112.7521, 5.0, "Asia/Jakarta"),
]

# Completely unseen years/dates spanning 1995-2040 (both Delta T regimes)
DATES = [
    date(1995, 3, 21),
    date(2003, 6, 21),
    date(2021, 9, 22),
    date(2031, 12, 21),
    date(2040, 5, 1),
]


def iso_utc(dt: datetime) -> str:
    return (
        dt.astimezone(timezone.utc)
        .isoformat(timespec="microseconds")
        .replace("+00:00", "Z")
    )


def horizon_degrees_for_elevation(elevation_m: float) -> float:
    signed_dip = (
        0.0
        if elevation_m == 0
        else math.copysign(1.76 * math.sqrt(abs(elevation_m)), elevation_m)
    )
    return -(50.0 + signed_dip) / 60.0


def bisect_crossing(t0: datetime, t1: datetime, target: float, alt_fn) -> datetime:
    f0 = alt_fn(t0) - target
    lo, hi = t0, t1
    for _ in range(48):
        mid = lo + (hi - lo) / 2
        fm = alt_fn(mid) - target
        if fm == 0:
            return mid
        if (f0 < 0) == (fm < 0):
            lo, f0 = mid, fm
        else:
            hi = mid
    return lo + (hi - lo) / 2


def all_crossings(samples, target: float, rising: bool, alt_fn):
    results = []
    for (t0, a0), (t1, a1) in zip(samples, samples[1:]):
        d0, d1 = a0 - target, a1 - target
        if rising and d0 <= 0 < d1:
            results.append(bisect_crossing(t0, t1, target, alt_fn))
        elif not rising and d0 >= 0 > d1:
            results.append(bisect_crossing(t0, t1, target, alt_fn))
    return results


def main():
    reset_tzpath(())
    cache_dir = Path(
        os.environ.get(
            "SKYFIELD_CACHE_DIR",
            str(Path(os.environ.get("TEMP", "/tmp")) / "islamic-utility-skyfield"),
        )
    ).resolve()
    cache_dir.mkdir(parents=True, exist_ok=True)
    loader = Loader(str(cache_dir))
    ts = loader.timescale()
    eph = loader("de421.bsp")
    earth, sun = eph["earth"], eph["sun"]

    records = []
    for name, lat, lon, elev, tz_name in LOCATIONS:
        zone = ZoneInfo(tz_name)
        topos = wgs84.latlon(lat, lon, elevation_m=elev)
        observer = earth + topos
        horizon_deg = horizon_degrees_for_elevation(elev)

        for civil in DATES:
            def boundary(offset: int) -> datetime:
                return datetime.combine(
                    civil + timedelta(days=offset), time.min, tzinfo=zone
                ).astimezone(timezone.utc)

            prev_start = boundary(-1)
            win_start = boundary(0)
            win_end = boundary(1)
            next_end = boundary(2)

            # Find upper meridian transit inside the civil day window
            f_transit = almanac.meridian_transits(eph, sun, topos)
            t_times, t_events = almanac.find_discrete(
                ts.from_datetime(win_start),
                ts.from_datetime(win_end),
                f_transit,
            )
            upper = [
                t.utc_datetime()
                for t, ev in zip(t_times, t_events)
                if ev == 1
            ]
            if len(upper) != 1:
                raise RuntimeError(
                    f"Expected 1 upper transit for {name} {civil}, got {len(upper)}"
                )
            transit = upper[0]

            # Sample 24h centered on transit at 5-minute intervals
            instants = [
                transit - timedelta(hours=12) + timedelta(minutes=5 * i)
                for i in range(289)
            ]
            altitudes = (
                observer.at(ts.from_datetimes(instants))
                .observe(sun)
                .apparent()
                .altaz()[0]
                .degrees
            )
            samples = list(zip(instants, map(float, altitudes)))

            def alt_at(instant: datetime) -> float:
                return float(
                    observer.at(ts.from_datetime(instant))
                    .observe(sun)
                    .apparent()
                    .altaz()[0]
                    .degrees
                )

            # Asr Shafi'i target altitude from apparent declination at transit
            _, dec_transit, _ = (
                earth.at(ts.from_datetime(transit)).observe(sun).apparent().radec(epoch="date")
            )
            asr_target = math.degrees(
                math.atan(1.0 / (1.0 + math.tan(math.radians(abs(lat - dec_transit.degrees)))))
            )

            def first_after(target: float):
                cs = [c for c in all_crossings(samples, target, False, alt_at) if c > transit]
                return iso_utc(cs[0]) if cs else None

            def last_before(target: float):
                cs = [c for c in all_crossings(samples, target, True, alt_at) if c < transit]
                return iso_utc(cs[-1]) if cs else None

            records.append(
                {
                    "location": name,
                    "latitude": lat,
                    "longitude": lon,
                    "elevation_m": elev,
                    "horizon_degrees": horizon_deg,
                    "civil_timezone": tz_name,
                    "date": civil.isoformat(),
                    "civil_window_utc": {
                        "previous_start": iso_utc(prev_start),
                        "start": iso_utc(win_start),
                        "end": iso_utc(win_end),
                        "next_end": iso_utc(next_end),
                    },
                    "events_utc": {
                        "transit": iso_utc(transit),
                        "sunrise": last_before(horizon_deg),
                        "sunset": first_after(horizon_deg),
                        "asr_shafii": first_after(asr_target) if alt_at(transit) > 0 else None,
                        "fajr_18": last_before(-18.0),
                        "isha_17": first_after(-17.0),
                        "dhuha_4_5": last_before(4.5),
                    },
                }
            )

    payload = {
        "fixture_role": "F5 unseen holdout: locations, years (1995-2040), and elevations (5-3640m) never used in F1-F4",
        "source": "NASA/JPL DE421 planetary ephemeris, evaluated with Skyfield",
        "skyfield_version": version("skyfield"),
        "tzdata_version": version("tzdata"),
        "ephemeris_sha256": hashlib.sha256((cache_dir / "de421.bsp").read_bytes()).hexdigest(),
        "generator_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "assumptions": {
            "horizon_model": "Engine elevation-aware horizon -(50 + 1.76*sqrt(h))/60 deg used as matched target.",
            "fajr_solar_center_altitude_degrees": -18.0,
            "isha_solar_center_altitude_degrees": -17.0,
            "dhuha_solar_center_altitude_degrees": 4.5,
            "asr_shadow_factor": 1.0,
            "atmospheric_refraction": "Zero-pressure topocentric apparent altitude; horizon target encodes standard refraction+semidiameter+dip.",
            "rounding": "UTC microsecond ISO-8601; no minute rounding.",
        },
        "records": records,
    }
    OUT_PATH.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {len(records)} unseen F5 holdout records to {OUT_PATH}")


if __name__ == "__main__":
    main()
