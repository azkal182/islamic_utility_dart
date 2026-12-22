import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/islamic_utility.dart';

void main() {
  final dataset =
      jsonDecode(
            File(
              'test/data/reference/lfnu/bangsri-2026.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final records = dataset['records'] as List<dynamic>;
  final events = <Prayer, String>{
    Prayer.imsak: 'imsak',
    Prayer.fajr: 'fajr',
    Prayer.sunrise: 'sunrise',
    Prayer.dhuha: 'dhuha',
    Prayer.dhuhr: 'dhuhr',
    Prayer.asr: 'asr',
    Prayer.maghrib: 'maghrib',
    Prayer.isha: 'isha',
  };
  final counts = <String, Map<String, int>>{
    for (final policy in ['mixed', 'up'])
      policy: {for (final key in events.values) key: 0},
  };
  for (final raw in records) {
    final row = raw as Map<String, dynamic>;
    final parts = (row['date'] as String).split('-').map(int.parse).toList();
    final date = DateTime.utc(parts[0], parts[1], parts[2]);
    final ramadan = row['is_ramadan'] as bool;
    final times = PrayerTimes(
      date: date,
      coordinates: const Coordinates(-6.5227777778, 110.76, elevation: 64),
      calculationParameters: CalculationMethod.lfnu.parameters,
      precision: true,
      isRamadanOn: (_) => ramadan,
    );
    for (final entry in events.entries) {
      final local = times
          .timeForPrayer(entry.key)
          .add(const Duration(hours: 7));
      final minute = DateTime.utc(
        local.year,
        local.month,
        local.day,
        local.hour,
        local.minute,
      );
      final fraction = local.difference(minute);
      for (final policy in counts.keys) {
        final roundUp = policy == 'up' || entry.key != Prayer.sunrise;
        final addMinute = roundUp
            ? fraction > Duration.zero
            : fraction >= const Duration(seconds: 30);
        final shown = addMinute
            ? minute.add(const Duration(minutes: 1))
            : minute;
        final label =
            '${shown.hour.toString().padLeft(2, '0')}:${shown.minute.toString().padLeft(2, '0')}';
        if (label != (row['times_wib'] as Map<String, dynamic>)[entry.value]) {
          counts[policy]![entry.value] = counts[policy]![entry.value]! + 1;
        }
      }
    }
  }
  print(jsonEncode({'days': records.length, 'mismatches': counts}));
}
