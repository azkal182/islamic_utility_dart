import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:islamic_utility/src/models/solar_observer_model.dart';

/// Development-only mean parallax approximation, not a full topocentric model.
void main(List<String> args) {
  final output = args.isEmpty
      ? 'build/reference/f4-parallax-holdout.json'
      : args.single;
  final bytes = File(
    'test/data/reference/astronomy/f3-jpl-holdout.json',
  ).readAsBytesSync();
  final fixture = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final errors = <String, Map<String, List<double>>>{};
  final rows = <Map<String, Object?>>[];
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
      observerModel: SolarObserverModel.geocentricLegacy,
    );
    final references = row['events_utc'] as Map<String, dynamic>;
    for (final event in <String, ({double altitude, bool after})>{
      'sunrise': (altitude: -50 / 60, after: false),
      'sunset': (altitude: -50 / 60, after: true),
      'fajr_18': (altitude: -18, after: false),
      'isha_17': (altitude: -17, after: true),
      'dhuha_4_5': (altitude: 4.5, after: false),
    }.entries) {
      final expected = DateTime.parse(references[event.key] as String).toUtc();
      for (final variant in ['baseline', 'mean_parallax']) {
        final angle =
            event.value.altitude +
            (variant == 'mean_parallax'
                ? 8.794 / 3600 * math.cos(event.value.altitude * math.pi / 180)
                : 0);
        final time = solar.hourAngle(angle, event.value.after);
        if (!time.isFinite) {
          throw StateError(
            'Unexpected unavailable event ${row['location']} ${row['date']} ${event.key}',
          );
        }
        final actual = TimeComponents(
          time,
        ).utcDate(date.year, date.month, date.day);
        final delta = actual.difference(expected).inMicroseconds / 1e6;
        errors
            .putIfAbsent(event.key, () => {})
            .putIfAbsent(variant, () => [])
            .add(delta);
        rows.add({
          'location': row['location'],
          'date': row['date'],
          'event': event.key,
          'variant': variant,
          'engine_utc': actual.toIso8601String(),
          'oracle_utc': expected.toIso8601String(),
          'delta_seconds': delta,
        });
      }
    }
  }
  final metrics = <String, Object>{};
  for (final event in errors.entries) {
    metrics[event.key] = {
      for (final variant in event.value.entries)
        variant.key: (() {
          final values = variant.value.map((x) => x.abs()).toList()..sort();
          return {
            'samples': values.length,
            'mae_seconds': values.reduce((a, b) => a + b) / values.length,
            'p95_seconds': values[(values.length * .95).ceil() - 1],
            'max_seconds': values.last,
          };
        })(),
    };
  }
  final report = {
    'fixture_sha256': sha256.convert(bytes).toString(),
    'experiment':
        '8.794 arcseconds mean parallax at 1 AU projected onto altitude; no production change',
    'limitations':
        'Approximation does not model variable Earth-Sun distance, observer ellipsoid, timescales or complete topocentric geometry.',
    'metrics': metrics,
    'rows': rows,
  };
  final file = File(output)..parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  print(const JsonEncoder.withIndent('  ').convert(metrics));
}
