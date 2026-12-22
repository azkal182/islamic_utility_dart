import 'dart:math' as math;

import 'package:islamic_utility/src/core/astronomy.dart';

// Compact VSOP87D Earth heliocentric longitude (29 terms: L0..L5) and latitude
// (6 terms: B0..B1) from Meeus Appendix III / NREL SPA Table A4.2.
const _l0 = <(double, double, double)>[
  (175347046.0, 0.0, 0.0),
  (3341656.0, 4.6692568, 6283.0758500),
  (34894.0, 4.6261000, 12566.1517000),
  (3497.0, 2.7441000, 5753.3849000),
  (3418.0, 2.8289000, 3.5231000),
  (3136.0, 3.6277000, 77713.7715000),
  (2676.0, 4.4181000, 7860.4194000),
  (2343.0, 6.1352000, 3930.2097000),
  (1324.0, 0.7425000, 11506.7698000),
  (1273.0, 2.0371000, 529.6910000),
  (1199.0, 1.1096000, 1577.3435000),
  (990.0, 5.2330000, 5884.9270000),
  (902.0, 2.0450000, 26.2980000),
  (857.0, 3.5080000, 398.1490000),
  (780.0, 1.1790000, 5223.6940000),
  (753.0, 2.5330000, 5507.5530000),
  (505.0, 4.5830000, 18849.2280000),
  (492.0, 4.2050000, 775.5230000),
  (357.0, 2.9200000, 0.0670000),
  (317.0, 5.8490000, 11790.6290000),
];
const _l1 = <(double, double, double)>[
  (628331966747.0, 0.0, 0.0),
  (206059.0, 2.678235, 6283.07585),
  (4303.0, 2.6351, 12566.1517),
  (425.0, 1.590, 3.523),
];
const _l2 = <(double, double, double)>[
  (52919.0, 0.0, 0.0),
  (8720.0, 1.0721, 6283.0758),
  (309.0, 0.867, 12566.152),
];
const _l3 = <(double, double, double)>[(289.0, 5.844, 6283.076)];
const _l4 = <(double, double, double)>[(114.0, 3.142, 0.0)];
const _l5 = <(double, double, double)>[(1.0, 3.14, 0.0)];

const _b0 = <(double, double, double)>[
  (280.0, 3.199, 84334.662),
  (102.0, 5.422, 5507.553),
  (80.0, 3.88, 5223.69),
  (44.0, 3.70, 2352.87),
  (32.0, 4.00, 1577.34),
];
const _b1 = <(double, double, double)>[(9.0, 3.90, 5507.55)];

double _sumTerms(List<(double, double, double)> terms, double tau) {
  var total = 0.0;
  for (final t in terms) {
    total += t.$1 * math.cos(t.$2 + t.$3 * tau);
  }
  return total;
}

/// Piecewise Espenak & Meeus (2006) polynomial approximation for
/// Delta T = TT - UT1 in seconds (1800..2150+; small step differences remain
/// at segment boundaries).
/// UTC is approximated as UT1 (|UT1 - UTC| <= 0.9s is not tabulated).
double espenakMeeusDeltaT(double jdUt) {
  final y = 2000.0 + (jdUt - 2451545.0) / 365.25;
  if (y >= 1800 && y < 1860) {
    final t = y - 1800.0;
    return 13.72 -
        0.332447 * t +
        0.0068612 * t * t +
        0.0041116 * math.pow(t, 3) -
        0.00037436 * math.pow(t, 4) +
        0.0000121272 * math.pow(t, 5) -
        0.0000001699 * math.pow(t, 6) +
        0.000000000875 * math.pow(t, 7);
  }
  if (y >= 1860 && y < 1900) {
    final t = y - 1860.0;
    return 7.62 +
        0.5737 * t -
        0.251754 * t * t +
        0.01680668 * math.pow(t, 3) -
        0.0004473624 * math.pow(t, 4) +
        math.pow(t, 5) / 233174.0;
  }
  if (y >= 1900 && y < 1920) {
    final t = y - 1900.0;
    return -2.79 +
        1.494119 * t -
        0.0598939 * t * t +
        0.0061966 * math.pow(t, 3) -
        0.000197 * math.pow(t, 4);
  }
  if (y >= 1920 && y < 1941) {
    final t = y - 1920.0;
    return 21.20 + 0.84493 * t - 0.076100 * t * t + 0.0020936 * math.pow(t, 3);
  }
  if (y >= 1941 && y < 1961) {
    final t = y - 1950.0;
    return 29.07 + 0.407 * t - t * t / 233.0 + math.pow(t, 3) / 2547.0;
  }
  if (y >= 1961 && y < 1986) {
    final t = y - 1975.0;
    return 45.45 + 1.067 * t - t * t / 260.0 - math.pow(t, 3) / 718.0;
  }
  if (y >= 1986 && y < 2005) {
    final t = y - 2000.0;
    return 63.86 +
        0.3345 * t -
        0.060374 * t * t +
        0.0017275 * math.pow(t, 3) +
        0.000651814 * math.pow(t, 4) +
        0.00002373599 * math.pow(t, 5);
  }
  if (y >= 2005 && y < 2050) {
    final t = y - 2000.0;
    return 62.92 + 0.32217 * t + 0.005589 * t * t;
  }
  if (y >= 2050 && y < 2150) {
    final u = (y - 1820.0) / 100.0;
    return -20.0 + 32.0 * u * u - 0.5628 * (2150.0 - y);
  }
  final u = (y - 1820.0) / 100.0;
  return -20.0 + 32.0 * u * u;
}

