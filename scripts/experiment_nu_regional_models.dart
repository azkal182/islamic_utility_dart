import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';

import 'analyze_f6_nu_parity.dart' as f6;
import 'analyze_nu_regional.dart' as regional;
import 'reference_time_comparison.dart';

const train = {'kota-sabang', 'kota-pontianak', 'kab-tegal', 'kab-wonosobo'};
const modes = [
  'baseline_mixed',
  'fixed_display_horizon',
  'asar_utc_midnight',
  'fixed_and_asar_utc_midnight',
];

void main() {
  const dir = regional.datasetDir;
  final manifestBytes = File('$dir/manifest.json').readAsBytesSync();
  final manifest =
      jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
  final counts = {for (final mode in modes) mode: <String, regional.Counts>{}};
  final asrRows = <String>['location,date,asr_utc_midnight'];
  void record(String mode, String key, ReferenceTimeComparison? result) =>
      counts[mode]!.putIfAbsent(key, regional.Counts.new).add(result);
  for (final rawLoc in manifest['locations'] as List<dynamic>) {
    final loc = rawLoc as Map<String, dynamic>;
    final data =
        jsonDecode(File('$dir/${loc['json']}').readAsStringSync())
            as Map<String, dynamic>;
    final metadata = data['metadata'] as Map<String, dynamic>;
    final params = metadata['parameters'] as Map<String, dynamic>;
    final horizon = (params['sunrise_sunset_solar_altitude_display_deg'] as num)
        .toDouble();
    final records = (data['records'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final ramadan = {
      for (final r in records)
        regional.dateOf(r['date'] as String): r['is_ramadan'] as bool,
    };
    final offset = regional.offsetOf(loc['utc_offset'] as String);
    final coords = Coordinates(
      (loc['latitude'] as num).toDouble(),
      (loc['longitude'] as num).toDouble(),
      elevation: (loc['elevation_m'] as num).toDouble(),
    );
    CivilDayWindow window(DateTime d) => CivilDayWindow(
      start: d.subtract(offset),
      end: d.add(const Duration(days: 1)).subtract(offset),
    );
    for (final row in records) {
      final date = regional.dateOf(row['date'] as String);
      final schedule = PrayerTimes(
        date: date,
        coordinates: coords,
        calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
          method: CalculationMethod.other,
        ),
        precision: true,
        civilDayWindow: window,
        isRamadanOn: (d) => ramadan[d] ?? false,
      );
      final solar = SolarTime(date, coords);
      DateTime? crossing(double angle, bool after) {
        final hour = solar.hourAngle(angle, after);
        return hour.isFinite
            ? TimeComponents(hour).utcDate(date.year, date.month, date.day)
            : null;
      }

      final fixedSunrise = crossing(horizon, false);
      final rawSunset = crossing(horizon, true);
      final fixedSunset = rawSunset?.add(
        Duration(minutes: row['is_ramadan'] == true ? 1 : 0),
      );
      final alternativeAsr = f6.solveAsrVariant(solar, 'F5_decl_00utc');
      asrRows.add(
        '${loc['slug']},${row['date']},${alternativeAsr?.toIso8601String() ?? ''}',
      );
      for (final event in regional.eventKeys.entries) {
        final baseline = schedule.eventForPrayer(event.key).effectiveTime;
        for (final mode in modes) {
          final fixed =
              mode == 'fixed_display_horizon' ||
              mode == 'fixed_and_asar_utc_midnight';
          final altAsr =
              mode == 'asar_utc_midnight' ||
              mode == 'fixed_and_asar_utc_midnight';
          DateTime? value = baseline;
          if (fixed && event.key == Prayer.sunrise) value = fixedSunrise;
          if (fixed && event.key == Prayer.maghrib) value = fixedSunset;
          if (altAsr && event.key == Prayer.asr) value = alternativeAsr;
          final rounded = value == null
              ? null
              : roundPrayerTime(
                  value,
                  event.key == Prayer.sunrise
                      ? PrayerTimeRounding.nearestMinute
                      : PrayerTimeRounding.upToMinute,
                );
          final result = rounded == null
              ? null
              : compareReferenceTime(
                  actualUtc: rounded,
                  sourceDate: date,
                  sourceClock: row[event.value] as String,
                  utcOffset: offset,
                );
          for (final key in [
            'all',
            'event:${event.value}',
            'location:${loc['slug']}',
            train.contains(loc['slug'])
                ? 'partition:explore'
                : 'partition:validation',
          ]) {
            record(mode, key, result);
          }
        }
      }
    }
  }
  final report = {
    'dataset_manifest_sha256': sha256.convert(manifestBytes).toString(),
    'script_sha256': sha256
        .convert(
          File('scripts/experiment_nu_regional_models.dart').readAsBytesSync(),
        )
        .toString(),
    'f6_helper_sha256': sha256
        .convert(File('scripts/analyze_f6_nu_parity.dart').readAsBytesSync())
        .toString(),
    'limitations': [
      'Exploratory method alternatives; not proof of NU internal method.',
      'Split designated after baseline review, not a blind holdout.',
      'Fixed horizon uses displayed rounded angle with no additional elevation correction.',
      'Asr midnight-UTC variant uses a different event definition and previously diverged from the JPL Asr oracle.',
    ],
    'scenarios': {
      for (final mode in modes)
        mode: {
          for (final entry in counts[mode]!.entries)
            entry.key: entry.value.json(),
        },
    },
  };
  const out = 'build/reference/nu-regional/model_experiments.json';
  File(out).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  File(
    'build/reference/nu-regional/asr_utc_midnight.csv',
  ).writeAsStringSync('${asrRows.join('\n')}\n');
  for (final mode in modes) {
    print('$mode ${counts[mode]!['all']!.json()}');
  }
}
