import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

void main() {
  test(
    'AUD-010 elevation cases match independent solar crossings at the same horizon threshold',
    () {
      final fixture =
          jsonDecode(
                File(
                  'test/data/reference/astronomy/f3-jpl-elevation-diagnostic.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final records = fixture['records'] as List<dynamic>;
      expect(records.length, 24);
      var maxError = 0.0;
      for (final raw in records) {
        final row = raw as Map<String, dynamic>;
        final parts = (row['date'] as String)
            .split('-')
            .map(int.parse)
            .toList();
        final date = DateTime.utc(parts[0], parts[1], parts[2]);
        final values = row['civil_window_utc'] as Map<String, dynamic>;
        DateTime read(String key) =>
            DateTime.parse(values[key] as String).toUtc();
        CivilDayWindow window(DateTime d) {
          if (d == date.subtract(const Duration(days: 1))) {
            return CivilDayWindow(
              start: read('previous_start'),
              end: read('start'),
            );
          }
          if (d == date) {
            return CivilDayWindow(start: read('start'), end: read('end'));
          }
          if (d == date.add(const Duration(days: 1))) {
            return CivilDayWindow(start: read('end'), end: read('next_end'));
          }
          throw StateError('Missing window $d');
        }

        final schedule = PrayerTimes(
          date: date,
          coordinates: Coordinates(
            (row['latitude'] as num).toDouble(),
            (row['longitude'] as num).toDouble(),
            elevation: (row['elevation_m'] as num).toDouble(),
          ),
          calculationParameters: CalculationMethod.other.parameters.copyWith(
            fajrAngle: 18,
            ishaAngle: 17,
          ),
          precision: true,
          civilDayWindow: window,
        );
        final expected = row['events_utc'] as Map<String, dynamic>;
        for (final entry in {
          'transit': Prayer.dhuhr,
          'sunrise': Prayer.sunrise,
          'sunset': Prayer.maghrib,
        }.entries) {
          final actual = schedule
              .eventForPrayer(entry.value)
              .rawAstronomicalTime;
          final reference = expected[entry.key] as String?;
          expect(
            actual,
            isNotNull,
            reason:
                '${row['location']} ${row['date']} ${row['elevation_m']} ${entry.key}',
          );
          expect(reference, isNotNull);
          final error =
              actual!
                  .difference(DateTime.parse(reference!).toUtc())
                  .inMicroseconds
                  .abs() /
              1e6;
          if (error > maxError) maxError = error;
          expect(
            error,
            lessThanOrEqualTo(entry.key == 'transit' ? 5 : 30),
            reason:
                '${row['location']} ${row['date']} ${row['elevation_m']} ${entry.key}',
          );
        }
      }
      print(
        'AUD-010 elevation diagnostic: 24 records, maximum absolute error ${maxError.toStringAsFixed(3)}s',
      );
    },
  );
}
