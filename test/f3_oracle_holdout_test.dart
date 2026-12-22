import 'package:test/test.dart';

import '../scripts/analyze_f3_holdout.dart';

void main() {
  test(
    'AUD-010 F3 holdout retains correct dates, availability and maximum bounds',
    () {
      final result = analyzeHoldout();
      final metrics = result['metrics'] as Map<String, dynamic>;
      expect(metrics.length, 7);
      for (final entry in metrics.entries) {
        final m = entry.value as Map<String, dynamic>;
        expect(m['samples'], 32, reason: entry.key);
        expect(m['availability_mismatches'], 0, reason: entry.key);
        expect(m['date_mismatches'], 0, reason: entry.key);
        expect(m['date_unknown'], 0, reason: entry.key);
        expect(
          m['max_abs_seconds'] as double,
          lessThanOrEqualTo(m['proposed_max_seconds'] as double),
          reason: entry.key,
        );
      }
    },
  );
}
