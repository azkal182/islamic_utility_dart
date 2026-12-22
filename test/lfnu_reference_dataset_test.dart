import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

import '../scripts/reference_time_comparison.dart';

const _datasetPath = 'test/data/reference/lfnu/bangsri-2026.json';
const _events = <({Prayer prayer, String key})>[
  (prayer: Prayer.imsak, key: 'imsak'),
  (prayer: Prayer.fajr, key: 'fajr'),
  (prayer: Prayer.sunrise, key: 'sunrise'),
  (prayer: Prayer.dhuha, key: 'dhuha'),
  (prayer: Prayer.dhuhr, key: 'dhuhr'),
  (prayer: Prayer.asr, key: 'asr'),
  (prayer: Prayer.maghrib, key: 'maghrib'),
  (prayer: Prayer.isha, key: 'isha'),
];

void main() {
  group('LFNU Bangsri annual reference dataset', () {
    test('compares all 2026 events under the documented display policies', () {
      final dataset =
          jsonDecode(File(_datasetPath).readAsStringSync())
              as Map<String, dynamic>;
      final location = dataset['location'] as Map<String, dynamic>;
      final records = dataset['records'] as List<dynamic>;
      final coordinates = Coordinates(
        (location['latitude'] as num).toDouble(),
        (location['longitude'] as num).toDouble(),
        elevation: (location['elevation_m'] as num).toDouble(),
      );
      final mismatches = {for (final event in _events) event.key: 0};
      final signedDeltas = {for (final event in _events) event.key: <int>[]};

      expect(dataset['schema'], 'lfnu-prayer-schedule/v1');
      expect(records, hasLength(365));

      for (final rawRecord in records) {
        final record = rawRecord as Map<String, dynamic>;
        final dateParts = (record['date'] as String)
            .split('-')
            .map(int.parse)
            .toList();
        final date = DateTime.utc(dateParts[0], dateParts[1], dateParts[2]);
        final published = record['times_wib'] as Map<String, dynamic>;
        final schedule = PrayerTimes(
          date: date,
          coordinates: coordinates,
          // Keep the pre-compatibility historical fixture independently of
          // the new automatic LFNU preset.
          calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
            method: CalculationMethod.other,
          ),
          precision: true,
          observerModel: SolarObserverModel.geocentricLegacy,
          isRamadanOn: (_) => record['is_ramadan'] as bool,
        );

        for (final event in _events) {
          final exact = schedule.timeForPrayer(event.prayer);
          // The source PDFs are minute-only. The comparison keeps their
          // observed sunrise minute behavior; other events use round-up.
          final displayed = event.prayer == Prayer.sunrise
              ? roundPrayerTime(exact, PrayerTimeRounding.nearestMinute)
              : roundPrayerTime(exact, PrayerTimeRounding.upToMinute);
          final expectedClock = published[event.key] as String;
          final comparison = compareReferenceTime(
            actualUtc: displayed,
            sourceDate: date,
            sourceClock: expectedClock,
            utcOffset: const Duration(hours: 7),
          );
          signedDeltas[event.key]!.add(
            (comparison.signedErrorSeconds / 60).round(),
          );

          if (!comparison.dateAndMinuteMatch) {
            mismatches[event.key] = mismatches[event.key]! + 1;
          }
        }
      }

      expect(mismatches, {
        'imsak': 5,
        'fajr': 5,
        'sunrise': 0,
        'dhuha': 9,
        'dhuhr': 5,
        'asr': 30,
        'maghrib': 5,
        'isha': 5,
      });
      expect(signedDeltas['dhuha']!.reduce((a, b) => a > b ? a : b), 1);
      expect(signedDeltas['asr']!.reduce((a, b) => a < b ? a : b), -1);
      expect(signedDeltas['asr']!.reduce((a, b) => a > b ? a : b), 1);
      expect(signedDeltas['isha']!.reduce((a, b) => a < b ? a : b), 0);
      expect(signedDeltas['isha']!.reduce((a, b) => a > b ? a : b), 1);
    });
  });
}
