import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:islamic_utility/src/models/solar_observer_model.dart';

/// Dense diagnostic for missed brackets in the engine's own solar model.
/// Output candidates require independent oracle verification; this is not one.
void main(List<String> args) {
  final path = args.isEmpty
      ? 'build/reference/f4-grazing-candidates.json'
      : args.single;
  final records = <Map<String, Object>>[];
  var checked = 0;
  for (final date in [
    DateTime.utc(2026, 3, 20),
    DateTime.utc(2026, 6, 21),
    DateTime.utc(2026, 9, 22),
    DateTime.utc(2026, 12, 21),
  ]) {
    for (final sign in [-1, 1]) {
      for (var i = 0; i <= 682; i++) {
        final latitude =
            sign * (i <= 480 ? 50 + i * .08 : 65 + (i - 481) * .01);
        final coordinates = Coordinates(latitude, 0);
        final solar = SolarTime(
          date,
          coordinates,
          observerModel: SolarObserverModel.geocentricLegacy,
        );
        for (final altitude in [-18.0, -17.0, -0.8333333333333334, 4.5]) {
          for (final after in [false, true]) {
            checked++;
            if (solar.canReachAltitude(altitude, afterTransit: after)) continue;
            double difference(double fraction) {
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
              return altitudeOfCelestialBody(
                    latitude,
                    declination,
                    theta - ra,
                  ) -
                  altitude;
            }

            final start = after
                ? solar.approxTransit
                : solar.approxTransit - .5;
            var last = difference(start);
            for (var j = 1; j <= 720; j++) {
              final fraction = start + j / 1440;
              final current = difference(fraction);
              if (last * current < 0) {
                records.add({
                  'date': date.toIso8601String(),
                  'latitude': latitude,
                  'longitude': 0,
                  'altitude': altitude,
                  'after_transit': after,
                  'bracket_start_utc': TimeComponents(
                    (fraction - 1 / 1440) * 24,
                  ).utcDate(date.year, date.month, date.day).toIso8601String(),
                  'bracket_end_utc': TimeComponents(
                    fraction * 24,
                  ).utcDate(date.year, date.month, date.day).toIso8601String(),
                });
                break;
              }
              last = current;
            }
          }
        }
      }
    }
  }
  final result = {
    'description':
        'Same-model one-minute scan of half-day intervals whose endpoint signs do not bracket a root; candidates are not independently verified.',
    'checked_half_days': checked,
    'missed_bracket_candidates': records.length,
    'candidates': records,
  };
  final file = File(path)..parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(result)}\n',
  );
  print(
    'Checked $checked half-days; found ${records.length} same-model candidate missed brackets.',
  );
}
