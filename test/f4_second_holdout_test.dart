import 'package:test/test.dart';

import '../scripts/analyze_f3_holdout.dart';

void main() {
  test(
    'AUD-012 topocentric model meets frozen targets on the second holdout',
    () {
      final report = analyzeHoldout(
        'test/data/reference/astronomy/f4-topocentric-holdout.json',
      );
      final metrics = report['metrics'] as Map<String, dynamic>;
      expect(metrics.length, 7);
      for (final entry in metrics.entries) {
        final value = entry.value as Map<String, dynamic>;
        expect(value['samples'], 24, reason: entry.key);
        expect(value['availability_mismatches'], 0, reason: entry.key);
        expect(value['date_mismatches'], 0, reason: entry.key);
        expect(value['date_unknown'], 0, reason: entry.key);
        expect(value['proposed_target_pass'], isTrue, reason: entry.key);
      }
    },
  );
}
