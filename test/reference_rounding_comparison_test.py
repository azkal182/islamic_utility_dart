import csv
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


class ReferenceRoundingComparisonTest(unittest.TestCase):
    def test_same_clock_on_next_day_is_not_an_exact_match(self):
        root = Path(__file__).resolve().parent.parent
        events = ("imsak", "fajr", "sunrise", "dhuha", "dhuhr", "asr", "maghrib", "isha")
        with tempfile.TemporaryDirectory() as tmp:
            tmp = Path(tmp)
            row = {"date": "2026-01-01", "is_ramadan": "false"}
            for event in events:
                row[f"source_{event}"] = "04:00"
                row[f"engine_{event}_local_datetime"] = "2026-01-02T04:00:00.000Z"
            path = tmp / "input.csv"
            with path.open("w", newline="", encoding="utf-8") as stream:
                writer = csv.DictWriter(stream, fieldnames=row.keys())
                writer.writeheader()
                writer.writerow(row)
            subprocess.run([sys.executable, str(root / "scripts/analyze_lfnu_roundup_comparison.py"), "--input-csv", str(path), "--output-dir", str(tmp)], check=True, capture_output=True, text=True)
            result = json.loads((tmp / "bangsri-2026-round-up-comparison.json").read_text(encoding="utf-8"))
            for event in events:
                self.assertEqual(result["metrics"][event]["mismatches"], 1)
                self.assertEqual(result["metrics"][event]["date_mismatches_assuming_same_day"], 1)
                self.assertEqual(result["metrics"][event]["clock_only_exact_matches"], 1)


if __name__ == "__main__":
    unittest.main()
