import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';

import 'reference_time_comparison.dart';

const datasetDir = 'test/data/reference/lfnu/indonesia-regional-2026-2027';
const eventKeys = <Prayer, String>{
  Prayer.imsak: 'imsak',
  Prayer.fajr: 'fajr',
  Prayer.sunrise: 'sunrise',
  Prayer.dhuha: 'duha',
  Prayer.dhuhr: 'dhuhr',
  Prayer.asr: 'asr',
  Prayer.maghrib: 'maghrib',
  Prayer.isha: 'isha',
};

class Counts {
  int total = 0, exact = 0, early = 0, late = 0, missing = 0, dateMismatch = 0;
  double sumAbs = 0, maxAbs = 0;
  void add(ReferenceTimeComparison? c) {
    total++;
    if (c == null) {
      missing++;
      return;
    }
    final minutes = c.signedErrorSeconds / 60;
    sumAbs += minutes.abs();
    if (minutes.abs() > maxAbs) maxAbs = minutes.abs();
    if (c.dateMismatch) dateMismatch++;
    if (minutes == 0) {
      exact++;
    } else if (minutes < 0) {
      early++;
    } else {
      late++;
    }
  }

  Map<String, Object?> json() => {
    'total': total,
    'exact': exact,
    'different': early + late,
    'early': early,
    'late': late,
    'unavailable': missing,
    'date_mismatches_assuming_same_day': dateMismatch,
    'mae_minutes': total == missing ? null : sumAbs / (total - missing),
    'max_abs_minutes': total == missing ? null : maxAbs,
  };
}

DateTime dateOf(String value) {
  final p = value.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

Duration offsetOf(String value) {
  final match = RegExp(r'^([+-])(\d\d):(\d\d)$').firstMatch(value);
  if (match == null) throw FormatException('Invalid offset: $value');
  final minutes = int.parse(match[2]!) * 60 + int.parse(match[3]!);
  return Duration(minutes: match[1] == '-' ? -minutes : minutes);
}

void main(List<String> args) {
  final out = args.isEmpty ? 'build/reference/nu-regional' : args.single;
  Directory(out).createSync(recursive: true);
  final manifestBytes = File('$datasetDir/manifest.json').readAsBytesSync();
  final manifest =
      jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
  final output = <String, Object?>{};
  final global = {
    for (final mode in ['up', 'mixed', 'nearest']) mode: Counts(),
  };
  final rows = <String>[
    'location,date,event,ramadan,scenario,source,effective_utc,display_utc,error_minutes,date_mismatch',
  ];
  for (final locValue in manifest['locations'] as List<dynamic>) {
    final loc = locValue as Map<String, dynamic>;
    final data =
        jsonDecode(File('$datasetDir/${loc['json']}').readAsStringSync())
            as Map<String, dynamic>;
    final records = (data['records'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final ramadan = {
      for (final row in records)
        dateOf(row['date'] as String): row['is_ramadan'] as bool,
    };
    final offset = offsetOf(loc['utc_offset'] as String);
    CivilDayWindow window(DateTime date) => CivilDayWindow(
      start: date.subtract(offset),
      end: date.add(const Duration(days: 1)).subtract(offset),
    );
    final byMode = <String, Map<String, Counts>>{
      for (final mode in global.keys)
        mode: {
          'all': Counts(),
          for (final name in eventKeys.values) name: Counts(),
          'five_obligatory': Counts(),
          'ramadan': Counts(),
        },
    };
    for (final record in records) {
      final date = dateOf(record['date'] as String);
      final schedule = PrayerTimes(
        date: date,
        coordinates: Coordinates(
          (loc['latitude'] as num).toDouble(),
          (loc['longitude'] as num).toDouble(),
          elevation: (loc['elevation_m'] as num).toDouble(),
        ),
        // The baseline predates automatic LFNU calibration. Preserve its
        // angles and offsets while disabling the new method-specific rules.
        calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
          method: CalculationMethod.other,
        ),
        precision: true,
        civilDayWindow: window,
        isRamadanOn: (day) => ramadan[day] ?? false,
      );
      for (final event in eventKeys.entries) {
        final effective = schedule.eventForPrayer(event.key).effectiveTime;
        for (final mode in global.keys) {
          final rounding =
              mode == 'nearest' ||
                  (mode == 'mixed' && event.key == Prayer.sunrise)
              ? PrayerTimeRounding.nearestMinute
              : PrayerTimeRounding.upToMinute;
          final display = effective == null
              ? null
              : roundPrayerTime(effective, rounding);
          final comparison = display == null
              ? null
              : compareReferenceTime(
                  actualUtc: display,
                  sourceDate: date,
                  sourceClock: record[event.value] as String,
                  utcOffset: offset,
                );
          final counts = byMode[mode]!;
          counts['all']!.add(comparison);
          counts[event.value]!.add(comparison);
          global[mode]!.add(comparison);
          if ({
            Prayer.fajr,
            Prayer.dhuhr,
            Prayer.asr,
            Prayer.maghrib,
            Prayer.isha,
          }.contains(event.key)) {
            counts['five_obligatory']!.add(comparison);
          }
          if (record['is_ramadan'] == true) counts['ramadan']!.add(comparison);
          rows.add(
            '${loc['slug']},${record['date']},${event.value},${record['is_ramadan']},$mode,${record[event.value]},${effective?.toIso8601String() ?? ''},${display?.toIso8601String() ?? ''},${comparison == null ? '' : comparison.signedErrorSeconds / 60},${comparison?.dateMismatch ?? ''}',
          );
        }
      }
    }
    output[loc['slug'] as String] = {
      'location': loc['location'],
      'timezone': loc['timezone'],
      'offset': loc['utc_offset'],
      'latitude': loc['latitude'],
      'longitude': loc['longitude'],
      'elevation_m': loc['elevation_m'],
      'days': records.length,
      'scenarios': {
        for (final mode in byMode.keys)
          mode: {for (final e in byMode[mode]!.entries) e.key: e.value.json()},
      },
    };
  }
  final engineFiles =
      Directory('lib').listSync(recursive: true).whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final report = {
    'dataset_manifest_sha256': sha256.convert(manifestBytes).toString(),
    'analyzer_sha256': sha256
        .convert(File('scripts/analyze_nu_regional.dart').readAsBytesSync())
        .toString(),
    'engine_files_sha256': {
      for (final file in engineFiles)
        file.path.replaceAll('\\', '/'): sha256
            .convert(file.readAsBytesSync())
            .toString(),
    },
    'baseline':
        'Historical pre-calibration F5 baseline using LFNU angles and offsets; dynamic horizon',
    'rounding': {
      'up': 'all events rounded up',
      'mixed': 'sunrise nearest, all others up; diagnostic only',
      'nearest': 'all events nearest',
    },
    'assumptions': [
      'source date assumed local occurrence date',
      'offset fixed for dataset period per supplied metadata',
      'source minute values are published schedules, not direct observations',
      'source HTML hashes not independently verified',
    ],
    'global': {
      for (final entry in global.entries) entry.key: entry.value.json(),
    },
    'locations': output,
  };
  File('$out/accuracy_report.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  File('$out/details.csv').writeAsStringSync('${rows.join('\n')}\n');
  print(const JsonEncoder.withIndent('  ').convert(report));
}
