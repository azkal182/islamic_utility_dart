import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';

import 'reference_time_comparison.dart';

const datasetPath =
    'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
const events = <Prayer, String>{
  Prayer.imsak: 'imsak',
  Prayer.fajr: 'fajr',
  Prayer.sunrise: 'sunrise',
  Prayer.dhuha: 'duha',
  Prayer.dhuhr: 'dhuhr',
  Prayer.asr: 'asr',
  Prayer.maghrib: 'maghrib',
  Prayer.isha: 'isha',
};
const obligatory = {
  Prayer.fajr,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
};

class Observation {
  Observation(
    this.event,
    this.month,
    this.ramadan,
    this.holdout,
    this.errorMinutes,
    this.dateMismatch,
  );
  final Prayer event;
  final String month;
  final bool ramadan;
  final bool holdout;
  final double? errorMinutes;
  final bool? dateMismatch;
}

String csv(String value) => '"${value.replaceAll('"', '""')}"';

Map<String, Object?> summarize(List<Observation> values) {
  final valid = values.where((x) => x.errorMinutes != null).toList();
  final unavailable = values.length - valid.length;
  if (valid.isEmpty) return {'samples': 0, 'unavailable': unavailable};
  final errors = valid.map((x) => x.errorMinutes!).toList();
  final absolute = errors.map((x) => x.abs()).toList()..sort();
  double percentile(double p) => absolute[(absolute.length * p).ceil() - 1];
  return {
    'samples': valid.length,
    'unavailable': unavailable,
    'signed_bias_minutes': errors.reduce((a, b) => a + b) / errors.length,
    'mae_minutes': absolute.reduce((a, b) => a + b) / absolute.length,
    'rmse_minutes': math.sqrt(
      errors.map((x) => x * x).reduce((a, b) => a + b) / errors.length,
    ),
    'p50_abs_minutes': percentile(.50),
    'p95_abs_minutes': percentile(.95),
    'p99_abs_minutes': percentile(.99),
    'max_abs_minutes': absolute.last,
    'exact': errors.where((x) => x == 0).length,
    'within_1_minute': absolute.where((x) => x <= 1).length,
    'within_2_minutes': absolute.where((x) => x <= 2).length,
    'early': errors.where((x) => x < 0).length,
    'late': errors.where((x) => x > 0).length,
    'date_mismatches_assuming_same_day': valid
        .where((x) => x.dateMismatch == true)
        .length,
    'source_date_assumptions': valid.length,
  };
}

