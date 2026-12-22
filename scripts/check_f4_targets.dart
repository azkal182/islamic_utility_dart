import 'dart:io';

import 'analyze_f3_holdout.dart';

/// Extended comparison against the audit's target table.
/// Gates the user-approved target table and correctness counts.
void main() {
  var failures = 0;
  for (final fixture in <String, int>{
    holdoutPath: 32,
    'test/data/reference/astronomy/f4-topocentric-holdout.json': 24,
  }.entries) {
    final report = analyzeHoldout(fixture.key);
    final metrics = report['metrics'] as Map<String, dynamic>;
    print('Fixture: ${fixture.key}');
    for (final entry in metrics.entries) {
      final data = entry.value as Map<String, dynamic>;
      final correct =
          data['availability_mismatches'] == 0 &&
          data['date_mismatches'] == 0 &&
          data['date_unknown'] == 0;
      final approvedTarget =
          data['proposed_target_pass'] == true &&
          data['samples'] == fixture.value;
      final passed = correct && approvedTarget;
      print(
        '${entry.key}: ${passed ? 'PASS' : 'FAIL'} (P95=${data['p95_abs_seconds']}s, max=${data['max_abs_seconds']}s; proposal_table_met=${data['proposed_target_pass']})',
      );
      if (!passed) failures++;
    }
  }
  if (failures > 0) exitCode = 1;
}
