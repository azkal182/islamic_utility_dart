import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/core/topocentric_solar.dart';

import 'reference_time_comparison.dart';

const jeparaPath =
    'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
const bangsriPath = 'test/data/reference/lfnu/bangsri-2026.json';
const f3HoldoutPath = 'test/data/reference/astronomy/f3-jpl-holdout.json';
const f4HoldoutPath =
    'test/data/reference/astronomy/f4-topocentric-holdout.json';
const f5UnseenPath = 'test/data/reference/astronomy/f5-unseen-jpl-holdout.json';
const elevationPath =
    'test/data/reference/astronomy/f3-jpl-elevation-diagnostic.json';
const civilTransitsPath =
    'test/data/reference/astronomy/f1-civil-transits.json';
const jpl2026Path = 'test/data/reference/astronomy/jpl-de421-2026.json';
const polarPath = 'test/data/reference/astronomy/f4-polar-oracle.json';
const grazingPath = 'test/data/reference/astronomy/f4-near-grazing-oracle.json';

// Compact VSOP87D Earth heliocentric longitude terms (29 terms) and latitude
// terms (6 terms) from Meeus Appendix III / NREL SPA Table A4.2.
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

/// Complete piecewise Espenak & Meeus (2006) polynomial for Delta T = TT - UT1
/// in seconds (continuous across 1800..2150+).
/// Note: UTC is approximated as UT1 (|UT1 - UTC| <= 0.9s is not tabulated).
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

class FrozenVsopState {
  const FrozenVsopState({
    required this.raDeg,
    required this.decDeg,
    required this.gastDeg,
    required this.radiusAu,
  });

  final double raDeg;
  final double decDeg;
  final double gastDeg;
  final double radiusAu;
}

/// Computes apparent geocentric solar RA, Dec, GAST, and Earth-Sun distance
/// using compact VSOP87D (29 L terms, 6 B terms), 4-term Meeus nutation
/// approximation, distance-dependent aberration (-20.4898"/R), and Espenak-
/// Meeus Delta T.
FrozenVsopState computeFrozenVsopState(double jdUt) {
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

  // 4-term Meeus nutation approximation (consistent across longitude,
  // obliquity, and sidereal time).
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

  return FrozenVsopState(
    raDeg: raDeg,
    decDeg: decDeg,
    gastDeg: gastDeg,
    radiusAu: radiusAu,
  );
}

class FrozenVsopSolarTime {
  FrozenVsopSolarTime(DateTime date, this.observer, {this.topocentric = true})
    : julianDayValue = julianDay(date.year, date.month, date.day, 0),
      date = DateTime.utc(date.year, date.month, date.day) {
    s0 = computeFrozenVsopState(julianDayValue);
    sPrev = computeFrozenVsopState(julianDayValue - 1);
    sNext = computeFrozenVsopState(julianDayValue + 1);

    approxTransit = approximateTransit(
      observer.longitude,
      s0.gastDeg,
      s0.raDeg,
    );
    final expectedNoon = 0.5 - observer.longitude / 360.0;
    approxTransit += (expectedNoon - approxTransit).roundToDouble();

    transit = correctedTransit(
      approxTransit,
      observer.longitude,
      s0.gastDeg,
      s0.raDeg,
      sPrev.raDeg,
      sNext.raDeg,
    );

    final signedDip = observer.elevation == 0
        ? 0.0
        : observer.elevation.sign * 1.76 * math.sqrt(observer.elevation.abs());
    horizonDeg = -(50.0 + signedDip) / 60.0;
  }

  final Coordinates observer;
  final bool topocentric;
  final DateTime date;
  final double julianDayValue;
  late final FrozenVsopState s0;
  late final FrozenVsopState sPrev;
  late final FrozenVsopState sNext;
  late double approxTransit;
  late double transit;
  late double horizonDeg;

  double altitude(double fraction) {
    final phi = degreesToRadians(observer.latitude);
    final theta = unwindAngle(s0.gastDeg + 360.98564736629 * fraction);
    final ra = unwindAngle(
      interpolateAngles(s0.raDeg, sPrev.raDeg, sNext.raDeg, fraction)!,
    );
    final dec = degreesToRadians(
      interpolate(s0.decDeg, sPrev.decDeg, sNext.decDeg, fraction)!,
    );
    final ha = degreesToRadians(theta + observer.longitude - ra);
    if (!topocentric) {
      return radiansToDegrees(
        math.asin(
          math.sin(phi) * math.sin(dec) +
              math.cos(phi) * math.cos(dec) * math.cos(ha),
        ),
      );
    }
    final radiusAu = interpolate(
      s0.radiusAu,
      sPrev.radiusAu,
      sNext.radiusAu,
      fraction,
    )!;
    final parallax = degreesToRadians(8.794 / (3600.0 * radiusAu));
    final u = math.atan(0.99664719 * math.tan(phi));
    final x = math.cos(u) + observer.elevation / 6378140.0 * math.cos(phi);
    final y =
        0.99664719 * math.sin(u) +
        observer.elevation / 6378140.0 * math.sin(phi);
    final deltaRa = math.atan2(
      -x * math.sin(parallax) * math.sin(ha),
      math.cos(dec) - x * math.sin(parallax) * math.cos(ha),
    );
    final corrDec = math.atan2(
      (math.sin(dec) - y * math.sin(parallax)) * math.cos(deltaRa),
      math.cos(dec) - x * math.sin(parallax) * math.cos(ha),
    );
    final corrHa = ha - deltaRa;
    return radiansToDegrees(
      math.asin(
        math.sin(phi) * math.sin(corrDec) +
            math.cos(phi) * math.cos(corrDec) * math.cos(corrHa),
      ),
    );
  }

