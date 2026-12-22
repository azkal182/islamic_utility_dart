import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';

import 'reference_time_comparison.dart';

const _datasetPath = 'test/data/reference/lfnu/bangsri-2026.json';
const _events = <({Prayer prayer, String key, String label})>[
  (prayer: Prayer.imsak, key: 'imsak', label: 'Imsak'),
  (prayer: Prayer.fajr, key: 'fajr', label: 'Fajr/Subuh'),
  (prayer: Prayer.sunrise, key: 'sunrise', label: 'Sunrise/Terbit'),
  (prayer: Prayer.dhuha, key: 'dhuha', label: 'Dhuha'),
  (prayer: Prayer.dhuhr, key: 'dhuhr', label: 'Dhuhr/Zuhur'),
  (prayer: Prayer.asr, key: 'asr', label: 'Asr/Ashar'),
  (prayer: Prayer.maghrib, key: 'maghrib', label: 'Maghrib'),
  (prayer: Prayer.isha, key: 'isha', label: 'Isha/Isya'),
];

String _clock(DateTime utc, int offsetMinutes) {
  final minuteOfDay = (utc.hour * 60 + utc.minute + offsetMinutes) % 1440;
  return '${(minuteOfDay ~/ 60).toString().padLeft(2, '0')}:${(minuteOfDay % 60).toString().padLeft(2, '0')}:${utc.second.toString().padLeft(2, '0')}';
}

int _parseClock(String value) {
  final parts = value.split(':').map(int.parse).toList();
  if (parts.length != 2) throw FormatException('Invalid time $value');
  return parts[0] * 60 + parts[1];
}

double _delta(DateTime computedUtc, String published, int offsetMinutes) {
  final actual =
      (computedUtc.hour * 60 +
          computedUtc.minute +
          computedUtc.second / 60 +
          offsetMinutes) %
      1440;
  final expected = _parseClock(published);
  var delta = actual - expected;
  if (delta > 720) delta -= 1440;
  if (delta < -720) delta += 1440;
  return delta.toDouble();
}

String _fmt(double value) => value.toStringAsFixed(2);
String _csv(String value) => '"${value.replaceAll('"', '""')}"';

Map<String, dynamic> _stats(
  List<
    ({
      double delta,
      double fullDelta,
      bool dateMismatch,
      bool clockMinuteMatch,
      bool dateAndMinuteMatch,
      bool mixedMatch,
      bool upMatch,
      bool mixedDateMismatch,
      bool upDateMismatch,
      String date,
    })
  >
  values,
) {
  final ordered = values.map((v) => v.delta).toList()..sort();
  final absolute = ordered.map((v) => v.abs()).toList()..sort();
  final mean = ordered.reduce((a, b) => a + b) / ordered.length;
  final median = ordered.length.isOdd
      ? ordered[ordered.length ~/ 2]
      : (ordered[ordered.length ~/ 2 - 1] + ordered[ordered.length ~/ 2]) / 2;
  final mae = absolute.reduce((a, b) => a + b) / absolute.length;
  final p95 = absolute[(absolute.length * 0.95).ceil() - 1];
  final dated = values.map((v) => v.fullDelta).toList();
  final datedAbsolute = dated.map((v) => v.abs()).toList()..sort();
  final maxDated = values.reduce(
    (a, b) => a.fullDelta.abs() >= b.fullDelta.abs() ? a : b,
  );
  final maxDelta = values.reduce(
    (a, b) => a.delta.abs() >= b.delta.abs() ? a : b,
  );
  return {
    'samples': values.length,
    'mean_minutes': mean,
    'median_minutes': median,
    'mae_minutes': mae,
    'p95_abs_minutes': p95,
    'p99_abs_minutes': absolute[(absolute.length * 0.99).ceil() - 1],
    'within_1_minute': values.where((v) => v.delta.abs() <= 1).length,
    'over_5_minutes': values.where((v) => v.delta.abs() > 5).length,
    'max_abs_minutes': maxDelta.delta,
    'max_case': maxDelta.date,
    'date_aware': {
      'signed_bias_minutes': dated.reduce((a, b) => a + b) / dated.length,
      'mae_minutes': datedAbsolute.reduce((a, b) => a + b) / dated.length,
      'p50_abs_minutes': datedAbsolute[(dated.length * 0.50).ceil() - 1],
      'p95_abs_minutes': datedAbsolute[(dated.length * 0.95).ceil() - 1],
      'p99_abs_minutes': datedAbsolute[(dated.length * 0.99).ceil() - 1],
      'max_abs_minutes': maxDated.fullDelta.abs(),
      'max_case': maxDated.date,
      'date_mismatches_assuming_same_day': values
          .where((v) => v.dateMismatch)
          .length,
      'clock_minute_matches': values.where((v) => v.clockMinuteMatch).length,
      'date_and_minute_matches': values
          .where((v) => v.dateAndMinuteMatch)
          .length,
      'mixed_display_matches': values.where((v) => v.mixedMatch).length,
      'round_up_display_matches': values.where((v) => v.upMatch).length,
      'mixed_display_date_mismatches': values
          .where((v) => v.mixedDateMismatch)
          .length,
      'round_up_display_date_mismatches': values
          .where((v) => v.upDateMismatch)
          .length,
      'source_date_assumptions': values.length,
    },
  };
}

