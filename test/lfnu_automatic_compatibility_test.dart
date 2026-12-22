import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

import '../scripts/analyze_f6_nu_parity.dart' as historical;
import '../scripts/analyze_nu_regional.dart' as regional;
import '../scripts/reference_time_comparison.dart';

void main() {
  test('LFNU automatically matches the tested ten-location baseline', () {
    final manifest =
        jsonDecode(
              File('${regional.datasetDir}/manifest.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    final expected = {
      'kota-sabang': 27,
      'kota-pontianak': 29,
      'kab-tegal': 26,
      'kab-wonosobo': 28,
      'kota-makassar': 38,
      'kota-kupang': 33,
      'kota-jayapura': 37,
      'kab-jayawijaya': 37,
    };
    for (final raw in manifest['locations'] as List<dynamic>) {
      final loc = raw as Map<String, dynamic>;
      final dataset =
          jsonDecode(
                File(
                  '${regional.datasetDir}/${loc['json']}',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final rows = (dataset['records'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final flags = {
        for (final row in rows)
          regional.dateOf(row['date'] as String): row['is_ramadan'] as bool,
      };
      final offset = regional.offsetOf(loc['utc_offset'] as String);
      CivilDayWindow window(DateTime day) => CivilDayWindow(
        start: day.subtract(offset),
        end: day.add(const Duration(days: 1)).subtract(offset),
      );
      var mismatches = 0;
      var automaticMismatches = 0;
      for (final row in rows) {
        final date = regional.dateOf(row['date'] as String);
        final schedule = PrayerTimes(
          date: date,
          coordinates: Coordinates(
            (loc['latitude'] as num).toDouble(),
            (loc['longitude'] as num).toDouble(),
            elevation: (loc['elevation_m'] as num).toDouble(),
          ),
          calculationParameters: CalculationMethod.lfnu.parameters,
          civilDayWindow: window,
          isRamadanOn: (day) => flags[day] ?? false,
        );
        final automatic = PrayerTimes(
          date: date,
          coordinates: Coordinates(
            (loc['latitude'] as num).toDouble(),
            (loc['longitude'] as num).toDouble(),
            elevation: (loc['elevation_m'] as num).toDouble(),
          ),
          calculationParameters: CalculationMethod.lfnu.parameters,
        );
        for (final event in regional.eventKeys.entries) {
          final comparison = compareReferenceTime(
            actualUtc: schedule.timeForPrayer(event.key),
            sourceDate: date,
            sourceClock: row[event.value] as String,
            utcOffset: offset,
          );
          expect(
            comparison.dateMismatch,
            isFalse,
            reason: '${loc['slug']} ${row['date']} ${event.value}',
          );
          expect(comparison.signedErrorSeconds.abs(), lessThanOrEqualTo(60));
          if (!comparison.dateAndMinuteMatch) mismatches++;
          final automaticComparison = compareReferenceTime(
            actualUtc: automatic.timeForPrayer(event.key),
            sourceDate: date,
            sourceClock: row[event.value] as String,
            utcOffset: offset,
          );
          expect(automaticComparison.dateMismatch, isFalse);
          expect(
            automaticComparison.signedErrorSeconds.abs(),
            lessThanOrEqualTo(60),
          );
          if (!automaticComparison.dateAndMinuteMatch) automaticMismatches++;
        }
      }
      expect(mismatches, expected[loc['slug']], reason: '${loc['slug']}');
      expect(
        automaticMismatches,
        expected[loc['slug']],
        reason: '${loc['slug']} automatic',
      );
    }
    for (final name in ['jepara', 'bangsri']) {
      final dataset = historical.loadDataset(name);
      final flags = {for (final row in dataset.rows) row.date: row.isRamadan};
      var mismatches = 0;
      var automaticMismatches = 0;
      for (final row in dataset.rows) {
        final schedule = PrayerTimes(
          date: row.date,
          coordinates: dataset.coordinates,
          calculationParameters: CalculationMethod.lfnu.parameters,
          civilDayWindow: historical.jakartaWindow,
          isRamadanOn: (day) => flags[day] ?? false,
        );
        final automatic = PrayerTimes(
          date: row.date,
          coordinates: dataset.coordinates,
          calculationParameters: CalculationMethod.lfnu.parameters,
        );
        for (final prayer in historical.eventOrder) {
          final c = compareReferenceTime(
            actualUtc: schedule.timeForPrayer(prayer),
            sourceDate: row.date,
            sourceClock: row.clocks[prayer]!,
            utcOffset: const Duration(hours: 7),
          );
          expect(c.dateMismatch, isFalse);
          expect(c.signedErrorSeconds.abs(), lessThanOrEqualTo(60));
          if (!c.dateAndMinuteMatch) mismatches++;
          final auto = compareReferenceTime(
            actualUtc: automatic.timeForPrayer(prayer),
            sourceDate: row.date,
            sourceClock: row.clocks[prayer]!,
            utcOffset: const Duration(hours: 7),
          );
          expect(auto.dateMismatch, isFalse);
          expect(auto.signedErrorSeconds.abs(), lessThanOrEqualTo(60));
          if (!auto.dateAndMinuteMatch) automaticMismatches++;
        }
      }
      expect(mismatches, name == 'jepara' ? 43 : 28, reason: name);
      expect(
        automaticMismatches,
        name == 'jepara' ? 43 : 30,
        reason: '$name automatic',
      );
    }
  });

  test('current and next use displayed LFNU Asr boundary on adjacent days', () {
    final day = DateTime.utc(2027, 3, 15);
    CivilDayWindow window(DateTime d) => CivilDayWindow(
      start: d.subtract(const Duration(hours: 7)),
      end: d.add(const Duration(hours: 17)),
    );
    PrayerTimes schedule(DateTime date) => PrayerTimes(
      date: date,
      coordinates: const Coordinates(-6.58879, 110.674333, elevation: 26),
      calculationParameters: CalculationMethod.lfnu.parameters,
      civilDayWindow: window,
      boundary: PrayerTimeBoundary.display,
    );
    final first = schedule(day);
    final tomorrow = schedule(day.add(const Duration(days: 1)));
    final boundary = tomorrow.asr;
    expect(
      first.currentPrayer(
        date: boundary.subtract(const Duration(microseconds: 1)),
      ),
      Prayer.dhuhr,
    );
    expect(first.currentPrayer(date: boundary), Prayer.asr);
    expect(
      first.nextPrayer(
        date: boundary.subtract(const Duration(microseconds: 1)),
      ),
      Prayer.asr,
    );
    expect(tomorrow.imsak, tomorrow.fajr.subtract(const Duration(minutes: 10)));
  });

  test(
    'automatic Ramadan uses local Hijri estimate and explicit callback wins',
    () {
      final calendar = HijriCalendar();
      final start = DateTime.utc(2027, 1, 1);
      final day = List.generate(
        365,
        (i) => start.add(Duration(days: i)),
      ).firstWhere((date) => calendar.fromGregorian(date).month == 9);
      PrayerTimes make({bool Function(DateTime)? override}) => PrayerTimes(
        date: day,
        coordinates: const Coordinates(-6.2, 106.8),
        calculationParameters: CalculationMethod.lfnu.parameters,
        precision: true,
        isRamadanOn: override,
      );
      expect(
        make().maghrib,
        make(override: (_) => false).maghrib.add(const Duration(minutes: 1)),
      );
      expect(make().maghrib, make(override: (_) => true).maghrib);
    },
  );
}