  DateTime _toUtc(double hours) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).add(Duration(microseconds: (hours * 3600.0 * 1e6).round()));

  DateTime get transitUtc => _toUtc(transit);

  CandidateCrossing solve(double targetDeg, {required bool afterTransit}) {
    final start = afterTransit ? approxTransit : approxTransit - 0.5;
    final end = afterTransit ? approxTransit + 0.5 : approxTransit;
    return searchCandidateCrossing(
      start,
      end,
      (f) => altitude(f) - targetDeg,
      afterTransit: afterTransit,
    );
  }

  CandidateCrossing solveAsr({double shadowFactor = 1.0}) {
    final transitAlt = altitude(transit / 24.0);
    if (!transitAlt.isFinite) {
      return const CandidateCrossing(null, 'numeric_failure');
    }
    if (transitAlt <= 0) {
      return const CandidateCrossing(null, 'no_crossing_in_model');
    }
    final decT = interpolate(
      s0.decDeg,
      sPrev.decDeg,
      sNext.decDeg,
      approxTransit,
    )!;
    final tangent = (observer.latitude - decT).abs();
    final target = radiansToDegrees(
      math.atan(1.0 / (shadowFactor + math.tan(degreesToRadians(tangent)))),
    );
    return solve(target, afterTransit: true);
  }
}

class EventMetricAccumulator {
  int total = 0;
  int matchedAvailable = 0;
  int matchedUnavailable = 0;
  int oracleOnlyAvailable = 0;
  int candidateOnlyAvailable = 0;
  int missingRequiredKeys = 0;
  int solverErrors = 0;
  int dateMismatches = 0;
  final List<double> signedErrorsSec = [];

  void recordMissingKey() {
    total++;
    missingRequiredKeys++;
  }

  void record({
    required DateTime? oracleUtc,
    required DateTime? candidateUtc,
    required String? solverStatus,
    bool civilDateMismatch = false,
  }) {
    total++;
    if (civilDateMismatch) {
      dateMismatches++;
    }
    if (solverStatus == 'numeric_failure' ||
        solverStatus == 'grazing_ambiguous') {
      solverErrors++;
    }
    if (oracleUtc == null && candidateUtc == null) {
      matchedUnavailable++;
      return;
    }
    if (oracleUtc != null && candidateUtc == null) {
      oracleOnlyAvailable++;
      return;
    }
    if (oracleUtc == null && candidateUtc != null) {
      candidateOnlyAvailable++;
      return;
    }
    matchedAvailable++;
    if (!civilDateMismatch &&
        candidateUtc!.difference(oracleUtc!).inSeconds.abs() > 3600) {
      dateMismatches++;
    }
    signedErrorsSec.add(
      candidateUtc!.difference(oracleUtc!).inMicroseconds / 1e6,
    );
  }

  Map<String, Object?> toJson() {
    if (signedErrorsSec.isEmpty) {
      return {
        'total': total,
        'matched_available': matchedAvailable,
        'matched_unavailable': matchedUnavailable,
        'oracle_only_available': oracleOnlyAvailable,
        'candidate_only_available': candidateOnlyAvailable,
        'missing_required_keys': missingRequiredKeys,
        'solver_errors': solverErrors,
        'date_mismatches': dateMismatches,
      };
    }
    final abs = signedErrorsSec.map((x) => x.abs()).toList()..sort();
    final bias =
        signedErrorsSec.reduce((a, b) => a + b) / signedErrorsSec.length;
    final mae = abs.reduce((a, b) => a + b) / abs.length;
    final p95 = abs[(abs.length * 0.95).ceil() - 1];
    return {
      'total': total,
      'matched_available': matchedAvailable,
      'matched_unavailable': matchedUnavailable,
      'oracle_only_available': oracleOnlyAvailable,
      'candidate_only_available': candidateOnlyAvailable,
      'missing_required_keys': missingRequiredKeys,
      'solver_errors': solverErrors,
      'date_mismatches': dateMismatches,
      'bias_sec': double.parse(bias.toStringAsFixed(4)),
      'mae_sec': double.parse(mae.toStringAsFixed(4)),
      'p95_sec': double.parse(p95.toStringAsFixed(4)),
      'max_sec': double.parse(abs.last.toStringAsFixed(4)),
    };
  }
}

DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

/// Independently selects the solar day whose own transit falls inside the
/// civil-day window [winStart, winEnd), without peeking at any oracle timestamp.
({FrozenVsopSolarTime solar, bool inCivilWindow}) selectSolarTimeForCivilWindow(
  DateTime civilDate,
  DateTime winStart,
  DateTime winEnd,
  Coordinates coords, {
  bool topocentric = true,
}) {
  for (final offset in [0, -1, 1]) {
    final cand = FrozenVsopSolarTime(
      civilDate.add(Duration(days: offset)),
      coords,
      topocentric: topocentric,
    );
    final t = cand.transitUtc;
    if (!t.isBefore(winStart) && t.isBefore(winEnd)) {
      return (solar: cand, inCivilWindow: true);
    }
  }
  return (
    solar: FrozenVsopSolarTime(civilDate, coords, topocentric: topocentric),
    inCivilWindow: false,
  );
}

Map<String, Object?> evaluateStandardJplFixture(
  String label,
  String path, {
  required List<String> requiredEvents,
}) {
  final file = File(path);
  final bytes = file.readAsBytesSync();
  final raw = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final records = raw['records'] as List<dynamic>;
  final acc = {for (final e in requiredEvents) e: EventMetricAccumulator()};
  var civilWindowMisses = 0;

  for (final item in records) {
    final rec = item as Map<String, dynamic>;
    final evs = rec['events_utc'] as Map<String, dynamic>;
    final win = rec['civil_window_utc'] as Map<String, dynamic>;
    final winStart = DateTime.parse(win['start'] as String).toUtc();
    final winEnd = DateTime.parse(win['end'] as String).toUtc();
    final civilDate = parseDate(rec['date'] as String);
    final coords = Coordinates(
      (rec['latitude'] as num).toDouble(),
      (rec['longitude'] as num).toDouble(),
      elevation: (rec['elevation_m'] as num? ?? 0).toDouble(),
    );
    final selected = selectSolarTimeForCivilWindow(
      civilDate,
      winStart,
      winEnd,
      coords,
      topocentric: true,
    );
    if (!selected.inCivilWindow) {
      civilWindowMisses++;
    }
    final s = selected.solar;
    final horizonDeg = (rec['horizon_degrees'] as num?)?.toDouble() ?? -0.833;

    void check(String key, CandidateCrossing? res, {DateTime? directUtc}) {
      if (!requiredEvents.contains(key)) return;
      if (!evs.containsKey(key)) {
        acc[key]!.recordMissingKey();
        return;
      }
      final refIso = evs[key] as String?;
      final oracleUtc = refIso == null ? null : DateTime.parse(refIso).toUtc();
      final candUtc =
          directUtc ?? (res?.hour == null ? null : s._toUtc(res!.hour!));
      acc[key]!.record(
        oracleUtc: oracleUtc,
        candidateUtc: candUtc,
        solverStatus: res?.status,
        civilDateMismatch: !selected.inCivilWindow,
      );
    }

    check('transit', null, directUtc: s.transitUtc);
    check('sunrise', s.solve(horizonDeg, afterTransit: false));
    check('sunset', s.solve(horizonDeg, afterTransit: true));
    check('asr_shafii', s.solveAsr(shadowFactor: 1.0));
    check('fajr_18', s.solve(-18.0, afterTransit: false));
    check('isha_17', s.solve(-17.0, afterTransit: true));
    check('dhuha_4_5', s.solve(4.5, afterTransit: false));
  }

  print(
    '\n=== $label (${records.length} records, independent civil-window selection, civilWindowMisses=$civilWindowMisses) ===',
  );
  final outEvents = <String, Object?>{};
  for (final e in requiredEvents) {
    final m = acc[e]!.toJson();
    outEvents[e] = m;
    print(
      '${e.padRight(11)} | tot=${m['total']} ok=${m['matched_available']} unavail=${m['matched_unavailable']} '
      'miss(O=${m['oracle_only_available']},C=${m['candidate_only_available']}) missingKey=${m['missing_required_keys']} err=${m['solver_errors']} dMis=${m['date_mismatches']} '
      '| bias=${m['bias_sec']}s MAE=${m['mae_sec']}s P95=${m['p95_sec']}s Max=${m['max_sec']}s',
    );
  }
  return {
    'path': path,
    'sha256': sha256.convert(bytes).toString(),
    'records': records.length,
    'required_events': requiredEvents,
    'civil_window_misses': civilWindowMisses,
    'events': outEvents,
  };
}

