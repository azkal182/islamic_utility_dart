import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';

import 'reference_time_comparison.dart';
import 'f4_topocentric_candidate.dart';

/// Isolated event-angle sensitivity; not a complete production candidate.
void main(List<String> args) {
  if (args.length > 2 || (args.length == 2 && args[1] != '--topocentric')) {
    throw ArgumentError('Use [output.json [--topocentric]]');
  }
  final output = args.isEmpty
      ? 'build/reference/f4-parallax-jepara.json'
      : args.first;
  final topocentric = args.length == 2;
  final path =
      'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
  final bytes = File(path).readAsBytesSync();
  final data = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  const coordinates = Coordinates(-6.58879, 110.674333, elevation: 26);
  const mappings = <Prayer, String>{
    Prayer.imsak: 'imsak',
    Prayer.fajr: 'fajr',
    Prayer.sunrise: 'sunrise',
    Prayer.dhuha: 'duha',
    Prayer.dhuhr: 'dhuhr',
    Prayer.asr: 'asr',
    Prayer.maghrib: 'maghrib',
    Prayer.isha: 'isha',
  };
  final counts = <String, Map<String, int>>{
    for (final variant in [
      'baseline',
      topocentric ? 'topocentric_candidate' : 'mean_parallax',
    ])
      variant: {'samples': 0, 'mismatches': 0, 'date_mismatches': 0},
  };
  final differences = <String, int>{
    for (final entry in mappings.entries) entry.value: 0,
  };
  for (final raw in data['records'] as List<dynamic>) {
    final row = raw as Map<String, dynamic>;
    final parts = (row['date'] as String).split('-').map(int.parse).toList();
    final date = DateTime.utc(parts[0], parts[1], parts[2]);
    final times = PrayerTimes(
      date: date,
      coordinates: coordinates,
      calculationParameters: CalculationMethod.lfnu.parameters,
      precision: true,
      observerModel: SolarObserverModel.geocentricLegacy,
      isRamadanOn: (_) => row['is_ramadan'] as bool,
    );
    final solar = SolarTime(
      date,
      coordinates,
      observerModel: SolarObserverModel.geocentricLegacy,
    );
    final corrections = <Prayer, Duration>{};
    for (final item in <Prayer, ({double angle, bool after})>{
      Prayer.fajr: (angle: -20, after: false),
      Prayer.sunrise: (angle: solar.horizonAltitude, after: false),
      Prayer.dhuha: (angle: 4.5, after: false),
      Prayer.maghrib: (angle: solar.horizonAltitude, after: true),
      Prayer.isha: (angle: -18, after: true),
      if (topocentric)
        Prayer.asr: (angle: solar.afternoonAltitude(1), after: true),
    }.entries) {
      final event = times.eventForPrayer(item.key);
      if (event.source != PrayerEventSource.astronomical ||
          event.rawAstronomicalTime == null) {
        throw StateError(
          'Unexpected non-astronomical event ${row['date']} ${item.key}',
        );
      }
      final adjusted =
          item.value.angle +
          8.794 / 3600 * math.cos(item.value.angle * math.pi / 180);
      final candidate = topocentric
          ? solveTopocentric(
              solar,
              item.value.angle,
              afterTransit: item.value.after,
            )
          : null;
      final trial = topocentric
          ? candidate?.hour
          : solar.hourAngle(adjusted, item.value.after);
      if (trial == null || !trial.isFinite) {
        throw StateError('Missing trial crossing ${row['date']} ${item.key}');
      }
      corrections[item.key] = TimeComponents(trial)
          .utcDate(date.year, date.month, date.day)
          .difference(event.rawAstronomicalTime!);
    }
    corrections[Prayer.imsak] = corrections[Prayer.fajr]!;
    for (final item in mappings.entries) {
      final baseline = times.effectiveTimeForPrayer(item.key);
      final trial = baseline.add(corrections[item.key] ?? Duration.zero);
      if (roundPrayerTime(baseline, PrayerTimeRounding.nearestMinute) !=
          roundPrayerTime(trial, PrayerTimeRounding.nearestMinute)) {
        differences[item.value] = differences[item.value]! + 1;
      }
      for (final variant in counts.keys) {
        final displayed = roundPrayerTime(
          variant == 'baseline' ? baseline : trial,
          PrayerTimeRounding.nearestMinute,
        );
        final result = compareReferenceTime(
          actualUtc: displayed,
          sourceDate: date,
          sourceClock: row[item.value] as String,
          utcOffset: const Duration(hours: 7),
        );
        counts[variant]!['samples'] = counts[variant]!['samples']! + 1;
        if (!result.dateAndMinuteMatch) {
          counts[variant]!['mismatches'] = counts[variant]!['mismatches']! + 1;
        }
        if (result.dateMismatch) {
          counts[variant]!['date_mismatches'] =
              counts[variant]!['date_mismatches']! + 1;
        }
      }
    }
  }
  final report = {
    'fixture_sha256': sha256.convert(bytes).toString(),
    'assumptions': topocentric
        ? 'Diagnostic only: observer topocentric candidate applied to six solar events and dependent Imsak; Dhuhr unchanged; method and solver integration not complete.'
        : 'Diagnostic only: mean 1 AU parallax projected on event altitude, applied to five solar events and dependent Imsak; Dhuhr/Asr unchanged. This is not a complete topocentric engine.',
    'rounding':
        'nearest minute, as F3 B00; not an inferred NU publication policy',
    'counts': counts,
    'changed_display_by_event': differences,
  };
  final file = File(output)..parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  print(const JsonEncoder.withIndent('  ').convert(report));
}
