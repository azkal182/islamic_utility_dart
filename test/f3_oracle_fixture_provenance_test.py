import json
from datetime import datetime
from pathlib import Path
import unittest


class F3OracleFixtureProvenanceTest(unittest.TestCase):
    def test_adding_dhuha_does_not_change_other_precise_events(self):
        root = Path(__file__).resolve().parent / "data/reference/astronomy"
        before = json.loads((root / "f3-jpl-holdout-before-dhuha.json").read_text(encoding="utf-8"))
        after = json.loads((root / "f3-jpl-holdout.json").read_text(encoding="utf-8"))
        self.assertEqual(before["ephemeris_sha256"], after["ephemeris_sha256"])
        self.assertEqual(len(before["records"]), len(after["records"]))
        for a, b in zip(before["records"], after["records"]):
            for key in ("location", "date", "latitude", "longitude", "civil_timezone", "civil_window_utc"):
                self.assertEqual(a[key], b[key])
            for event, value in a["events_utc"].items():
                self.assertEqual(value, b["events_utc"][event])
            self.assertIn("dhuha_4_5", b["events_utc"])

    def test_fractional_reference_preserves_original_cases_and_model(self):
        root = Path(__file__).resolve().parent / "data/reference/astronomy"
        old = json.loads((root / "f3-jpl-holdout-whole-second.json").read_text(encoding="utf-8"))
        new = json.loads((root / "f3-jpl-holdout.json").read_text(encoding="utf-8"))
        self.assertEqual(old["ephemeris_sha256"], new["ephemeris_sha256"])
        self.assertEqual(old["source_generator_sha256"], new["source_generator_sha256"])
        self.assertEqual(old["skyfield_version"], new["skyfield_version"])
        self.assertEqual(old["tzdata_version"], new["tzdata_version"])
        self.assertEqual(len(old["records"]), 32)
        self.assertEqual(len(old["records"]), len(new["records"]))
        for before, after in zip(old["records"], new["records"]):
            for key in ("location", "date", "latitude", "longitude", "civil_timezone", "civil_window_utc"):
                self.assertEqual(before[key], after[key])
            for event, before_value in before["events_utc"].items():
                after_value = after["events_utc"][event]
                self.assertEqual(before_value is None, after_value is None)
                if before_value is not None:
                    a = datetime.fromisoformat(before_value.replace("Z", "+00:00"))
                    b = datetime.fromisoformat(after_value.replace("Z", "+00:00"))
                    self.assertLessEqual(abs((a - b).total_seconds()), 0.500001)


if __name__ == "__main__":
    unittest.main()