Map<String, Object?> evaluateCivilTransits() {
  final file = File(civilTransitsPath);
  final bytes = file.readAsBytesSync();
  final raw = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final records = raw['records'] as List<dynamic>;
  final acc = EventMetricAccumulator();
  var civilWindowMisses = 0;

  for (final item in records) {
    final rec = item as Map<String, dynamic>;
    final coords = Coordinates(
      (rec['latitude'] as num).toDouble(),
      (rec['longitude'] as num).toDouble(),
    );
    final civilDate = parseDate(rec['date'] as String);
    final winStart = DateTime.parse(rec['start_utc'] as String).toUtc();
    final winEnd = DateTime.parse(rec['end_utc'] as String).toUtc();
    final selected = selectSolarTimeForCivilWindow(
      civilDate,
      winStart,
      winEnd,
      coords,
      topocentric: true,
    );
    if (!selected.inCivilWindow) civilWindowMisses++;
    final refTransit = DateTime.parse(rec['transit_utc'] as String).toUtc();
    acc.record(
      oracleUtc: refTransit,
      candidateUtc: selected.solar.transitUtc,
      solverStatus: null,
      civilDateMismatch: !selected.inCivilWindow,
    );
  }
  final m = acc.toJson();
  print(
    '\n=== F1 CIVIL TRANSITS (${records.length} records, independent civil-window selection, civilWindowMisses=$civilWindowMisses) ===',
  );
  print(
    'transit     | tot=${m['total']} ok=${m['matched_available']} dMis=${m['date_mismatches']} '
    '| bias=${m['bias_sec']}s MAE=${m['mae_sec']}s P95=${m['p95_sec']}s Max=${m['max_sec']}s',
  );
  return {
    'path': civilTransitsPath,
    'sha256': sha256.convert(bytes).toString(),
    'records': records.length,
    'civil_window_misses': civilWindowMisses,
    'transit': m,
  };
}

Map<String, Object?> evaluatePolarOrGrazing(String label, String path) {
  final file = File(path);
  final bytes = file.readAsBytesSync();
  final raw = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final records = raw['records'] as List<dynamic>;
  const targets = <(String, double, bool)>[
    ('sunrise', -50 / 60, false),
    ('sunset', -50 / 60, true),
    ('fajr_18', -18.0, false),
    ('isha_17', -17.0, true),
  ];
  final acc = EventMetricAccumulator();
  for (final item in records) {
    final rec = item as Map<String, dynamic>;
    final d = parseDate(rec['date'] as String);
    final coords = Coordinates(
      (rec['latitude'] as num).toDouble(),
      (rec['longitude'] as num? ?? 0.0).toDouble(),
    );
    final s = FrozenVsopSolarTime(d, coords, topocentric: true);
    final evs = rec['events'] as Map<String, dynamic>;
    for (final (key, deg, after) in targets) {
      if (!evs.containsKey(key)) continue;
      final iso = (evs[key] as Map<String, dynamic>)['time_utc'] as String?;
      final oracleUtc = iso == null ? null : DateTime.parse(iso).toUtc();
      final res = s.solve(deg, afterTransit: after);
      final candUtc = res.hour == null ? null : s._toUtc(res.hour!);
      acc.record(
        oracleUtc: oracleUtc,
        candidateUtc: candUtc,
        solverStatus: res.status,
      );
    }
  }
  final m = acc.toJson();
  print('\n=== $label (${records.length} records) ===');
  print(
    'all_events  | tot=${m['total']} ok=${m['matched_available']} unavail=${m['matched_unavailable']} '
    'miss(O=${m['oracle_only_available']},C=${m['candidate_only_available']}) err=${m['solver_errors']} dMis=${m['date_mismatches']} '
    '| MAE=${m['mae_sec']}s Max=${m['max_sec']}s',
  );
  return {
    'path': path,
    'sha256': sha256.convert(bytes).toString(),
    'records': records.length,
    'summary': m,
  };
}

