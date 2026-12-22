import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../scripts/analyze_nu_jepara.dart' as benchmark;

void main() {
  test('AUD-009 Jepara benchmark reports all dates and event values', () {
    final directory = Directory.systemTemp.createTempSync(
      'jepara-benchmark-test-',
    );
    try {
      benchmark.main(['--output-dir', directory.path]);
      final report =
          jsonDecode(
                File(
                  '${directory.path}/accuracy_report.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(
        report['dataset_sha256'],
        '43979ba5636762b665747051f4587b24f50143bf4f63501e449a5f4467f15f14',
      );
      final groups = report['groups'] as Map<String, dynamic>;
      for (final scenario in [
        'B00_nearest',
        'diagnostic_mixed',
        'diagnostic_up',
      ]) {
        final data =
            (groups[scenario] as Map<String, dynamic>)['all']
                as Map<String, dynamic>;
        expect(data['samples'], 3656, reason: scenario);
        expect(data['unavailable'], 0, reason: scenario);
        expect(data['date_mismatches_assuming_same_day'], 0, reason: scenario);
      }
      final holdout =
          (groups['B00_nearest']
                  as Map<String, dynamic>)['holdout_2027_jan_apr_sep']
              as Map<String, dynamic>;
      expect(holdout['samples'], 1200);
    } finally {
      directory.deleteSync(recursive: true);
    }
  });
}
