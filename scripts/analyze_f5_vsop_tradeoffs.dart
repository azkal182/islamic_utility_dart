import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/topocentric_solar.dart';

import 'experiment_f5_vsop87.dart'
    show
        computeVsopState,
        estimateDeltaT,
        f3HoldoutPath,
        f4HoldoutPath,
        parseDate;

const elevationPath =
    'test/data/reference/astronomy/f3-jpl-elevation-diagnostic.json';
const polarPath = 'test/data/reference/astronomy/f4-polar-oracle.json';
const grazingPath = 'test/data/reference/astronomy/f4-near-grazing-oracle.json';

/// 3-point interpolated VSOP87D SolarTime (identical architecture to lib/'s SolarTime,
/// computing VSOP87D only 3 times per day: jd-1, jd, jd+1).
class InterpVsopSolarTime {
  InterpVsopSolarTime(DateTime date, this.observer)
    : julianDayValue = julianDay(date.year, date.month, date.day, 0),
      date = DateTime.utc(date.year, date.month, date.day) {
    s0 = computeVsopState(julianDayValue);
    sPrev = computeVsopState(julianDayValue - 1);
    sNext = computeVsopState(julianDayValue + 1);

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
  }

  final Coordinates observer;
  final DateTime date;
  final double julianDayValue;
  late final dynamic s0;
  late final dynamic sPrev;
  late final dynamic sNext;
  late double approxTransit;
  late double transit;