void main(List<String> args) {
  var out = 'build/reference/lfnu/jepara';
  if (args.isNotEmpty) {
    if (args.length != 2 || args.first != '--output-dir') {
      throw ArgumentError('Use --output-dir <directory>');
    }
    out = args[1];
  }
  Directory(out).createSync(recursive: true);
  final file = File(datasetPath);
  final bytes = file.readAsBytesSync();
  final dataset = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final metadata = dataset['metadata'] as Map<String, dynamic>;
  final location = metadata['coordinates'] as Map<String, dynamic>;
  final records = dataset['records'] as List<dynamic>;
  if (records.length != metadata['days']) {
    throw StateError('Dataset day count differs from metadata.');
  }
  final coordinates = Coordinates(
    (location['latitude'] as num).toDouble(),
    (location['longitude'] as num).toDouble(),
    elevation: (metadata['elevation_m'] as num).toDouble(),
  );
  DateTime dateLabel(String value) {
    final p = value.split('-').map(int.parse).toList();
    return DateTime.utc(p[0], p[1], p[2]);
  }

  CivilDayWindow jakartaWindow(DateTime date) => CivilDayWindow(
    start: date.subtract(const Duration(hours: 7)),
    end: date.add(const Duration(hours: 17)),
  );

  final ramadanDays = <DateTime, bool>{
    for (final raw in records)
      dateLabel((raw as Map<String, dynamic>)['date'] as String):
          raw['is_ramadan'] as bool,
  };
  final observations = <String, List<Observation>>{
    for (final scenario in ['B00_nearest', 'diagnostic_mixed', 'diagnostic_up'])
      scenario: [],
  };
  final csvRows = <String>[
    'scenario,date,event,ramadan,holdout,source_clock,raw_utc,effective_utc,display_utc,source,reason,error_minutes,date_mismatch',
  ];
  final stopwatch = Stopwatch()..start();
  for (final raw in records) {
    final record = raw as Map<String, dynamic>;
    final date = dateLabel(record['date'] as String);
    final isRamadan = record['is_ramadan'] as bool;
    final isHoldout = date.year == 2027 && (date.month <= 4 || date.month == 9);
    final schedule = PrayerTimes(
      date: date,
      coordinates: coordinates,
      calculationParameters: CalculationMethod.lfnu.parameters,
      precision: true,
      isRamadanOn: (d) => ramadanDays[d] ?? false,
      civilDayWindow: jakartaWindow,
    );
    for (final entry in events.entries) {
      final event = schedule.eventForPrayer(entry.key);
      for (final scenario in observations.keys) {
        if (event.effectiveTime == null) {
          observations[scenario]!.add(
            Observation(
              entry.key,
              '${date.year}-${date.month.toString().padLeft(2, '0')}',
              isRamadan,
              isHoldout,
              null,
              null,
            ),
          );
          csvRows.add(
            [
              scenario,
              record['date'],
              entry.value,
              '$isRamadan',
              '$isHoldout',
              record[entry.value],
              '',
              '',
              '',
              event.source.name,
              event.fallbackReason?.name ?? '',
              '',
              '',
            ].map((x) => csv(x.toString())).join(','),
          );
          continue;
        }
        final policy =
            scenario == 'B00_nearest' ||
                (scenario == 'diagnostic_mixed' && entry.key == Prayer.sunrise)
            ? PrayerTimeRounding.nearestMinute
            : PrayerTimeRounding.upToMinute;
        final displayed = roundPrayerTime(event.effectiveTime!, policy);
        final comparison = compareReferenceTime(
          actualUtc: displayed,
          sourceDate: date,
          sourceClock: record[entry.value] as String,
          utcOffset: const Duration(hours: 7),
        );
        final minutes = comparison.signedErrorSeconds / 60;
        observations[scenario]!.add(
          Observation(
            entry.key,
            '${date.year}-${date.month.toString().padLeft(2, '0')}',
            isRamadan,
            isHoldout,
            minutes,
            comparison.dateMismatch,
          ),
        );
        csvRows.add(
          [
            scenario,
            record['date'],
            entry.value,
            '$isRamadan',
            '$isHoldout',
            record[entry.value],
            event.rawAstronomicalTime?.toIso8601String() ?? '',
            event.effectiveTime!.toIso8601String(),
            displayed.toIso8601String(),
            event.source.name,
            event.fallbackReason?.name ?? '',
            '$minutes',
            '${comparison.dateMismatch}',
          ].map((x) => csv(x.toString())).join(','),
        );
      }
    }
  }
  stopwatch.stop();
  final result = <String, Object?>{};
  for (final scenario in observations.keys) {
    final all = observations[scenario]!;
    final groups = <String, Map<String, Object?>>{
      'all': summarize(all),
      'five_obligatory': summarize(
        all.where((x) => obligatory.contains(x.event)).toList(),
      ),
      'seven_without_imsak': summarize(
        all.where((x) => x.event != Prayer.imsak).toList(),
      ),
      'ramadan': summarize(all.where((x) => x.ramadan).toList()),
      'non_ramadan': summarize(all.where((x) => !x.ramadan).toList()),
      'holdout_2027_jan_apr_sep': summarize(
        all.where((x) => x.holdout).toList(),
      ),
      'diagnostic_remainder': summarize(all.where((x) => !x.holdout).toList()),
      for (final event in events.keys)
        'event_${events[event]}': summarize(
          all.where((x) => x.event == event).toList(),
        ),
      for (final month in all.map((x) => x.month).toSet())
        'month_$month': summarize(all.where((x) => x.month == month).toList()),
    };
    result[scenario] = groups;
  }
  final codeFiles =
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final engineBytes = BytesBuilder();
  for (final source in codeFiles) {
    engineBytes.add(utf8.encode('${source.path.replaceAll('\\', '/')}\n'));
    engineBytes.add(source.readAsBytesSync());
  }
  final git = Process.runSync('git', ['rev-parse', 'HEAD']);
  final report = {
    'dataset': datasetPath,
    'dataset_sha256': sha256.convert(bytes).toString(),
    'analyzer_sha256': sha256
        .convert(File(Platform.script.toFilePath()).readAsBytesSync())
        .toString(),
    'baseline_git_head': git.exitCode == 0
        ? (git.stdout as String).trim()
        : 'unavailable',
    'engine_source_sha256': sha256.convert(engineBytes.takeBytes()).toString(),
    'location': metadata['location'],
    'coordinates': location,
    'elevation_m': metadata['elevation_m'],
    'timezone': metadata['timezone'],
    'utc_offset': metadata['utc_offset'],
    'source_precision': 'minute',
    'source_occurrence_date':
        'assumed equal to schedule date; rollover not independently specified',
    'ramadan': 'dataset flags; future dates provisional',
    'method':
        'CalculationMethod.lfnu; dynamic horizon; empirical compatibility corrections',
    'horizon_degrees_computed':
        -(50 + 1.76 * math.sqrt((metadata['elevation_m'] as num).toDouble())) /
        60,
    'fixed_effective_horizon_override': 'unsupported by public API; not used',
    'holdout_definition':
        '2027 January-April and September; historical split, no longer blind',
    'rounding': {
      'B00_nearest': 'nearest-minute diagnostic, not the LFNU default',
      'diagnostic_mixed': 'nearest sunrise, round up others; diagnostic only',
      'diagnostic_up': 'round up all events; diagnostic only',
    },
    'runtime_ms': stopwatch.elapsedMilliseconds,
    'groups': result,
  };
  File(
    '$out/benchmark_results.csv',
  ).writeAsStringSync('${csvRows.join('\n')}\n');
  File('$out/accuracy_report.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  final md = StringBuffer('# NU Online Jepara comparison\n\n')
    ..writeln('- Dataset SHA-256: `${report['dataset_sha256']}`')
    ..writeln('- Engine source SHA-256: `${report['engine_source_sha256']}`')
    ..writeln(
      '- ${records.length} days; eight source events per day; UTC+07:00; method LFNU, dynamic horizon.',
    )
    ..writeln(
      '- Source date is assumed to be the local occurrence date; rollover and source rounding are not independently specified.',
    )
    ..writeln(
      '- Source values are published computed schedules, not independent astronomical observations.',
    )
    ..writeln(
      '- Historical split: January–April and September 2027. Results have been inspected and are not a blind holdout; LFNU uses empirical compatibility calibration.',
    )
    ..writeln()
    ..writeln(
      '| Scenario | Samples | Unavailable | Date mismatch | Exact | MAE (min) | P95 (min) | Max (min) |',
    )
    ..writeln('|---|---:|---:|---:|---:|---:|---:|---:|');
  for (final entry in result.entries) {
    final groups = entry.value as Map<String, Map<String, Object?>>;
    final s = groups['all']!;
    String fmt(String key) => (s[key] as num?)?.toStringAsFixed(3) ?? 'n/a';
    md.writeln(
      '| ${entry.key} | ${s['samples']} | ${s['unavailable']} | ${s['date_mismatches_assuming_same_day'] ?? 'n/a'} | ${s['exact'] ?? 'n/a'} | ${fmt('mae_minutes')} | ${fmt('p95_abs_minutes')} | ${fmt('max_abs_minutes')} |',
    );
  }
  File('$out/BENCHMARK_REPORT.md').writeAsStringSync(md.toString());
  print(md);
}