void main(List<String> args) {
  var datasetPath = _datasetPath;
  var outputDir = 'build/reference/lfnu';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--output-dir' && i + 1 < args.length) {
      outputDir = args[++i];
    } else if (!args[i].startsWith('--') && datasetPath == _datasetPath) {
      datasetPath = args[i];
    } else {
      throw ArgumentError(
        'Usage: dart run scripts/analyze_lfnu_parity.dart [dataset.json] [--output-dir path]',
      );
    }
  }
  Directory(outputDir).createSync(recursive: true);
  final datasetBytes = File(datasetPath).readAsBytesSync();
  final dataset = jsonDecode(utf8.decode(datasetBytes)) as Map<String, dynamic>;
  final location = dataset['location'] as Map<String, dynamic>;
  final records = dataset['records'] as List<dynamic>;
  final coordinates = Coordinates(
    (location['latitude'] as num).toDouble(),
    (location['longitude'] as num).toDouble(),
    elevation: (location['elevation_m'] as num).toDouble(),
  );
  final offsetMinutes = 7 * 60;
  final differences =
      <
        String,
        List<
          ({
            double delta,
            double fullDelta,
            bool dateMismatch,
            bool clockMinuteMatch,
            bool dateAndMinuteMatch,
            bool mixedMatch,
            bool upMatch,
            bool mixedDateMismatch,
            bool upDateMismatch,
            String date,
          })
        >
      >{for (final event in _events) event.key: []};
  final detail = StringBuffer('date,is_ramadan');
  for (final event in _events) {
    detail
      ..write(',source_${event.key}')
      ..write(',engine_${event.key}')
      ..write(',delta_${event.key}_minutes')
      ..write(',engine_${event.key}_local_datetime')
      ..write(',engine_${event.key}_utc')
      ..write(',date_delta_${event.key}_minutes')
      ..write(',date_mismatch_${event.key}');
  }
  for (final raw in records) {
    final record = raw as Map<String, dynamic>;
    final dateParts = (record['date'] as String)
        .split('-')
        .map(int.parse)
        .toList();
    final date = DateTime.utc(dateParts[0], dateParts[1], dateParts[2]);
    final isRamadan = record['is_ramadan'] as bool;
    final times = record['times_wib'] as Map<String, dynamic>;
    final schedule = PrayerTimes(
      date: date,
      coordinates: coordinates,
      calculationParameters: CalculationMethod.lfnu.parameters,
      precision: true,
      isRamadanOn: (_) => isRamadan,
    );
    detail.write('\n${_csv(record['date'] as String)},${isRamadan.toString()}');
    for (final event in _events) {
      final sourceTime = times[event.key] as String;
      final engineTime = schedule.timeForPrayer(event.prayer);
      final difference = _delta(engineTime, sourceTime, offsetMinutes);
      ReferenceTimeComparison compare(DateTime value) => compareReferenceTime(
        actualUtc: value,
        sourceDate: date,
        sourceClock: sourceTime,
        utcOffset: Duration(minutes: offsetMinutes),
      );
      final dated = compare(engineTime);
      final mixed = compare(
        roundPrayerTime(
          engineTime,
          event.prayer == Prayer.sunrise
              ? PrayerTimeRounding.nearestMinute
              : PrayerTimeRounding.upToMinute,
        ),
      );
      final up = compare(
        roundPrayerTime(engineTime, PrayerTimeRounding.upToMinute),
      );
      differences[event.key]!.add((
        delta: difference,
        fullDelta: dated.signedErrorSeconds / 60,
        dateMismatch: dated.dateMismatch,
        clockMinuteMatch: dated.clockMinuteMatch,
        dateAndMinuteMatch: dated.dateAndMinuteMatch,
        mixedMatch: mixed.dateAndMinuteMatch,
        upMatch: up.dateAndMinuteMatch,
        mixedDateMismatch: mixed.dateMismatch,
        upDateMismatch: up.dateMismatch,
        date: record['date'] as String,
      ));
      detail
        ..write(',${_csv(sourceTime)}')
        ..write(',${_csv(_clock(engineTime, offsetMinutes))}')
        ..write(',${_fmt(difference)}')
        ..write(
          ',${_csv(dated.actualLocal.toIso8601String().replaceFirst(RegExp(r'Z$'), ''))}',
        )
        ..write(',${_csv(engineTime.toIso8601String())}')
        ..write(',${dated.signedErrorSeconds / 60}')
        ..write(',${dated.dateMismatch}');
    }
  }

  final metrics = <String, Map<String, dynamic>>{
    for (final event in _events) event.key: _stats(differences[event.key]!),
  };
  final jsonResult = {
    'dataset': datasetPath,
    'dataset_sha256': sha256.convert(datasetBytes).toString(),
    'location': location,
    'method': 'CalculationMethod.lfnu, precision=true',
    'sample_days': records.length,
    'delta_sign': 'engine minus NU Online LFNU schedule, minutes',
    'date_comparison':
        'Source schedule date is assumed to be the local occurrence date; midnight rollover is not specified. Offset is fixed UTC+07:00. Legacy clock metrics truncate fractions.',
    'metrics': metrics,
  };
  final markdown = StringBuffer()
    ..writeln('# LFNU Bangsri 2026: engine comparison')
    ..writeln()
    ..writeln('- Dataset: `$datasetPath`')
    ..writeln('- Dataset SHA-256: `${sha256.convert(datasetBytes)}`')
    ..writeln('- Location: Bangsri, Kabupaten Jepara, Jawa Tengah')
    ..writeln(
      '- Coordinates: ${location['latitude']}, ${location['longitude']}; elevation ${location['elevation_m']} m',
    )
    ..writeln(
      '- Method: `CalculationMethod.lfnu`, `precision=true`; Ramadan Maghrib adjustment follows each PDF Hijri month',
    )
    ..writeln('- Samples: ${records.length} days per event')
    ..writeln(
      '- Delta sign: engine minus NU Online, in minutes; negative means engine is earlier',
    )
    ..writeln(
      '- Legacy clock-only metrics truncate fractional seconds; source is minute-resolution and rounding is not inferred.',
    )
    ..writeln()
    ..writeln(
      '| Event | Mean delta | Median | MAE | P95 abs | Within ±1 min | >5 min | Max abs case |',
    )
    ..writeln('|---|---:|---:|---:|---:|---:|---:|---|');
  for (final event in _events) {
    final stats = metrics[event.key]!;
    markdown.writeln(
      '| ${event.label} | ${_fmt((stats['mean_minutes'] as num).toDouble())} | ${_fmt((stats['median_minutes'] as num).toDouble())} | ${_fmt((stats['mae_minutes'] as num).toDouble())} | ${_fmt((stats['p95_abs_minutes'] as num).toDouble())} | ${stats['within_1_minute']} (${_fmt((stats['within_1_minute'] as int) * 100 / records.length)}%) | ${stats['over_5_minutes']} (${_fmt((stats['over_5_minutes'] as int) * 100 / records.length)}%) | ${stats['max_case']} (${_fmt((stats['max_abs_minutes'] as num).toDouble())}) |',
    );
  }
  markdown
    ..writeln()
    ..writeln('## Date-aware comparison (source date assumed)')
    ..writeln()
    ..writeln(
      'The source schedule date is assumed to be the local occurrence date; midnight rollover is not independently specified. The mixed policy uses nearest-minute sunrise and rounds other events up; the second policy rounds every event up. Both policies operate on the full timestamp.',
    )
    ..writeln()
    ..writeln(
      '| Event | Samples | Date mismatches | Date + minute matches | Mixed display matches | Round-up display matches | Bias (min) | MAE (min) | P95 (min) | P99 (min) | Max abs (min) |',
    )
    ..writeln('|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|');
  for (final event in _events) {
    final stats = metrics[event.key]!;
    final dated = stats['date_aware'] as Map<String, dynamic>;
    markdown.writeln(
      '| ${event.label} | ${stats['samples']} | ${dated['date_mismatches_assuming_same_day']} | ${dated['date_and_minute_matches']} | ${dated['mixed_display_matches']} | ${dated['round_up_display_matches']} | ${_fmt(dated['signed_bias_minutes'] as double)} | ${_fmt(dated['mae_minutes'] as double)} | ${_fmt(dated['p95_abs_minutes'] as double)} | ${_fmt(dated['p99_abs_minutes'] as double)} | ${_fmt(dated['max_abs_minutes'] as double)} |',
    );
  }
  stdout.write(markdown);
  File('$outputDir/bangsri-2026-comparison.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(jsonResult)}\n',
  );
  File(
    '$outputDir/bangsri-2026-comparison.md',
  ).writeAsStringSync(markdown.toString());
  File(
    '$outputDir/bangsri-2026-engine-comparison.csv',
  ).writeAsStringSync('${detail.toString()}\n');
}
