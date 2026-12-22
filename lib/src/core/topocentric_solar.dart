import 'dart:math' as math;

import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';

/// NREL-style observer correction, using the existing Meeus
/// geocentric model and an approximate Earth–Sun distance. This is not SPA.
double topocentricAltitude(SolarTime solar, double fraction) {
  final observer = solar.observer;
  final phi = degreesToRadians(observer.latitude);
  final theta = unwindAngle(
    solar.solar.apparentSiderealTime + 360.98564736629 * fraction,
  );
  final ra = unwindAngle(
    interpolateAngles(
      solar.solar.rightAscension,
      solar.prevSolar.rightAscension,
      solar.nextSolar.rightAscension,
      fraction,
    )!,
  );
  final declination = degreesToRadians(
    interpolate(
      solar.solar.declination,
      solar.prevSolar.declination,
      solar.nextSolar.declination,
      fraction,
    )!,
  );
  final hourAngle = degreesToRadians(theta + observer.longitude - ra);
  final double radiusAu;
  if (solar.solar.radiusAu != null &&
      solar.prevSolar.radiusAu != null &&
      solar.nextSolar.radiusAu != null) {
    radiusAu = interpolate(
      solar.solar.radiusAu!,
      solar.prevSolar.radiusAu,
      solar.nextSolar.radiusAu!,
      fraction,
    )!;
  } else {
    final century = julianCentury(solar.julianDayValue + fraction);
    final anomaly = meanSolarAnomaly(century);
    final eccentricity =
        0.016708634 - century * (0.000042037 + 0.0000001267 * century);
    final trueAnomaly = degreesToRadians(
      anomaly + solarEquationOfTheCenter(century, anomaly),
    );
    radiusAu =
        (1.000001018 * (1 - eccentricity * eccentricity)) /
        (1 + eccentricity * math.cos(trueAnomaly));
  }
  final parallax = degreesToRadians(8.794 / (3600 * radiusAu));
  final u = math.atan(0.99664719 * math.tan(phi));
  final x = math.cos(u) + observer.elevation / 6378140 * math.cos(phi);
  final y =
      0.99664719 * math.sin(u) + observer.elevation / 6378140 * math.sin(phi);
  final deltaRa = math.atan2(
    -x * math.sin(parallax) * math.sin(hourAngle),
    math.cos(declination) - x * math.sin(parallax) * math.cos(hourAngle),
  );
  final correctedDeclination = math.atan2(
    (math.sin(declination) - y * math.sin(parallax)) * math.cos(deltaRa),
    math.cos(declination) - x * math.sin(parallax) * math.cos(hourAngle),
  );
  final correctedHour = hourAngle - deltaRa;
  return radiansToDegrees(
    math.asin(
      math.sin(phi) * math.sin(correctedDeclination) +
          math.cos(phi) *
              math.cos(correctedDeclination) *
              math.cos(correctedHour),
    ),
  );
}

/// Searches a half-day using extrema plus bisection. Nearest crossing to
/// transit is returned. No-event and numerical failures are deliberately
/// distinct in [CandidateCrossing.status].
CandidateCrossing solveTopocentric(
  SolarTime solar,
  double target, {
  required bool afterTransit,
}) {
  final start = afterTransit ? solar.approxTransit : solar.approxTransit - .5;
  final end = afterTransit ? solar.approxTransit + .5 : solar.approxTransit;
  double f(double fraction) => topocentricAltitude(solar, fraction) - target;
  return searchCandidateCrossing(start, end, f, afterTransit: afterTransit);
}

/// Numeric search on an assumed unimodal half-day; status is model-relative.
CandidateCrossing searchCandidateCrossing(
  double start,
  double end,
  double Function(double) f, {
  required bool afterTransit,
}) {
  final brackets = <(double, double)>[];
  const steps = 144;
  var prev = start;
  var prevValue = f(prev);
  if (!prevValue.isFinite) {
    return const CandidateCrossing(null, 'numeric_failure');
  }
  final lastValue = f(end);
  if (!lastValue.isFinite) {
    return const CandidateCrossing(null, 'numeric_failure');
  }
  if (prevValue == 0) return CandidateCrossing(start * 24, 'crossing');
  if (lastValue == 0) return CandidateCrossing(end * 24, 'crossing');
  final orientedEndpoints = afterTransit
      ? prevValue >= 0 && lastValue <= 0
      : prevValue <= 0 && lastValue >= 0;
  if (orientedEndpoints &&
      (prevValue == 0 || lastValue == 0 || prevValue.sign != lastValue.sign)) {
    brackets.add((start, end));
  }
  if (brackets.isEmpty) {
    for (var i = 1; i <= steps; i++) {
      final point = start + (end - start) * i / steps;
      final value = f(point);
      if (!value.isFinite) {
        return const CandidateCrossing(null, 'numeric_failure');
      }
      final oriented = afterTransit
          ? prevValue >= 0 && value <= 0
          : prevValue <= 0 && value >= 0;
      if (oriented &&
          (value == 0 || prevValue == 0 || value.sign != prevValue.sign)) {
        brackets.add((prev, point));
      }
      prev = point;
      prevValue = value;
    }
  }
  if (brackets.isEmpty) {
    if (f(start).sign != f(end).sign) {
      return const CandidateCrossing(null, 'no_crossing_in_model');
    }
    // Search for the extremum nearest the threshold, even if both endpoints
    // and all coarse samples have the same sign. Grazing ties are ambiguous.
    final endpoint = f(start);
    final seekMinimum = endpoint > 0;
    var left = start;
    var right = end;
    for (var i = 0; i < 70; i++) {
      final a = left + (right - left) / 3;
      final b = right - (right - left) / 3;
      final fa = f(a), fb = f(b);
      if ((seekMinimum && fa < fb) || (!seekMinimum && fa > fb)) {
        right = b;
      } else {
        left = a;
      }
    }
    final extremum = (left + right) / 2;
    final value = f(extremum);
    if (!value.isFinite) {
      return const CandidateCrossing(null, 'numeric_failure');
    }
    if (value.abs() < 1e-10) {
      return const CandidateCrossing(null, 'grazing_ambiguous');
    }
    if (value.sign == endpoint.sign) {
      return const CandidateCrossing(null, 'no_crossing_in_model');
    }
    brackets.add(afterTransit ? (start, extremum) : (extremum, end));
  }
  final bracket = afterTransit ? brackets.first : brackets.last;
  var left = bracket.$1, right = bracket.$2;
  var leftValue = f(left);
  for (var i = 0; i < 50; i++) {
    final mid = (left + right) / 2;
    final middle = f(mid);
    if (middle.sign == leftValue.sign) {
      left = mid;
      leftValue = middle;
    } else {
      right = mid;
    }
  }
  return CandidateCrossing((left + right) * 12, 'crossing');
}

class CandidateCrossing {
  const CandidateCrossing(this.hour, this.status);
  final double? hour;
  final String status;
}
