import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

void main() {
  test('AUD-001 transit matches independent DE421/IANA civil-day oracle', () {
    final fixture =
        jsonDecode(
              File(
                'test/data/reference/astronomy/f1-civil-transits.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final records = fixture['records'] as List<dynamic>;
    expect(records.length, 72);
    var maximumMilliseconds = 0;
    for (final raw in records) {
      final row = raw as Map<String, dynamic>;
      final parts = (row['date'] as String).split('-').map(int.parse).toList();
      final date = DateTime.utc(parts[0], parts[1], parts[2]);
      final start = DateTime.parse(row['start_utc'] as String).toUtc();
      final end = DateTime.parse(row['end_utc'] as String).toUtc();
      CivilDayWindow window(DateTime day) {
        if (day == date) return CivilDayWindow(start: start, end: end);
        if (day == date.subtract(const Duration(days: 1))) {
          return CivilDayWindow(
            start: DateTime.parse(row['previous_start_utc'] as String).toUtc(),
            end: start,
          );
        }
        if (day == date.add(const Duration(days: 1))) {
          return CivilDayWindow(
            start: end,
            end: DateTime.parse(row['next_end_utc'] as String).toUtc(),
          );
        }
        throw StateError('Unexpected civil date $day');
      }

      final times = PrayerTimes(
        date: date,
        coordinates: Coordinates(
          (row['latitude'] as num).toDouble(),
          (row['longitude'] as num).toDouble(),
        ),
        calculationParameters: CalculationMethod.other.parameters.copyWith(
          fajrAngle: 18,
          ishaAngle: 17,
        ),
        civilDayWindow: window,
        precision: true,
      );
      final reference = DateTime.parse(row['transit_utc'] as String).toUtc();
      final delta = times.dhuhr.difference(reference).inMilliseconds.abs();
      if (delta > maximumMilliseconds) maximumMilliseconds = delta;
      expect(
        delta,
        lessThanOrEqualTo(5000),
        reason:
            '${row['location']} ${row['date']}: ${times.dhuhr} vs $reference',
      );
    }
    print(
      'AUD-001: ${records.length} transits; maximum absolute delta ${maximumMilliseconds}ms',
    );
  });
}
