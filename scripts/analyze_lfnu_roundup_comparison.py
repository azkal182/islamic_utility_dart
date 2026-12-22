#!/usr/bin/env python3
"""Compare the LFNU Bangsri engine export with published minute schedules."""

from __future__ import annotations

import argparse
import csv
from datetime import datetime, timedelta
import json
from pathlib import Path


DEFAULT_DIR = Path("build/reference/lfnu")
EVENTS = ("imsak", "fajr", "sunrise", "dhuha", "dhuhr", "asr", "maghrib", "isha")
LABELS = {
    "imsak": "Imsak",
    "fajr": "Subuh",
    "sunrise": "Terbit",
    "dhuha": "Dhuha",
    "dhuhr": "Zuhur",
    "asr": "Asar",
    "maghrib": "Maghrib",
    "isha": "Isya",
}


def seconds(value: str) -> int:
    hour, minute, *second = map(int, value.split(":"))
    return hour * 3600 + minute * 60 + (second[0] if second else 0)


def signed_delta(engine: int, published: int) -> int:
    delta = engine - published
    if delta > 43200:
        delta -= 86400
    if delta < -43200:
        delta += 86400
    return delta


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--sunrise-nearest",
        action="store_true",
        help="round Terbit to the nearest minute; round all other events up",
    )
    parser.add_argument("--input-csv", type=Path, default=DEFAULT_DIR / "bangsri-2026-engine-comparison.csv")
    parser.add_argument("--output-dir", type=Path, default=DEFAULT_DIR)
    args = parser.parse_args()

    suffix = "mixed-rounding" if args.sunrise_nearest else "round-up"
    rounding_label = (
        "round up all events except Terbit, which uses nearest-minute rounding"
        if args.sunrise_nearest
        else "round up every event to the next whole minute"
    )
    source_path = args.input_csv
    args.output_dir.mkdir(parents=True, exist_ok=True)
    with source_path.open(encoding="utf-8", newline="") as stream:
        rows = list(csv.DictReader(stream))

    def compare(row, event):
        key = f"engine_{event}_local_datetime"
        if key not in row or not row[key]:
            raise ValueError(f"Missing {key}; regenerate the date-aware engine export first")
        raw = datetime.fromisoformat(row[key].replace("Z", "+00:00")).replace(tzinfo=None)
        minute = raw.replace(second=0, microsecond=0)
        remainder = raw - minute
        add = remainder >= timedelta(seconds=30) if args.sunrise_nearest and event == "sunrise" else remainder > timedelta(0)
        engine = minute + (timedelta(minutes=1) if add else timedelta(0))
        published = datetime.fromisoformat(f"{row['date']}T{row[f'source_{event}']}:00")
        delta = int((engine - published).total_seconds())
        clock_delta = signed_delta(seconds(engine.strftime("%H:%M")), seconds(row[f"source_{event}"]))
        return delta, clock_delta, engine, published

    summaries = {}
    output = []
    for event in EVENTS:
        differences = []
        for row in rows:
            delta, clock_delta, engine, published = compare(row, event)
            differences.append(
                (delta, row["date"], engine.strftime("%Y-%m-%d %H:%M"), row[f"source_{event}"], engine.date() != published.date(), clock_delta)
            )

        minimum = min(differences, key=lambda item: abs(item[0]))
        maximum = max(differences, key=lambda item: abs(item[0]))
        summaries[event] = {
            "label": LABELS[event],
            "samples": len(differences),
            "min_absolute_seconds": abs(minimum[0]),
            "min_absolute_date": minimum[1],
            "max_absolute_seconds": abs(maximum[0]),
            "max_absolute_signed_seconds": maximum[0],
            "max_absolute_date": maximum[1],
            "max_absolute_source": maximum[3],
            "max_absolute_engine_rounded": maximum[2],
            "signed_min_seconds": min(item[0] for item in differences),
            "signed_max_seconds": max(item[0] for item in differences),
            "exact_matches": sum(item[0] == 0 for item in differences),
            "mismatches": sum(item[0] != 0 for item in differences),
            "date_mismatches_assuming_same_day": sum(item[4] for item in differences),
            "clock_only_exact_matches": sum(item[5] == 0 for item in differences),
            "source_date_assumptions": len(differences),
        }

    for row in rows:
        detail = {"date": row["date"], "is_ramadan": row["is_ramadan"]}
        for event in EVENTS:
            delta, clock_delta, engine, published = compare(row, event)
            detail[f"source_{event}"] = row[f"source_{event}"]
            detail[f"engine_{suffix}_{event}"] = engine.strftime("%Y-%m-%d %H:%M")
            detail[f"delta_{event}_seconds"] = delta
            detail[f"clock_only_delta_{event}_seconds"] = clock_delta
            detail[f"date_mismatch_{event}"] = engine.date() != published.date()
        output.append(detail)

    csv_path = args.output_dir / f"bangsri-2026-{suffix}-comparison.csv"
    with csv_path.open("w", encoding="utf-8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=output[0].keys())
        writer.writeheader()
        writer.writerows(output)

    result = {
        "dataset": "bangsri-2026",
        "rounding": rounding_label,
        "delta_sign": "rounded engine minus NU Online PDF, seconds",
        "date_assumption": "Source schedule date is treated as local event occurrence date; rollover is not specified by the PDF.",
        "days": len(rows),
        "metrics": summaries,
    }
    json_path = args.output_dir / f"bangsri-2026-{suffix}-comparison.json"
    json_path.write_text(
        json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )

    markdown = [
        f"# LFNU Bangsri 2026 — {suffix} comparison",
        "",
        f"- Days: {len(rows)}",
        f"- Rule: {rounding_label}; exact minute values remain unchanged.",
        "- Delta: rounded engine minus NU Online PDF, in seconds; positive means later.",
        "- The engine used the LFNU preset, including its configured Ramadan Maghrib +1 minute.",
        "- PDF values are minute-only; this is a schedule parity check, not a second-precision source validation.",
        "- Source schedule date is assumed to be the event occurrence date; midnight rollover is not independently specified.",
        "",
        "| Jadwal | Hari tidak cocok | Selisih absolut terbesar | Tanggal | Engine | PDF | Cocok persis |",
        "|---|---:|---:|---|---|---|---:|",
    ]
    for event in EVENTS:
        metric = summaries[event]
        markdown.append(
            f"| {LABELS[event]} | {metric['mismatches']}/{metric['samples']} "
            f"| {metric['max_absolute_seconds']} dtk "
            f"| {metric['max_absolute_date']} "
            f"| {metric['max_absolute_engine_rounded']} "
            f"| {metric['max_absolute_source']} "
            f"| {metric['exact_matches']}/{metric['samples']} |"
        )
    markdown.extend(
        [
            "",
            "## Rentang selisih bertanda",
            "",
            "| Jadwal | Paling awal | Paling akhir |",
            "|---|---:|---:|",
        ]
    )
    for event in EVENTS:
        metric = summaries[event]
        markdown.append(
            f"| {LABELS[event]} | {metric['signed_min_seconds']} dtk "
            f"| +{metric['signed_max_seconds']} dtk |"
        )
    markdown_path = args.output_dir / f"bangsri-2026-{suffix}-comparison.md"
    markdown_path.write_text("\n".join(markdown) + "\n", encoding="utf-8")
    print("\n".join(markdown))


if __name__ == "__main__":
    main()
