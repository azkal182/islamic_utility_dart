import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';

const holdoutPath = 'test/data/reference/astronomy/f3-jpl-holdout.json';
const eventMap = <String, Prayer>{
  'transit': Prayer.dhuhr,
  'sunrise': Prayer.sunrise,
  'sunset': Prayer.maghrib,
  'asr_shafii': Prayer.asr,
  'fajr_18': Prayer.fajr,
  'isha_17': Prayer.isha,
  'dhuha_4_5': Prayer.dhuha,
};

Map<String, dynamic> analyzeHoldout([String path = holdoutPath]) {
  final bytes = File(path).readAsBytesSync();
  final fixture = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final records = fixture['records'] as List<dynamic>;
  final errors =
      <String, List<({double seconds, String location, String date})>>{
        for (final key in eventMap.keys) key: [],
      };
  final mismatch = <String, int>{for (final key in eventMap.keys) key: 0};
  final dateMismatch = <String, int>{for (final key in eventMap.keys) key: 0};
  final dateUnknown = <String, int>{for (final key in eventMap.keys) key: 0};
  final methodFallback = <String, int>{for (final key in eventMap.keys) key: 0};
  final samples = <Map<String, dynamic>>[];
  for (final raw in records) {
    final row = raw as Map<String, dynamic>;
    final components = (row['date'] as String)
        .split('-')
        .map(int.parse)
        .toList();
    final date = DateTime.utc(components[0], components[1], components[2]);
    final windows = row['civil_window_utc'] as Map<String, dynamic>;
    DateTime read(String key) => DateTime.parse(windows[key] as String).toUtc();
    final previous = read('previous_start');
    final start = read('start');
    final end = read('end');
    final nextEnd = read('next_end');
    CivilDayWindow window(DateTime value) {
      if (value == date.subtract(const Duration(days: 1))) {
        return CivilDayWindow(start: previous, end: start);
      }
      if (value == date) return CivilDayWindow(start: start, end: end);
      if (value == date.add(const Duration(days: 1))) {
        return CivilDayWindow(start: end, end: nextEnd);
      }
      throw StateError('Missing oracle window for $value');
    }

    int? civilOffset(DateTime value) {
      if (!value.isBefore(previous) && value.isBefore(start)) return -1;
      if (!value.isBefore(start) && value.isBefore(end)) return 0;
      if (!value.isBefore(end) && value.isBefore(nextEnd)) return 1;
      return null;
    }

    final schedule = PrayerTimes(
      date: date,
      coordinates: Coordinates(
        (row['latitude'] as num).toDouble(),
        (row['longitude'] as num).toDouble(),
      ),
      calculationParameters: CalculationMethod.other.parameters.copyWith(
        fajrAngle: 18,
        ishaAngle: 17,
        dhuhaAngle: 4.5,
        madhab: Madhab.shafi,
      ),
      civilDayWindow: window,
      precision: true,
    );
    final reference = row['events_utc'] as Map<String, dynamic>;
    for (final entry in eventMap.entries) {
      final event = schedule.eventForPrayer(entry.value);
      final actual = event.rawAstronomicalTime;
      final expectedValue = reference[entry.key] as String?;
      final expected = expectedValue == null
          ? null
          : DateTime.parse(expectedValue).toUtc();
      if ((actual == null) != (expected == null)) {
        mismatch[entry.key] = mismatch[entry.key]! + 1;
      }
      if (event.source == PrayerEventSource.highLatitudeFallback ||
          event.source == PrayerEventSource.unavailable) {
        methodFallback[entry.key] = methodFallback[entry.key]! + 1;
      }
      if (actual == null || expected == null) continue;
      final actualDay = civilOffset(actual);
      final expectedDay = civilOffset(expected);
      if (actualDay == null || expectedDay == null) {
        dateUnknown[entry.key] = dateUnknown[entry.key]! + 1;
      } else if (actualDay != expectedDay) {
        dateMismatch[entry.key] = dateMismatch[entry.key]! + 1;
      }
      errors[entry.key]!.add((
        seconds: actual.difference(expected).inMicroseconds / 1e6,
        location: row['location'] as String,
        date: row['date'] as String,
      ));
      samples.add({
        'location': row['location'],
        'date': row['date'],
        'latitude': row['latitude'],
        'longitude': row['longitude'],
        'event': entry.key,
        'engine_utc': actual.toIso8601String(),
        'oracle_utc': expected.toIso8601String(),
        'reference_transit_utc': reference['transit'],
      });
    }
  }
  final metrics = <String, dynamic>{};
  for (final key in eventMap.keys) {
    final values = errors[key]!;
    final ordered = values.map((x) => x.seconds.abs()).toList()..sort();
    final worst = values.reduce(
      (a, b) => a.seconds.abs() >= b.seconds.abs() ? a : b,
    );
    final p95 = ordered[(ordered.length * .95).ceil() - 1];
    final max = ordered.last;
    final targetP95 = key == 'transit' ? 2.0 : 10.0;
    final targetMax = key == 'transit' ? 5.0 : 30.0;
    metrics[key] = {
      'samples': values.length,
      'availability_mismatches': mismatch[key],
      'date_mismatches': dateMismatch[key],
      'date_unknown': dateUnknown[key],
      'method_fallbacks': methodFallback[key],
      'signed_bias_seconds':
          values.map((x) => x.seconds).reduce((a, b) => a + b) / values.length,
      'mae_seconds': ordered.reduce((a, b) => a + b) / ordered.length,
      'p50_abs_seconds': ordered[(ordered.length * .50).ceil() - 1],
      'p95_abs_seconds': p95,
      'p99_abs_seconds': ordered[(ordered.length * .99).ceil() - 1],
      'max_abs_seconds': max,
      'max_case': '${worst.location} ${worst.date}',
      'proposed_p95_seconds': targetP95,
      'proposed_max_seconds': targetMax,
      'proposed_target_pass': p95 <= targetP95 && max <= targetMax,
    };
  }
  return {
    'fixture': path,
    'fixture_sha256': sha256.convert(bytes).toString(),
    'source': fixture['source'],
    'skyfield_version': fixture['skyfield_version'],
    'tzdata_version': fixture['tzdata_version'],
    'ephemeris_sha256': fixture['ephemeris_sha256'],
    'coverage':
        '${records.length} locations/dates; raw crossings, Shafi Asr, sea level',
    'threshold_status':
        'User approved F4 normal-condition targets: transit P95 2s/max 5s, other listed events P95 10s/max 30s.',
    'metrics': metrics,
    'samples': samples,
  };
}

