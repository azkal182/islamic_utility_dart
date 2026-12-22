#!/usr/bin/env python3
"""Validate the supplied Jepara CSV/JSON without altering either source."""

import csv
from datetime import date, timedelta
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
DIR = ROOT / "test/data/reference/lfnu/jepara-2026-2027"
STEM = "nu_jepara_prayer_times_2026-10_to_2027-12"
EVENTS = ("imsak", "fajr", "sunrise", "duha", "dhuhr", "asr", "maghrib", "isha")


def main():
    json_path = DIR / f"{STEM}.json"
    csv_path = DIR / f"{STEM}.csv"
    data = json.loads(json_path.read_text(encoding="utf-8"))
    with csv_path.open(encoding="utf-8-sig", newline="") as stream:
        csv_rows = list(csv.DictReader(stream))
    rows = data["records"]
    meta = data["metadata"]
    if len(rows) != len(csv_rows) or len(rows) != meta["days"]:
        raise ValueError("CSV, JSON and metadata day counts differ")
    first = date.fromisoformat(meta["date_start"])
    last = date.fromisoformat(meta["date_end"])
    if len(rows) != (last - first).days + 1:
        raise ValueError("Period length differs from record count")
    ramadan = 0
    source_counts = {}
    for index, (record, row) in enumerate(zip(rows, csv_rows)):
        expected = (first + timedelta(days=index)).isoformat()
        if record["date"] != expected or row["date"] != expected:
            raise ValueError(f"Missing, duplicate or out-of-order date at {index}")
        for event in EVENTS:
            clock = record[event]
            if not re.fullmatch(r"(?:[01]\d|2[0-3]):[0-5]\d", clock) or row[event] != clock:
                raise ValueError(f"Invalid or inconsistent {event} on {expected}")
        if not isinstance(record["is_ramadan"], bool) or row["is_ramadan"].lower() not in ("true", "false") or (row["is_ramadan"].lower() == "true") != record["is_ramadan"]:
            raise ValueError(f"Inconsistent Ramadan flag on {expected}")
        if row["source_url"] != record["source_url"]:
            raise ValueError(f"Inconsistent source URL on {expected}")
        source_counts[record["source_url"]] = source_counts.get(record["source_url"], 0) + 1
        ramadan += int(record["is_ramadan"])
    if meta["values"] != len(rows) * len(EVENTS):
        raise ValueError("Metadata event count differs")
    source_metadata = {item["url"]: item["rows"] for item in data["sources"]}
    if source_counts != source_metadata or len(source_metadata) != len(data["sources"]):
        raise ValueError("Monthly source URLs or row counts do not match metadata")
    result = {"days": len(rows), "events": len(rows) * len(EVENTS), "ramadan_days": ramadan, "first": first.isoformat(), "last": last.isoformat(), "csv_sha256": hashlib.sha256(csv_path.read_bytes()).hexdigest(), "json_sha256": hashlib.sha256(json_path.read_bytes()).hexdigest(), "source_html_hashes_verified": False}
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
