import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/solar_time.dart';

import 'analyze_f6_nu_parity.dart' as f6;
import 'analyze_nu_regional.dart' show Counts;
import 'nu_benchmark_profile.dart';
import 'reference_time_comparison.dart';

void main() {
  final results = <String, Object?>{};
  final details = <String>[
    'location,date,event,profile,source,effective_utc,profile_display_utc,error_minutes,date_mismatch',
  ];
  for (final name in ['jepara', 'bangsri']) {
    final dataset = f6.loadDataset(name);
    final ramadan = {for (final row in dataset.rows) row.date: row.isRamadan};
    final counts = {
      for (final profile in NuBenchmarkProfile.values)
        profile.name: <String, Counts>{},
    };
    for (final row in dataset.rows) {
      final schedule = PrayerTimes(
        date: row.date,
        coordinates: dataset.coordinates,
        calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
          method: CalculationMethod.other,
        ),
        precision: true,
        civilDayWindow: f6.jakartaWindow,
        isRamadanOn: (d) => ramadan[d] ?? false,
      );
      final solar = SolarTime(row.date, dataset.coordinates);
      final alternativeAsr = f6.solveAsrVariant(solar, 'F5_decl_00utc');
      for (final prayer in f6.eventOrder) {
        final event = schedule.eventForPrayer(prayer);
        final key = f6.jeparaKey(prayer);
        for (final profile in NuBenchmarkProfile.values) {
          final value = nuBenchmarkDisplay(
            prayer: prayer,
            effectiveUtc: event.effectiveTime,
            profile: profile,
            midnightAsrUtc: alternativeAsr,
          );
          final comparison = value == null
              ? null
              : compareReferenceTime(
                  actualUtc: value,
                  sourceDate: row.date,
                  sourceClock: row.clocks[prayer]!,
                  utcOffset: const Duration(hours: 7),
                );
          for (final group in [
            'all',
            'event:$key',
            if (row.isRamadan) 'ramadan',
            if (row.isRamadan && prayer == Prayer.maghrib) 'ramadan_maghrib',
          ]) {
            counts[profile.name]!
                .putIfAbsent(group, Counts.new)
                .add(comparison);
          }
          details.add(
            '$name,${row.dateStr},$key,${profile.name},${row.clocks[prayer]},${event.effectiveTime?.toIso8601String() ?? ''},${value?.toIso8601String() ?? ''},${comparison == null ? '' : comparison.signedErrorSeconds / 60},${comparison?.dateMismatch ?? ''}',
          );
        }
      }
    }
    results[name] = {
      'days': dataset.rows.length,
      'profiles': {
        for (final p in counts.entries)
          p.key: {
            for (final group in p.value.entries) group.key: group.value.json(),
          },
      },
    };
  }
  final report = {
    'profile_script_sha256': sha256
        .convert(File('scripts/nu_benchmark_profile.dart').readAsBytesSync())
        .toString(),
    'evaluator_script_sha256': sha256
        .convert(
          File(
            'scripts/evaluate_nu_profile_jepara_bangsri.dart',
          ).readAsBytesSync(),
        )
        .toString(),
    'sources': {
      for (final p in [f6.jeparaPath, f6.bangsriPath])
        p: sha256.convert(File(p).readAsBytesSync()).toString(),
    },
    'limitations': [
      'No production schedule modified; this profile is for benchmark only.',
      'These datasets were analyzed previously and are not unseen holdouts.',
      'Source dates assumed to be local occurrence dates.',
      'Midnight Asr and empirical offsets are unverified NU methodology.',
    ],
    'locations': results,
  };
  const output = 'build/reference/nu-profile';
  Directory(output).createSync(recursive: true);
  File('$output/jepara_bangsri.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  File('$output/details.csv').writeAsStringSync('${details.join('\n')}\n');
  print(const JsonEncoder.withIndent('  ').convert(report));
}
