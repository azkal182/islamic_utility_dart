import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/solar_time.dart';

import 'analyze_f6_nu_parity.dart' as f6;
import 'analyze_nu_regional.dart' as base;
import 'nu_benchmark_profile.dart';
import 'reference_time_comparison.dart';

void main() {
  const root = base.datasetDir;
  final bytes = File('$root/manifest.json').readAsBytesSync();
  final manifest = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final total = {
    for (final p in NuBenchmarkProfile.values) p.name: <String, base.Counts>{},
  };
  final allLocations = <String, Object?>{};
  for (final raw in manifest['locations'] as List<dynamic>) {
    final location = raw as Map<String, dynamic>;
    final data =
        jsonDecode(File('$root/${location['json']}').readAsStringSync())
            as Map<String, dynamic>;
    final records = (data['records'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final ramadan = {
      for (final r in records)
        base.dateOf(r['date'] as String): r['is_ramadan'] as bool,
    };
    final offset = base.offsetOf(location['utc_offset'] as String);
    final coord = Coordinates(
      (location['latitude'] as num).toDouble(),
      (location['longitude'] as num).toDouble(),
      elevation: (location['elevation_m'] as num).toDouble(),
    );
    CivilDayWindow window(DateTime d) => CivilDayWindow(
      start: d.subtract(offset),
      end: d.add(const Duration(days: 1)).subtract(offset),
    );
    final counts = {
      for (final p in NuBenchmarkProfile.values)
        p.name: <String, base.Counts>{},
    };
    for (final row in records) {
      final date = base.dateOf(row['date'] as String);
      final prayerTimes = PrayerTimes(
        date: date,
        coordinates: coord,
        calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
          method: CalculationMethod.other,
        ),
        precision: true,
        civilDayWindow: window,
        isRamadanOn: (d) => ramadan[d] ?? false,
      );
      final asr = f6.solveAsrVariant(SolarTime(date, coord), 'F5_decl_00utc');
      for (final event in base.eventKeys.entries) {
        final effective = prayerTimes.eventForPrayer(event.key).effectiveTime;
        for (final p in NuBenchmarkProfile.values) {
          final display = nuBenchmarkDisplay(
            prayer: event.key,
            effectiveUtc: effective,
            profile: p,
            midnightAsrUtc: asr,
          );
          final c = display == null
              ? null
              : compareReferenceTime(
                  actualUtc: display,
                  sourceDate: date,
                  sourceClock: row[event.value] as String,
                  utcOffset: offset,
                );
          for (final key in [
            'all',
            'event:${event.value}',
            if (row['is_ramadan'] == true) 'ramadan',
            if (row['is_ramadan'] == true && event.key == Prayer.maghrib)
              'ramadan_maghrib',
          ]) {
            counts[p.name]!.putIfAbsent(key, base.Counts.new).add(c);
            total[p.name]!.putIfAbsent(key, base.Counts.new).add(c);
          }
        }
      }
    }
    allLocations[location['slug'] as String] = {
      for (final p in counts.entries)
        p.key: {for (final c in p.value.entries) c.key: c.value.json()},
    };
  }
  final report = {
    'dataset_manifest_sha256': sha256.convert(bytes).toString(),
    'profile_script_sha256': sha256
        .convert(File('scripts/nu_benchmark_profile.dart').readAsBytesSync())
        .toString(),
    'evaluator_sha256': sha256
        .convert(
          File('scripts/evaluate_nu_profile_regional.dart').readAsBytesSync(),
        )
        .toString(),
    'limitations': [
      'Comparison profile only; no change to engine effective times.',
      'All datasets have been inspected; these results are not blind validation.',
      'Source dates assumed local occurrence dates.',
      '00 UTC Asr and empirical offsets are not verified NU rules.',
    ],
    'total': {
      for (final p in total.entries)
        p.key: {for (final c in p.value.entries) c.key: c.value.json()},
    },
    'locations': allLocations,
  };
  Directory('build/reference/nu-profile').createSync(recursive: true);
  File('build/reference/nu-profile/regional.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  for (final p in total.entries) {
    print('${p.key}: ${p.value['all']!.json()}');
  }
}
