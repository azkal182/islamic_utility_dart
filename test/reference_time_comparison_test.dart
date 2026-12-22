import 'package:test/test.dart';

import '../scripts/reference_time_comparison.dart';

void main() {
  test('AUD-009 same clock on next day is a date mismatch', () {
    final result = compareReferenceTime(
      actualUtc: DateTime.utc(2026, 1, 2, 4),
      sourceDate: DateTime.utc(2026, 1, 1),
      sourceClock: '04:00',
      utcOffset: Duration.zero,
    );
    expect(result.clockOnlyErrorSeconds, 0);
    expect(result.signedErrorSeconds, 86400);
    expect(result.dateMismatch, isTrue);
    expect(result.clockMinuteMatch, isTrue);
    expect(result.dateAndMinuteMatch, isFalse);
  });

  test(
    'AUD-009 offset, fractional seconds and year rollover are preserved',
    () {
      final result = compareReferenceTime(
        actualUtc: DateTime.utc(2026, 12, 31, 17, 0, 0, 500),
        sourceDate: DateTime.utc(2027, 1, 1),
        sourceClock: '00:00',
        utcOffset: const Duration(hours: 7),
      );
      expect(result.signedErrorSeconds, 0.5);
      expect(result.dateMismatch, isFalse);
      expect(result.dateAndMinuteMatch, isTrue);
    },
  );

  test('AUD-009 rejects invalid source clock and non-UTC instant', () {
    expect(
      () => compareReferenceTime(
        actualUtc: DateTime.utc(2026),
        sourceDate: DateTime.utc(2026),
        sourceClock: '24:00',
        utcOffset: Duration.zero,
      ),
      throwsFormatException,
    );
    expect(
      () => compareReferenceTime(
        actualUtc: DateTime(2026),
        sourceDate: DateTime.utc(2026),
        sourceClock: '00:00',
        utcOffset: Duration.zero,
      ),
      throwsArgumentError,
    );
  });

  test('AUD-009 rounded midnight rollover remains a date mismatch', () {
    final result = compareReferenceTime(
      actualUtc: DateTime.utc(2027),
      sourceDate: DateTime.utc(2026, 12, 31),
      sourceClock: '23:59',
      utcOffset: Duration.zero,
    );
    expect(result.dateMismatch, isTrue);
    expect(result.signedErrorSeconds, 60);
    expect(result.clockOnlyErrorSeconds, 60);
  });
}
