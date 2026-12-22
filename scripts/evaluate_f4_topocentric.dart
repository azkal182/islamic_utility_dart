import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';

import 'f4_topocentric_candidate.dart';

void main(List<String> args) {
  if (args.length != 2) throw ArgumentError('Use <fixture.json> <output.json>');
  final bytes = File(args[0]).readAsBytesSync();
  final fixture = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final rows = <Map<String, Object?>>[];
  final metrics = <String, Map<String, int>>{};
  final errors = <String, List<double>>{};
  for (final raw in fixture['records'] as List<dynamic>) {
    final row = raw as Map<String, dynamic>;
    final parts = (row['date'] as String).split('-').map(int.parse).toList();
    final date = DateTime.utc(parts[0], parts[1], parts[2]);
    final solar = SolarTime(
      date,
      Coordinates(
        (row['latitude'] as num).toDouble(),
        (row['longitude'] as num).toDouble(),
      ),
    );
    final source = (row['events'] ?? row['events_utc']) as Map<String, dynamic>;
    for (final event in <String, ({double target, bool after})>{
      'sunrise': (target: -50 / 60, after: false),
      'sunset': (target: -50 / 60, after: true),
      'fajr_18': (target: -18, after: false),
      'isha_17': (target: -17, after: true),
      if (source.containsKey('dhuha_4_5'))
        'dhuha_4_5': (target: 4.5, after: false),
      if (source.containsKey('asr_shafii'))
        'asr_shafii': (target: solar.afternoonAltitude(1), after: true),
    }.entries) {
      final entry = source[event.key];
      final value = entry is Map<String, dynamic>
          ? entry['time_utc'] as String?
          : entry as String?;
      final expected = value == null ? null : DateTime.parse(value).toUtc();
      final candidate = solveTopocentric(
        solar,
        event.value.target,
        afterTransit: event.value.after,
      );
      final actual = candidate.hour == null
          ? null
          : TimeComponents(
              candidate.hour!,
            ).utcDate(date.year, date.month, date.day);
      final mismatch = (expected == null) != (actual == null);
      final stats = metrics.putIfAbsent(
        event.key,
        () => {
          'samples': 0,
          'availability_mismatches': 0,
          'numeric_failure': 0,
          'grazing_ambiguous': 0,
        },
      );
      stats['samples'] = stats['samples']! + 1;
      if (mismatch) {
        stats['availability_mismatches'] =
            stats['availability_mismatches']! + 1;
      }
      if (stats.containsKey(candidate.status)) {
        stats[candidate.status] = stats[candidate.status]! + 1;
      }
      final delta = actual == null || expected == null
          ? null
          : actual.difference(expected).inMicroseconds / 1e6;
      if (delta != null) errors.putIfAbsent(event.key, () => []).add(delta);
      rows.add({
        'date': row['date'],
        'latitude': row['latitude'],
        'longitude': row['longitude'],
        'event': event.key,
        'status': candidate.status,
        'oracle_utc': expected?.toIso8601String(),
        'candidate_utc': actual?.toIso8601String(),
        'delta_seconds': delta,
        'availability_mismatch': mismatch,
      });
    }
  }
  final summary = <String, Object>{};
  for (final entry in metrics.entries) {
    final values = (errors[entry.key] ?? []).map((x) => x.abs()).toList()
      ..sort();
    summary[entry.key] = {
      ...entry.value,
      'comparable': values.length,
      if (values.isNotEmpty)
        'mae_seconds': values.reduce((a, b) => a + b) / values.length,
      if (values.isNotEmpty)
        'p95_seconds': values[(values.length * .95).ceil() - 1],
      if (values.isNotEmpty) 'max_seconds': values.last,
    };
  }
  final result = {
    'fixture': args[0],
    'fixture_sha256': sha256.convert(bytes).toString(),
    'model':
        'NREL observer-parallax equations with Meeus geocentric coordinates and approximate Earth-Sun distance; 5-minute bracket scan plus extremum search',
    'limitations':
        'Candidate only: existing UTC timescale assumptions, no independent solver certificate, no production changes.',
    'metrics': summary,
    'rows': rows,
  };
  final file = File(args[1])..parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(result)}\n',
  );
  print(const JsonEncoder.withIndent('  ').convert(summary));
}