  double altitude(double fraction) {
    final phi = degreesToRadians(observer.latitude);
    final theta = unwindAngle(s0.gastDeg + 360.98564736629 * fraction);
    final ra = unwindAngle(
      interpolateAngles(s0.raDeg, sPrev.raDeg, sNext.raDeg, fraction)!,
    );
    final dec = degreesToRadians(
      interpolate(s0.decDeg, sPrev.decDeg, sNext.decDeg, fraction)!,
    );
    final radiusAu = interpolate(
      s0.radiusAu,
      sPrev.radiusAu,
      sNext.radiusAu,
      fraction,
    )!;
    final ha = degreesToRadians(theta + observer.longitude - ra);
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

  DateTime? crossing(double targetDeg, {required bool afterTransit}) {
    final res = solve(targetDeg, afterTransit: afterTransit);
    return res.hour == null ? null : _toUtc(res.hour!);
  }

  DateTime? asr({double shadowFactor = 1.0}) {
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
    return crossing(target, afterTransit: true);
  }
}

void checkJpl(String label, String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final records = raw['records'] as List<dynamic>;
  const eventNames = [
    'transit',
    'sunrise',
    'sunset',
    'asr_shafii',
    'fajr_18',
    'isha_17',
    'dhuha_4_5',
  ];
  final errs = {for (final e in eventNames) e: <double>[]};
  for (final item in records) {
    final rec = item as Map<String, dynamic>;
    final evs = rec['events_utc'] as Map<String, dynamic>;
    final coords = Coordinates(
      (rec['latitude'] as num).toDouble(),
      (rec['longitude'] as num).toDouble(),
    );
    final refTransit = DateTime.parse(evs['transit'] as String).toUtc();
    var d = DateTime.utc(refTransit.year, refTransit.month, refTransit.day);
    var s = InterpVsopSolarTime(d, coords);
    if (s.transitUtc.difference(refTransit).inHours.abs() > 12) {
      d = s.transitUtc.isAfter(refTransit)
          ? d.subtract(const Duration(days: 1))
          : d.add(const Duration(days: 1));
      s = InterpVsopSolarTime(d, coords);
    }
    final preds = {
      'transit': s.transitUtc,
      'sunrise': s.crossing(-0.833, afterTransit: false),
      'sunset': s.crossing(-0.833, afterTransit: true),
      'asr_shafii': s.asr(shadowFactor: 1.0),
      'fajr_18': s.crossing(-18.0, afterTransit: false),
      'isha_17': s.crossing(-17.0, afterTransit: true),
      'dhuha_4_5': s.crossing(4.5, afterTransit: false),
    };
    for (final e in eventNames) {
      final refIso = evs[e] as String?;
      final pred = preds[e];
      if (refIso == null || pred == null) continue;
      final ref = DateTime.parse(refIso).toUtc();
      errs[e]!.add(pred.difference(ref).inMicroseconds / 1e6);
    }
  }
  print(
    '\n--- 3-POINT INTERPOLATED VSOP87D ON $label (${records.length} cases) ---',
  );
  for (final e in eventNames) {
    final v = errs[e]!;
    final abs = v.map((x) => x.abs()).toList()..sort();
    final mae = abs.reduce((a, b) => a + b) / abs.length;
    final p95 = abs[(abs.length * 0.95).ceil() - 1];
    final maxE = abs.last;
    final bias = v.reduce((a, b) => a + b) / v.length;
    print(
      '${e.padRight(11)} | bias=${bias >= 0 ? '+' : ''}${bias.toStringAsFixed(3)}s '
      'MAE=${mae.toStringAsFixed(3)}s P95=${p95.toStringAsFixed(3)}s Max=${maxE.toStringAsFixed(3)}s',
    );
  }
}

void checkPolarGrazing(String label, String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final records = (raw['records'] ?? raw['cases']) as List<dynamic>;
  var totalEvents = 0;
  var availMismatches = 0;
  var solverErrors = 0;
  for (final item in records) {
    final rec = item as Map<String, dynamic>;
    final d = parseDate(rec['date'] as String);
    final coords = Coordinates(
      (rec['latitude'] as num).toDouble(),
      (rec['longitude'] as num? ?? 0.0).toDouble(),
    );
    final s = InterpVsopSolarTime(d, coords);
    final evs = rec['events'] as Map<String, dynamic>;
    const targets = <(String, double, bool)>[
      ('sunrise', -50 / 60, false),
      ('sunset', -50 / 60, true),
      ('fajr_18', -18.0, false),
      ('isha_17', -17.0, true),
    ];
    for (final (key, deg, after) in targets) {
      if (!evs.containsKey(key)) continue;
      totalEvents++;
      final oracleAvail =
          (evs[key] as Map<String, dynamic>)['time_utc'] != null;
      final res = s.solve(deg, afterTransit: after);
      if (res.status == 'numeric_failure' ||
          res.status == 'grazing_ambiguous') {
        solverErrors++;
      }
      final predAvail = res.hour != null;
      if (predAvail != oracleAvail) {
        availMismatches++;
        print(
          '  MISMATCH [$label]: ${rec['date']} lat=${coords.latitude} $key oracle=$oracleAvail pred=$predAvail (${res.status})',
        );
      }
    }
  }
  print(
    '$label: $totalEvents events, avail_mismatches=$availMismatches, solver_errors=$solverErrors',
  );
}

void benchmark365() {
  print('\n--- 365-DAY PERFORMANCE BENCHMARK (5 runs each) ---');
  const coords = Coordinates(-6.58879, 110.674333, elevation: 26);
  final start = DateTime.utc(2026, 1, 1);

  List<double> measure(String name, void Function() fn) {
    fn(); // warmup
    final samples = <double>[];
    for (var r = 0; r < 5; r++) {
      final sw = Stopwatch()..start();
      fn();
      sw.stop();
      samples.add(sw.elapsedMicroseconds / 1000.0);
    }
    samples.sort();
    print(
      '${name.padRight(34)} | median=${samples[2].toStringAsFixed(2)} ms | runs=${samples.map((x) => x.toStringAsFixed(1)).join(", ")}',
    );
    return samples;
  }

  measure('Current F4 PrayerTimes (365d)', () {
    for (var i = 0; i < 365; i++) {
      PrayerTimes(
        date: start.add(Duration(days: i)),
        coordinates: coords,
        calculationParameters: CalculationMethod.lfnu.parameters,
        precision: true,
      );
    }
  });

  measure('InterpVsopSolarTime x3+7ev (365d)', () {
    for (var i = 0; i < 365; i++) {
      final d = start.add(Duration(days: i));
      final s = InterpVsopSolarTime(d, coords);
      final h = -(50.0 + 1.76 * math.sqrt(26.0)) / 60.0;
      s.crossing(-20.0, afterTransit: false);
      s.crossing(h, afterTransit: false);
      s.crossing(4.5, afterTransit: false);
      s.asr(shadowFactor: 1.0);
      s.crossing(h, afterTransit: true);
      s.crossing(-18.0, afterTransit: true);
    }
  });
}

void checkDeltaTContinuity() {
  print('\n--- DELTA T POLYNOMIAL CONTINUITY CHECK ---');
  for (final y in [1900, 1985, 1986, 2004, 2005, 2026, 2049, 2050, 2100]) {
    final j = julianDay(y, 1, 1, 0);
    print('  year=$y: dT=${estimateDeltaT(j).toStringAsFixed(2)}s');
  }
}

void main() {
  checkJpl('F3 HOLDOUT', f3HoldoutPath);
  checkJpl('F4 HOLDOUT', f4HoldoutPath);
  print('\n--- POLAR & NEAR-GRAZING SAFETY ---');
  checkPolarGrazing('F4 POLAR ORACLE', polarPath);
  checkPolarGrazing('F4 NEAR-GRAZING ORACLE', grazingPath);
  benchmark365();
  checkDeltaTContinuity();
}
