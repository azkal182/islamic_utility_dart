import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:islamic_utility/src/models/solar_observer_model.dart';

void main(List<String> args) {
  if (args.length > 3 ||
      (args.length == 3 &&
          args[2] != '--diagnostic-mean-parallax' &&
          args[2] != '--legacy')) {
    throw ArgumentError(
      'Use: [output.json [fixture.json [--legacy|--diagnostic-mean-parallax]]]',
    );
  }
  final output = args.isEmpty
      ? 'build/reference/f4-polar-report.json'
      : args.first;
  final fixture = args.length > 1
      ? args[1]
      : 'test/data/reference/astronomy/f4-polar-oracle.json';
  final approximateParallax =
      args.length == 3 && args[2] == '--diagnostic-mean-parallax';
  final legacy = args.length == 3;
  final bytes = File(fixture).readAsBytesSync();
  final input = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final perEvent = <String, Map<String, int>>{};
  final rows = <Map<String, Object?>>[];
  for (final raw in input['records'] as List<dynamic>) {
    final record = raw as Map<String, dynamic>;
    final parts = (record['date'] as String).split('-').map(int.parse).toList();
    final date = DateTime.utc(parts[0], parts[1], parts[2]);
    final solar = SolarTime(
      date,
      Coordinates((record['latitude'] as num).toDouble(), 0),
      observerModel: legacy
          ? SolarObserverModel.geocentricLegacy
          : SolarObserverModel.topocentric,
    );
    final events = record['events'] as Map<String, dynamic>;
    for (final event in events.entries) {
      final before = event.key == 'sunrise' || event.key == 'fajr_18';
      final altitude = switch (event.key) {
        'sunrise' || 'sunset' => -50 / 60,
        'fajr_18' => -18.0,
        'isha_17' => -17.0,
        _ => throw StateError('Unexpected event'),
      };
      // Diagnostic only: mean solar parallax projected onto altitude, with
      // Earth-Sun distance treated as 1 AU; not the full NREL SPA model.
      final trialAltitude =
          altitude +
          (approximateParallax
              ? 8.794 / 3600 * math.cos(altitude * math.pi / 180)
              : 0);
      final fraction = solar.hourAngle(trialAltitude, !before);
      final actual = fraction.isFinite
          ? TimeComponents(fraction).utcDate(date.year, date.month, date.day)
          : null;
      final reference = event.value as Map<String, dynamic>;
      final referenceTime = reference['time_utc'] == null
          ? null
          : DateTime.parse(reference['time_utc'] as String).toUtc();
      final mismatch = (actual == null) != (referenceTime == null);
      final delta = actual == null || referenceTime == null
          ? null
          : actual.difference(referenceTime).inMicroseconds / 1e6;
      final counters = perEvent.putIfAbsent(
        event.key,
        () => {
          'samples': 0,
          'availability_mismatches': 0,
          'available_both': 0,
          'unavailable_both': 0,
        },
      );
      counters['samples'] = counters['samples']! + 1;
      if (mismatch) {
        counters['availability_mismatches'] =
            counters['availability_mismatches']! + 1;
      }
      if (actual != null && referenceTime != null) {
        counters['available_both'] = counters['available_both']! + 1;
      }
      if (actual == null && referenceTime == null) {
        counters['unavailable_both'] = counters['unavailable_both']! + 1;
      }
      rows.add({
        'date': record['date'],
        'latitude': record['latitude'],
        'event': event.key,
        'engine_utc': actual?.toIso8601String(),
        'oracle_utc': referenceTime?.toIso8601String(),
        'availability_mismatch': mismatch,
        'delta_seconds': delta,
        'oracle_sampled_extremum_margin_deg':
            reference['sampled_extremum_margin_deg'],
      });
    }
  }
  final report = {
    'fixture_sha256': sha256.convert(bytes).toString(),
    'fixture': fixture,
    'assumptions': input['assumptions'],
    'experiment': approximateParallax
        ? 'legacy geocentric plus approximate mean parallax at 1 AU; diagnostic only'
        : legacy
        ? 'legacy geocentric F3 baseline'
        : 'F4 topocentric engine',
    'metrics': perEvent,
    'rows': rows,
  };
  final file = File(output)..parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  print(const JsonEncoder.withIndent('  ').convert(perEvent));
}