Map<String, Object?> evaluateLfnuDataset(String name, String path) {
  final file = File(path);
  final bytes = file.readAsBytesSync();
  final raw = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
  final isJepara = name == 'JEPARA';
  final coords = isJepara
      ? Coordinates(
          ((raw['metadata']['coordinates'] as Map)['latitude'] as num)
              .toDouble(),
          ((raw['metadata']['coordinates'] as Map)['longitude'] as num)
              .toDouble(),
          elevation: (raw['metadata']['elevation_m'] as num).toDouble(),
        )
      : Coordinates(
          ((raw['location'] as Map)['latitude'] as num).toDouble(),
          ((raw['location'] as Map)['longitude'] as num).toDouble(),
          elevation: ((raw['location'] as Map)['elevation_m'] as num)
              .toDouble(),
        );
  final records = raw['records'] as List<dynamic>;
  const wib = Duration(hours: 7);
  const events = [
    'imsak',
    'fajr',
    'sunrise',
    'duha',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
  ];
  const roundingModes = ['B00_nearest', 'diagnostic_up', 'diagnostic_mixed'];
  const variants = [
    'F4_meeus_topo_reference',
    'active_PrayerTimes_topo',
    'F5_vsop87_3pt_topo',
    'F5_vsop87_3pt_geo',
  ];

  final ramadanMap = <DateTime, bool>{
    for (final item in records)
      parseDate((item as Map)['date'] as String): item['is_ramadan'] as bool,
  };

  print('\n================================================================');
  print('LFNU $name (${records.length} days) — ALL ROUNDING MODES SEPARATELY');
  print('================================================================');

  final out = <String, Object?>{};
  for (final variant in variants) {
    final modeResults = <String, Map<String, Object?>>{};
    final misByMode = {
      for (final m in roundingModes) m: {for (final e in events) e: 0},
    };
    final diagByMode = {for (final m in roundingModes) m: 0};
    final holdByMode = {for (final m in roundingModes) m: 0};
    final dateMisByMode = {for (final m in roundingModes) m: 0};
    final unavailByMode = {for (final m in roundingModes) m: 0};

    for (final item in records) {
      final rec = item as Map<String, dynamic>;
      final d = parseDate(rec['date'] as String);
      final isRam = rec['is_ramadan'] as bool;
      final isHold =
          isJepara && d.year == 2027 && (d.month <= 4 || d.month == 9);
      final clocks = isJepara
          ? {
              'imsak': rec['imsak'] as String,
              'fajr': rec['fajr'] as String,
              'sunrise': rec['sunrise'] as String,
              'duha': rec['duha'] as String,
              'dhuhr': rec['dhuhr'] as String,
              'asr': rec['asr'] as String,
              'maghrib': rec['maghrib'] as String,
              'isha': rec['isha'] as String,
            }
          : {
              'imsak': rec['times_wib']['imsak'] as String,
              'fajr': rec['times_wib']['fajr'] as String,
              'sunrise': rec['times_wib']['sunrise'] as String,
              'duha': rec['times_wib']['dhuha'] as String,
              'dhuhr': rec['times_wib']['dhuhr'] as String,
              'asr': rec['times_wib']['asr'] as String,
              'maghrib': rec['times_wib']['maghrib'] as String,
              'isha': rec['times_wib']['isha'] as String,
            };

      Map<String, DateTime?> eff;
      if (variant == 'active_PrayerTimes_topo') {
        final pt = PrayerTimes(
          date: d,
          coordinates: coords,
          calculationParameters: CalculationMethod.lfnu.parameters,
          precision: true,
          isRamadanOn: (x) => ramadanMap[x] ?? false,
          civilDayWindow: (x) => CivilDayWindow(
            start: x.subtract(wib),
            end: x.add(const Duration(hours: 17)),
          ),
        );
        eff = {
          'imsak': pt.effectiveTimeForPrayer(Prayer.imsak),
          'fajr': pt.effectiveTimeForPrayer(Prayer.fajr),
          'sunrise': pt.effectiveTimeForPrayer(Prayer.sunrise),
          'duha': pt.effectiveTimeForPrayer(Prayer.dhuha),
          'dhuhr': pt.effectiveTimeForPrayer(Prayer.dhuhr),
          'asr': pt.effectiveTimeForPrayer(Prayer.asr),
          'maghrib': pt.effectiveTimeForPrayer(Prayer.maghrib),
          'isha': pt.effectiveTimeForPrayer(Prayer.isha),
        };
      } else if (variant == 'F4_meeus_topo_reference') {
        // Explicit F4 Meeus Ch. 25 + topocentric reference independent of active lib/
        final jd0 = julianDay(d.year, d.month, d.day, 0);
        final s0 = SolarCoordinates(jd0);
        final sPrev = SolarCoordinates(jd0 - 1);
        final sNext = SolarCoordinates(jd0 + 1);
        var approx = approximateTransit(
          coords.longitude,
          s0.apparentSiderealTime,
          s0.rightAscension,
        );
        final expNoon = 0.5 - coords.longitude / 360.0;
        approx += (expNoon - approx).roundToDouble();
        final transitH = correctedTransit(
          approx,
          coords.longitude,
          s0.apparentSiderealTime,
          s0.rightAscension,
          sPrev.rightAscension,
          sNext.rightAscension,
        );
        final signedDip = coords.elevation == 0
            ? 0.0
            : coords.elevation.sign * 1.76 * math.sqrt(coords.elevation.abs());
        final hDeg = -(50.0 + signedDip) / 60.0;
        double meeusTopoAlt(double frac) {
          final phi = degreesToRadians(coords.latitude);
          final theta = unwindAngle(
            s0.apparentSiderealTime + 360.985647 * frac,
          );
          final ra = unwindAngle(
            interpolateAngles(
              s0.rightAscension,
              sPrev.rightAscension,
              sNext.rightAscension,
              frac,
            )!,
          );
          final dec = degreesToRadians(
            interpolate(
              s0.declination,
              sPrev.declination,
              sNext.declination,
              frac,
            )!,
          );
          final ha = degreesToRadians(theta + coords.longitude - ra);
          final c = julianCentury(jd0 + frac);
          final m = meanSolarAnomaly(c);
          final e = 0.016708634 - c * (0.000042037 + 0.0000001267 * c);
          final ta = degreesToRadians(m + solarEquationOfTheCenter(c, m));
          final rAu = (1.000001018 * (1 - e * e)) / (1 + e * math.cos(ta));
          final px = degreesToRadians(8.794 / (3600.0 * rAu));
          final u = math.atan(0.99664719 * math.tan(phi));
          final x = math.cos(u) + coords.elevation / 6378140.0 * math.cos(phi);
          final y =
              0.99664719 * math.sin(u) +
              coords.elevation / 6378140.0 * math.sin(phi);
          final dRa = math.atan2(
            -x * math.sin(px) * math.sin(ha),
            math.cos(dec) - x * math.sin(px) * math.cos(ha),
          );
          final cDec = math.atan2(
            (math.sin(dec) - y * math.sin(px)) * math.cos(dRa),
            math.cos(dec) - x * math.sin(px) * math.cos(ha),
          );
          final cHa = ha - dRa;
          return radiansToDegrees(
            math.asin(
              math.sin(phi) * math.sin(cDec) +
                  math.cos(phi) * math.cos(cDec) * math.cos(cHa),
            ),
          );
        }

        DateTime? solveMeeus(double target, {required bool after}) {
          final st = after ? approx : approx - 0.5;
          final en = after ? approx + 0.5 : approx;
          final res = searchCandidateCrossing(
            st,
            en,
            (f) => meeusTopoAlt(f) - target,
            afterTransit: after,
          );
          if (res.hour == null) return null;
          return DateTime.utc(
            d.year,
            d.month,
            d.day,
          ).add(Duration(microseconds: (res.hour! * 3600.0 * 1e6).round()));
        }

        final decT = interpolate(
          s0.declination,
          sPrev.declination,
          sNext.declination,
          approx,
        )!;
        final asrAlt = radiansToDegrees(
          math.atan(
            1.0 /
                (1.0 +
                    math.tan(degreesToRadians((coords.latitude - decT).abs()))),
          ),
        );
        final fajr = solveMeeus(-20.0, after: false);
        final mg = solveMeeus(
          hDeg,
          after: true,
        )?.add(Duration(minutes: isRam ? 1 : 0));
        eff = {
          'imsak': fajr?.subtract(const Duration(minutes: 10)),
          'fajr': fajr,
          'sunrise': solveMeeus(hDeg, after: false),
          'duha': solveMeeus(4.5, after: false),
          'dhuhr': DateTime.utc(d.year, d.month, d.day)
              .add(Duration(microseconds: (transitH * 3600.0 * 1e6).round()))
              .add(const Duration(minutes: 1)),
          'asr': solveMeeus(asrAlt, after: true),
          'maghrib': mg,
          'isha': solveMeeus(-18.0, after: true),
        };
      } else {
        final vs = FrozenVsopSolarTime(
          d,
          coords,
          topocentric: variant == 'F5_vsop87_3pt_topo',
        );
        final fajrR = vs.solve(-20.0, afterTransit: false);
        final srR = vs.solve(vs.horizonDeg, afterTransit: false);
        final duhaR = vs.solve(4.5, afterTransit: false);
        final asrR = vs.solveAsr(shadowFactor: 1.0);
        final mgR = vs.solve(vs.horizonDeg, afterTransit: true);
        final ishaR = vs.solve(-18.0, afterTransit: true);
        final fajr = fajrR.hour == null ? null : vs._toUtc(fajrR.hour!);
        final mg = mgR.hour == null
            ? null
            : vs._toUtc(mgR.hour!).add(Duration(minutes: isRam ? 1 : 0));
        eff = {
          'imsak': fajr?.subtract(const Duration(minutes: 10)),
          'fajr': fajr,
          'sunrise': srR.hour == null ? null : vs._toUtc(srR.hour!),
          'duha': duhaR.hour == null ? null : vs._toUtc(duhaR.hour!),
          'dhuhr': vs.transitUtc.add(const Duration(minutes: 1)),
          'asr': asrR.hour == null ? null : vs._toUtc(asrR.hour!),
          'maghrib': mg,
          'isha': ishaR.hour == null ? null : vs._toUtc(ishaR.hour!),
        };
      }

      for (final mode in roundingModes) {
        for (final e in events) {
          final time = eff[e];
          if (time == null) {
            unavailByMode[mode] = unavailByMode[mode]! + 1;
            continue;
          }
          final pol =
              mode == 'B00_nearest' ||
                  (mode == 'diagnostic_mixed' && e == 'sunrise')
              ? PrayerTimeRounding.nearestMinute
              : PrayerTimeRounding.upToMinute;
          final disp = roundPrayerTime(time, pol);
          final cmp = compareReferenceTime(
            actualUtc: disp,
            sourceDate: d,
            sourceClock: clocks[e]!,
            utcOffset: wib,
          );
          if (cmp.dateMismatch) {
            dateMisByMode[mode] = dateMisByMode[mode]! + 1;
          }
          if (!cmp.dateAndMinuteMatch) {
            misByMode[mode]![e] = misByMode[mode]![e]! + 1;
            if (isHold) {
              holdByMode[mode] = holdByMode[mode]! + 1;
            } else {
              diagByMode[mode] = diagByMode[mode]! + 1;
            }
          }
        }
      }
    }

    for (final mode in roundingModes) {
      final tot = misByMode[mode]!.values.reduce((a, b) => a + b);
      final nonAsr = tot - misByMode[mode]!['asr']!;
      modeResults[mode] = {
        'total_mismatch': tot,
        'diagnostic_mismatch': diagByMode[mode],
        'holdout_mismatch': holdByMode[mode],
        'non_asr_mismatch': nonAsr,
        'date_mismatches': dateMisByMode[mode],
        'unavailable': unavailByMode[mode],
        'per_event': misByMode[mode],
      };
      final detail = events.map((e) => '$e:${misByMode[mode]![e]}').join(' ');
      print(
        '${variant.padRight(23)} | ${mode.padRight(16)} | tot=${tot.toString().padLeft(4)} '
        '(diag=${diagByMode[mode].toString().padLeft(4)}, hold=${holdByMode[mode].toString().padLeft(3)}) '
        '| nonAsr=${nonAsr.toString().padLeft(4)} | $detail',
      );
    }
    out[variant] = modeResults;
  }

  return {
    'path': path,
    'sha256': sha256.convert(bytes).toString(),
    'days': records.length,
    'variants': out,
  };
}

