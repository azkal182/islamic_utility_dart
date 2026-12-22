"""Validate the user-supplied regional NU files without modifying them."""
import csv
import hashlib
import json
import re
from datetime import date, datetime, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = (
    Path(__file__).resolve().parent.parent
    / 'test/data/reference/lfnu/indonesia-regional-2026-2027'
)
EVENTS = ('imsak', 'fajr', 'sunrise', 'duha', 'dhuhr', 'asr', 'maghrib', 'isha')


def read_csv(path):
    with path.open(encoding='utf-8', newline='') as source:
        return list(csv.DictReader(source))


def main():
    manifest = json.loads((ROOT / 'manifest.json').read_text(encoding='utf-8'))
    combined = read_csv(ROOT / 'combined_prayer_times.csv')
    expected = {}
    for loc in manifest['locations']:
        for ext in ('json', 'csv'):
            data = (ROOT / loc[ext]).read_bytes()
            if hashlib.sha256(data).hexdigest() != loc[ext + '_sha256']:
                raise ValueError(f"Hash mismatch: {loc[ext]}")
        doc = json.loads((ROOT / loc['json']).read_text(encoding='utf-8'))
        meta, records = doc['metadata'], doc['records']
        rows = read_csv(ROOT / loc['csv'])
        if len(records) != loc['days'] or len(rows) != len(records):
            raise ValueError(f"Wrong count: {loc['slug']}")
        for field in ('latitude', 'longitude'):
            if meta['coordinates'][field] != loc[field]:
                raise ValueError(f"Coordinate mismatch: {loc['slug']} {field}")
        for field in ('elevation_m', 'timezone', 'utc_offset'):
            if meta[field] != loc[field]:
                raise ValueError(f"Metadata mismatch: {loc['slug']} {field}")
        start = date.fromisoformat(manifest['requested_period']['start'])
        for i, (record, row) in enumerate(zip(records, rows)):
            if record['date'] != (start + timedelta(days=i)).isoformat():
                raise ValueError(f"Nonconsecutive date: {loc['slug']} {i}")
            local_noon = datetime.fromisoformat(
                record['date'] + 'T12:00:00'
            ).replace(tzinfo=ZoneInfo(loc['timezone']))
            actual_offset = local_noon.strftime('%z')
            if actual_offset != loc['utc_offset'].replace(':', ''):
                raise ValueError(f"Timezone offset mismatch: {loc['slug']} {record['date']}")
            for event in EVENTS:
                if not re.fullmatch(r'(?:[01]\d|2[0-3]):[0-5]\d', record[event]):
                    raise ValueError(f"Invalid clock: {loc['slug']} {i} {event}")
            for key in ('date', *EVENTS, 'source_url'):
                if row[key] != record[key]:
                    raise ValueError(f"CSV/JSON mismatch: {loc['slug']} {i} {key}")
            if row['is_ramadan'].lower() != str(record['is_ramadan']).lower():
                raise ValueError(f"Ramadan mismatch: {loc['slug']} {i}")
            expected[(loc['slug'], record['date'])] = (loc, record)
        if sum(r['is_ramadan'] for r in records) != loc['ramadan_days']:
            raise ValueError(f"Ramadan count: {loc['slug']}")
        if records[-1]['date'] != manifest['requested_period']['end']:
            raise ValueError(f"Unexpected end date: {loc['slug']}")
    seen = set()
    for row in combined:
        key = (row['location_id'], row['date'])
        if key not in expected or key in seen:
            raise ValueError(f'Unexpected or duplicate combined row: {key}')
        loc, record = expected[key]
        for field in (*EVENTS, 'source_url'):
            if row[field] != record[field]:
                raise ValueError(f'Combined mismatch: {key} {field}')
        for field in ('latitude', 'longitude', 'elevation_m'):
            if float(row[field]) != float(loc[field]):
                raise ValueError(f'Combined coordinates mismatch: {key} {field}')
        if (row['timezone'] != loc['timezone'] or
                row['is_ramadan'].lower() != str(record['is_ramadan']).lower()):
            raise ValueError(f'Combined metadata mismatch: {key}')
        seen.add(key)
    if (len(seen) != len(expected) or len(seen) != manifest['total_days'] or
            len(seen) * len(EVENTS) != manifest['total_values']):
        raise ValueError('Combined count mismatch')
    print(
        f"Validated {len(manifest['locations'])} locations, {len(seen)} days, "
        f"{len(seen) * len(EVENTS)} event values and "
        f"{2 * len(manifest['locations'])} supplied hashes."
    )


if __name__ == '__main__':
    main()