void main(List<String> args) {
  if (args.length > 2) throw ArgumentError('Use [output-dir [fixture.json]]');
  final out = args.isEmpty ? 'build/reference/astronomy' : args.first;
  Directory(out).createSync(recursive: true);
  final result = analyzeHoldout(args.length > 1 ? args[1] : holdoutPath);
  File('$out/f3-jpl-holdout-report.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(result)}\n',
  );
  final md = StringBuffer('# F3 JPL holdout comparison\n\n')
    ..writeln('- Fixture SHA-256: `${result['fixture_sha256']}`')
    ..writeln('- ${result['coverage']}')
    ..writeln(
      '- User approved the audit target table for F4; no tolerance was adjusted to observed results. These samples do not establish global accuracy.',
    )
    ..writeln()
    ..writeln(
      '| Event | Samples | Availability mismatch | Date mismatch | Unknown date | MAE s | P95 s | Max s | Proposed targets met |',
    )
    ..writeln('|---|---:|---:|---:|---:|---:|---:|---:|---|');
  final metrics = result['metrics'] as Map<String, dynamic>;
  for (final entry in metrics.entries) {
    final m = entry.value as Map<String, dynamic>;
    md.writeln(
      '| ${entry.key} | ${m['samples']} | ${m['availability_mismatches']} | ${m['date_mismatches']} | ${m['date_unknown']} | ${(m['mae_seconds'] as double).toStringAsFixed(3)} | ${(m['p95_abs_seconds'] as double).toStringAsFixed(3)} | ${(m['max_abs_seconds'] as double).toStringAsFixed(3)} | ${m['proposed_target_pass']} |',
    );
  }
  File('$out/f3-jpl-holdout-report.md').writeAsStringSync(md.toString());
  print(md);
}