Map<String, Object?> checkDeltaTContinuity() {
  print('\n=== DELTA T (ESPENAK-MEEUS 2006) CONTINUITY CHECK ===');
  final checkpoints = <double>[
    1800,
    1859.99,
    1860.0,
    1899.99,
    1900.0,
    1919.99,
    1920.0,
    1940.99,
    1941.0,
    1960.99,
    1961.0,
    1985.99,
    1986.0,
    2004.99,
    2005.0,
    2026.0,
    2049.99,
    2050.0,
    2100.0,
    2149.99,
    2150.0,
  ];
  final values = <String, double>{};
  for (final y in checkpoints) {
    final jd = 2451545.0 + (y - 2000.0) * 365.25;
    final dt = espenakMeeusDeltaT(jd);
    values[y.toStringAsFixed(2)] = double.parse(dt.toStringAsFixed(3));
    print(
      '  year=${y.toStringAsFixed(2).padLeft(7)} -> dT=${dt.toStringAsFixed(3)}s',
    );
  }
  return values;
}

Map<String, Object?> runBenchmark() {
  print('\n=== 365-DAY BENCHMARK (5 runs, median ms) ===');
  const coords = Coordinates(-6.58879, 110.674333, elevation: 26);
  final start = DateTime.utc(2026, 1, 1);

  Map<String, Object?> measure(String label, void Function() fn) {
    fn(); // warmup
    final runs = <double>[];
    for (var i = 0; i < 5; i++) {
      final sw = Stopwatch()..start();
      fn();
      sw.stop();
      runs.add(
        double.parse((sw.elapsedMicroseconds / 1000.0).toStringAsFixed(3)),
      );
    }
    final sorted = [...runs]..sort();
    print(
      '${label.padRight(42)} | median=${sorted[2].toStringAsFixed(2)} ms | runs=$runs',
    );
    return {'median_ms': sorted[2], 'runs_ms': runs};
  }

  final activePt = measure('Active PrayerTimes (365d)', () {
    for (var i = 0; i < 365; i++) {
      PrayerTimes(
        date: start.add(Duration(days: i)),
        coordinates: coords,
        calculationParameters: CalculationMethod.lfnu.parameters,
        precision: true,
      );
    }
  });

  // Equivalent apple-to-apple solar-core benchmark: both construct 3 solar
  // objects per day (prev, curr, next) and solve the same 8 crossings.
  final activeSolar = measure('Active SolarTime (3-day equiv, 365d)', () {
    for (var i = 0; i < 365; i++) {
      final d = start.add(Duration(days: i));
      final prev = SolarTime(d.subtract(const Duration(days: 1)), coords);
      final curr = SolarTime(d, coords);
      final next = SolarTime(d.add(const Duration(days: 1)), coords);
      curr.hourAngle(-20.0, false);
      curr.hourAngle(curr.horizonAltitude, false);
      curr.hourAngle(4.5, false);
      curr.afternoon(1.0);
      curr.hourAngle(curr.horizonAltitude, true);
      curr.hourAngle(-18.0, true);
      prev.hourAngle(-18.0, true);
      next.hourAngle(-20.0, false);
    }
  });

  final f5Solar = measure('F5 FrozenVsopSolarTime (3-day equiv, 365d)', () {
    for (var i = 0; i < 365; i++) {
      final d = start.add(Duration(days: i));
      final prev = FrozenVsopSolarTime(
        d.subtract(const Duration(days: 1)),
        coords,
      );
      final curr = FrozenVsopSolarTime(d, coords);
      final next = FrozenVsopSolarTime(d.add(const Duration(days: 1)), coords);
      curr.solve(-20.0, afterTransit: false);
      curr.solve(curr.horizonDeg, afterTransit: false);
      curr.solve(4.5, afterTransit: false);
      curr.solveAsr(shadowFactor: 1.0);
      curr.solve(curr.horizonDeg, afterTransit: true);
      curr.solve(-18.0, afterTransit: true);
      prev.solve(-18.0, afterTransit: true);
      next.solve(-20.0, afterTransit: false);
    }
  });

  return {
    'note':
        'active_prayer_times and active_solar_core reflect the currently checked-out lib/ engine (see engine_source_sha256); use scripts/benchmark_engine.dart across commits/branches for full PrayerTimes comparisons.',
    'active_prayer_times_365d': activePt,
    'active_solar_core_3day_equiv_365d': activeSolar,
    'f5_vsop87_solar_core_3day_equiv_365d': f5Solar,
  };
}