/// Apparent geocentric solar coordinates computed with compact VSOP87D (29 L
/// terms, 6 B terms), 4-term Meeus nutation approximation, distance-dependent
/// aberration (-20.4898"/R), and Espenak & Meeus Delta T.
SolarCoordinates vsop87SolarCoordinates(double jdUt) {
  final deltaT = espenakMeeusDeltaT(jdUt);
  final tUt = julianCentury(jdUt);
  final jdTt = jdUt + deltaT / 86400.0;
  final tTt = julianCentury(jdTt);
  final tau = tTt / 10.0;

  final lRad =
      (_sumTerms(_l0, tau) +
          _sumTerms(_l1, tau) * tau +
          _sumTerms(_l2, tau) * tau * tau +
          _sumTerms(_l3, tau) * tau * tau * tau +
          _sumTerms(_l4, tau) * tau * tau * tau * tau +
          _sumTerms(_l5, tau) * tau * tau * tau * tau * tau) /
      1e8;
  final bRad = (_sumTerms(_b0, tau) + _sumTerms(_b1, tau) * tau) / 1e8;

  final lEarthDeg = unwindAngle(radiansToDegrees(lRad));
  final thetaSunDeg = unwindAngle(lEarthDeg + 180.0);
  final betaSunDeg = -radiansToDegrees(bRad);

  final m = meanSolarAnomaly(tTt);
  final e = 0.016708634 - tTt * (0.000042037 + 0.0000001267 * tTt);
  final c = solarEquationOfTheCenter(tTt, m);
  final radiusAu =
      (1.000001018 * (1 - e * e)) / (1 + e * math.cos(degreesToRadians(m + c)));

  // 4-term Meeus nutation approximation applied consistently across longitude,
  // obliquity, and apparent sidereal time.
  final l0Mean = meanSolarLongitude(tTt);
  final lp = meanLunarLongitude(tTt);
  final omega = ascendingLunarNodeLongitude(tTt);
  final dPsi = nutationInLongitude(tTt, l0Mean, lp, omega);
  final dEps = nutationInObliquity(tTt, l0Mean, lp, omega);
  final eps0 = meanObliquityOfTheEcliptic(tTt);
  final epsRad = degreesToRadians(eps0 + dEps);

  final aberrDeg = -20.4898 / (3600.0 * radiusAu);
  final lamRad = degreesToRadians(unwindAngle(thetaSunDeg + dPsi + aberrDeg));
  final betaRad = degreesToRadians(betaSunDeg);

  final raDeg = unwindAngle(
    radiansToDegrees(
      math.atan2(
        math.sin(lamRad) * math.cos(epsRad) -
            math.tan(betaRad) * math.sin(epsRad),
        math.cos(lamRad),
      ),
    ),
  );
  final decDeg = radiansToDegrees(
    math.asin(
      math.sin(betaRad) * math.cos(epsRad) +
          math.cos(betaRad) * math.sin(epsRad) * math.sin(lamRad),
    ),
  );

  final theta0 = meanSiderealTime(tUt);
  final gastDeg = unwindAngle(theta0 + dPsi * math.cos(epsRad));

  return SolarCoordinates.fromValues(
    declination: decDeg,
    rightAscension: raDeg,
    apparentSiderealTime: gastDeg,
    radiusAu: radiusAu,
  );
}
