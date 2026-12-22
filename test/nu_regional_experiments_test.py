import importlib.util
import unittest
from datetime import datetime, timezone
from pathlib import Path

SPEC = importlib.util.spec_from_file_location(
    'nu_regional_rounding',
    Path(__file__).resolve().parent.parent / 'scripts/experiment_nu_regional_rounding.py',
)
module = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(module)


class RegionalRoundingTest(unittest.TestCase):
    def test_mixed_sunrise_and_other_event_use_different_boundaries(self):
        value = '2027-01-01T05:30:20.000000Z'
        self.assertEqual(module.display(value, 'sunrise', 'mixed'), datetime(2027, 1, 1, 5, 30, tzinfo=timezone.utc))
        self.assertEqual(module.display(value, 'fajr', 'mixed'), datetime(2027, 1, 1, 5, 31, tzinfo=timezone.utc))

    def test_whole_second_truncation_and_shift_cross_midnight(self):
        value = '2027-01-01T00:00:00.500000Z'
        self.assertEqual(module.display(value, 'fajr', 'mixed', truncate=True), datetime(2027, 1, 1, tzinfo=timezone.utc))
        self.assertEqual(module.display(value, 'sunrise', 'mixed', shift=-2), datetime(2027, 1, 1, tzinfo=timezone.utc))

    def test_unavailable_events_are_not_omitted_from_counts(self):
        row = {'location': 'kota-sabang', 'event': 'fajr', 'effective_utc': ''}
        result = module.evaluate([row], 'mixed')['all']
        self.assertEqual((result['samples'], result['missing']), (1, 1))


if __name__ == '__main__':
    unittest.main()
