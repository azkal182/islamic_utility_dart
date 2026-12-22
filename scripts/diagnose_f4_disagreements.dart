import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:islamic_utility/src/models/solar_observer_model.dart';

void main(List<String> args) {
  final input = args.isEmpty
      ? 'doc/audit/f4-near-grazing-baseline.json'
      : args.single;
  final data =
      jsonDecode(File(input).readAsStringSync()) as Map<String, dynamic>;
  for (final raw in data['rows'] as List<dynamic>) {
    final row = raw as Map<String, dynamic>;
    if (row['availability_mismatch'] != true) continue;
    final p = (row['date'] as String).split('-').map(int.parse).toList();
    final date = DateTime.utc(p[0], p[1], p[2]);
    final latitude = (row['latitude'] as num).toDouble();
    final solar = SolarTime(
      date,
      Coordinates(latitude, 0),
      observerModel: SolarObserverModel.geocentricLegacy,
    );
    final after = row['event'] == 'sunset' || row['event'] == 'isha_17';
    final target = switch (row['event']) {
      'sunrise' || 'sunset' => -50 / 60,
      'fajr_18' => -18.0,
      'isha_17' => -17.0,
      _ => throw StateError('Unknown event'),
    };
    final start = after ? solar.approxTransit : solar.approxTransit - .5;
    var minimum = double.infinity;
    var maximum = double.negativeInfinity;
    for (var i = 0; i <= 43200; i++) {
      final fraction = start + i / 86400;
      final theta = unwindAngle(
        solar.solar.apparentSiderealTime + 360.985647 * fraction,
      );
      final ra = unwindAngle(
        interpolateAngles(
          solar.solar.rightAscension,
          solar.prevSolar.rightAscension,
          solar.nextSolar.rightAscension,
          fraction,
        )!,
      );
      final declination = interpolate(
        solar.solar.declination,
        solar.prevSolar.declination,
        solar.nextSolar.declination,
        fraction,
      )!;
      final delta =
          altitudeOfCelestialBody(latitude, declination, theta - ra) - target;
      minimum = math.min(minimum, delta);
      maximum = math.max(maximum, delta);
    }
    print(
      '${row['date']} lat=$latitude ${row['event']}: model min/max difference=${minimum.toStringAsFixed(8)}/${maximum.toStringAsFixed(8)} degrees, oracle=${row['oracle_utc']}',
    );
  }
}
