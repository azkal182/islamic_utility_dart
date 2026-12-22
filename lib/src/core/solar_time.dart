import 'dart:math' as math;

import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/topocentric_solar.dart';
import 'package:islamic_utility/src/core/vsop87_solar.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:islamic_utility/src/models/solar_observer_model.dart';

class SolarTime {
  SolarTime(
    DateTime date,
    Coordinates coordinates, {
    this.observerModel = SolarObserverModel.topocentric,
  }) : observer = coordinates,
       julianDayValue = julianDay(date.year, date.month, date.day, 0),
       date = DateTime.utc(date.year, date.month, date.day) {
    if (observerModel == SolarObserverModel.topocentric) {
      solar = vsop87SolarCoordinates(julianDayValue);
      prevSolar = vsop87SolarCoordinates(julianDayValue - 1);
      nextSolar = vsop87SolarCoordinates(julianDayValue + 1);
    } else {
      solar = SolarCoordinates(julianDayValue);
      prevSolar = SolarCoordinates(julianDayValue - 1);
      nextSolar = SolarCoordinates(julianDayValue + 1);
    }

    approxTransit = approximateTransit(
      observer.longitude,
      solar.apparentSiderealTime,
      solar.rightAscension,
    );
    // Keep the branch close to the longitude's mean solar noon. Near the
    // Date Line normalizing to [0, 1) otherwise jumps between adjacent days.
    final expectedNoon = 0.5 - observer.longitude / 360;
    approxTransit += (expectedNoon - approxTransit).roundToDouble();

    transit = correctedTransit(
      approxTransit,
      observer.longitude,
      solar.apparentSiderealTime,
      solar.rightAscension,
      prevSolar.rightAscension,
      nextSolar.rightAscension,
    );

    final signedDip = observer.elevation == 0
        ? 0.0
        : observer.elevation.sign * 1.76 * math.sqrt(observer.elevation.abs());
    horizonAltitude = -(50 + signedDip) / 60.0;
    sunrise = canReachAltitude(horizonAltitude, afterTransit: false)
        ? hourAngle(horizonAltitude, false)
        : transit - 6.0;

    sunset = canReachAltitude(horizonAltitude, afterTransit: true)
        ? hourAngle(horizonAltitude, true)
        : transit + 6.0;
  }

  final Coordinates observer;
  final SolarObserverModel observerModel;
  final DateTime date;
  final double julianDayValue;
  late final double horizonAltitude;

  late SolarCoordinates solar;
  late SolarCoordinates prevSolar;
  late SolarCoordinates nextSolar;
  late double approxTransit;
  late double transit;
  late double sunrise;
  late double sunset;
  final Map<(double, bool), double> _crossingCache = {};

  double hourAngle(double angle, bool afterTransit) {
    if (observerModel == SolarObserverModel.topocentric) {
      return _crossingCache.putIfAbsent((angle, afterTransit), () {
        final result = solveTopocentric(
          this,
          angle,
          afterTransit: afterTransit,
        );
        if (result.status == 'numeric_failure' ||
            result.status == 'grazing_ambiguous') {
          throw StateError('Topocentric solar solver: ${result.status}');
        }
        return result.hour ?? double.nan;
      });
    }
    return correctedHourAngle(
      approxTransit,
      angle,
      observer,
      afterTransit,
      solar.apparentSiderealTime,
      solar.rightAscension,
      prevSolar.rightAscension,
      nextSolar.rightAscension,
      solar.declination,
      prevSolar.declination,
      nextSolar.declination,
    );
  }

  /// Whether the Sun reaches [altitude] on this date at this latitude.
  ///
  /// This lets the prayer engine select its high-latitude fallback instead of
  /// treating an unreachable twilight angle as a real event near transit.
  bool canReachAltitude(double altitude, {required bool afterTransit}) {
    return hourAngle(altitude, afterTransit).isFinite;
  }

  /// Solar-center altitude for [shadowLength] at Asr.
  double afternoonAltitude(
    double shadowLength, {
    bool useUtcMidnightDeclination = false,
  }) {
    if (!shadowLength.isFinite || shadowLength <= 0) return double.nan;
    if (observerModel == SolarObserverModel.topocentric) {
      final transitAltitude = topocentricAltitude(this, transit / 24);
      if (!transitAltitude.isFinite) {
        throw StateError('Topocentric solar transit altitude is not finite.');
      }
      if (transitAltitude <= 0) return double.nan;
    }
    final declinationAtTransit = useUtcMidnightDeclination
        ? solar.declination
        : interpolate(
            solar.declination,
            prevSolar.declination,
            nextSolar.declination,
            approxTransit,
          )!;
    final tangent = (observer.latitude - declinationAtTransit).abs();
    final inverse = shadowLength + math.tan(degreesToRadians(tangent));
    return radiansToDegrees(math.atan(1.0 / inverse));
  }

  double afternoon(double shadowLength) {
    return hourAngle(afternoonAltitude(shadowLength), true);
  }
}