void main() {
  const outPath = 'doc/audit/f5/f5_vsop87_validation.json';
  Directory('doc/audit/f5').createSync(recursive: true);

  const sevenEvents = [
    'transit',
    'sunrise',
    'sunset',
    'asr_shafii',
    'fajr_18',
    'isha_17',
    'dhuha_4_5',
  ];
  const threeElevationEvents = ['transit', 'sunrise', 'sunset'];

  final libFiles =
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final engineHasher = <int>[];
  for (final f in libFiles) {
    engineHasher.addAll(utf8.encode('${f.path.replaceAll('\\', '/')}\n'));
    engineHasher.addAll(f.readAsBytesSync());
  }
  final gitBranch = Process.runSync('git', [
    'rev-parse',
    '--abbrev-ref',
    'HEAD',
  ]);
  final gitHead = Process.runSync('git', ['rev-parse', 'HEAD']);

  final report = <String, Object?>{
    'candidate_id': 'f5-vsop87d-3pt-4term-nutation-espenak-dt-v3',
    'active_git_branch': gitBranch.exitCode == 0
        ? (gitBranch.stdout as String).trim()
        : 'unavailable',
    'active_git_head': gitHead.exitCode == 0
        ? (gitHead.stdout as String).trim()
        : 'unavailable',
    'active_engine_source_sha256': sha256.convert(engineHasher).toString(),
    'script_sha256': sha256
        .convert(File(Platform.script.toFilePath()).readAsBytesSync())
        .toString(),
    'model_description': {
      'solar_ephemeris':
          'Compact VSOP87D Earth heliocentric longitude (29 terms: L0..L5) and latitude (6 terms: B0..B1), evaluated at 3 daily points (jd-1, jd, jd+1) with quadratic interpolation.',
      'nutation': '4-term Meeus nutation approximation (dPsi, dEps).',
      'aberration': 'Distance-dependent aberration (-20.4898 arcsec / R).',
      'time_scale':
          'UTC approximated as UT1 (|UT1 - UTC| <= 0.9s not tabulated); TT = UT1 + Delta T via piecewise Espenak & Meeus (2006) polynomial.',
      'observer_correction':
          'NREL-style topocentric parallax and WGS84 ellipsoid flattening.',
    },
    'delta_t_continuity': checkDeltaTContinuity(),
    'astronomical_fixtures': {
      'f3_jpl_holdout': evaluateStandardJplFixture(
        'F3 JPL HOLDOUT',
        f3HoldoutPath,
        requiredEvents: sevenEvents,
      ),
      'f4_topocentric_holdout': evaluateStandardJplFixture(
        'F4 TOPOCENTRIC HOLDOUT',
        f4HoldoutPath,
        requiredEvents: sevenEvents,
      ),
      if (File(f5UnseenPath).existsSync())
        'f5_unseen_jpl_holdout': evaluateStandardJplFixture(
          'F5 UNSEEN JPL HOLDOUT (1995-2040, 5-3640m)',
          f5UnseenPath,
          requiredEvents: sevenEvents,
        ),
      'f3_elevation_diagnostic': evaluateStandardJplFixture(
        'F3 ELEVATION DIAGNOSTIC (0-3000m)',
        elevationPath,
        requiredEvents: threeElevationEvents,
      ),
      'f1_civil_transits': evaluateCivilTransits(),
      'f4_polar_oracle': evaluatePolarOrGrazing('F4 POLAR ORACLE', polarPath),
      'f4_near_grazing_oracle': evaluatePolarOrGrazing(
        'F4 NEAR-GRAZING ORACLE',
        grazingPath,
      ),
    },
    'lfnu_comparisons': {
      'jepara': evaluateLfnuDataset('JEPARA', jeparaPath),
      'bangsri': evaluateLfnuDataset('BANGSRI', bangsriPath),
    },
    'performance_benchmark': runBenchmark(),
  };

  File(outPath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  print('\nWrote frozen validation report to $outPath');
}
