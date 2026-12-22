import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/topocentric_solar.dart';

const jeparaPath =
    'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
const bangsriPath = 'test/data/reference/lfnu/bangsri-2026.json';
const f3HoldoutPath = 'test/data/reference/astronomy/f3-jpl-holdout.json';
const f4HoldoutPath =
    'test/data/reference/astronomy/f4-topocentric-holdout.json';

// Compact VSOP87D Earth heliocentric longitude terms (NREL SPA Table A4.2 / Meeus Appendix III).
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

/// Espenak & Meeus polynomial approximation for Delta T (TT - UT1) in seconds.
double estimateDeltaT(double jdUt) {
  final year = 2000.0 + (jdUt - 2451545.0) / 365.25;
  if (year >= 2005 && year < 2050) {
    final t = year - 2000.0;
    return 62.92 + 0.32217 * t + 0.005589 * t * t;
  }
  if (year >= 1986 && year < 2005) {
    final t = year - 2000.0;
    return 63.86 +
        0.3345 * t -
        0.060374 * t * t +
        0.0017275 * t * t * t +
        0.000651814 * math.pow(t, 4) +
        0.00002373599 * math.pow(t, 5);
  }
  final t = (year - 1820.0) / 100.0;
  return -20.0 + 32.0 * t * t;
}

class VsopSolarState {
  VsopSolarState({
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

VsopSolarState computeVsopState(double jdUt) {
  final deltaT = estimateDeltaT(jdUt);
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

  return VsopSolarState(
    raDeg: raDeg,
    decDeg: decDeg,
    gastDeg: gastDeg,
    radiusAu: radiusAu,
  );
}

double vsopAltitude(
  double jd0,
  double fraction,
  Coordinates observer, {
  bool topocentric = true,
}) {
  final st = computeVsopState(jd0 + fraction);
  final phi = degreesToRadians(observer.latitude);
  final dec = degreesToRadians(st.decDeg);
  final ha = degreesToRadians(st.gastDeg + observer.longitude - st.raDeg);
  if (!topocentric) {
    return radiansToDegrees(
      math.asin(
        math.sin(phi) * math.sin(dec) +
            math.cos(phi) * math.cos(dec) * math.cos(ha),
      ),
    );
  }
  final parallax = degreesToRadians(8.794 / (3600.0 * st.radiusAu));
  final u = math.atan(0.99664719 * math.tan(phi));
  final x = math.cos(u) + observer.elevation / 6378140.0 * math.cos(phi);
  final y =
      0.99664719 * math.sin(u) + observer.elevation / 6378140.0 * math.sin(phi);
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

class VsopDaySchedule {
  VsopDaySchedule(this.date, this.observer, {this.topocentric = true}) {
    final jd0 = julianDay(date.year, date.month, date.day, 0);
    // Solve exact transit via 4 Newton steps around expected noon
    var m = 0.5 - observer.longitude / 360.0;
    for (var i = 0; i < 4; i++) {
      final st = computeVsopState(jd0 + m);
      final h = quadrantShiftAngle(st.gastDeg + observer.longitude - st.raDeg);
      m -= h / 360.0;
    }
    transitFrac = m;
    transitUtc = _toUtc(m);

    final signedDip = observer.elevation == 0
        ? 0.0
        : observer.elevation.sign * 1.76 * math.sqrt(observer.elevation.abs());
    horizonDeg = -(50.0 + signedDip) / 60.0;
    _jd0 = jd0;
  }

  final DateTime date;
  final Coordinates observer;
  final bool topocentric;
  late final double _jd0;
  late final double transitFrac;
  late final DateTime transitUtc;
  late final double horizonDeg;

  DateTime _toUtc(double frac) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).add(Duration(microseconds: (frac * 86400.0 * 1e6).round()));

  DateTime? crossing(double targetDeg, {required bool afterTransit}) {
    final start = afterTransit ? transitFrac : transitFrac - 0.5;
    final end = afterTransit ? transitFrac + 0.5 : transitFrac;
    final res = searchCandidateCrossing(
      start,
      end,
      (f) =>
          vsopAltitude(_jd0, f, observer, topocentric: topocentric) - targetDeg,
      afterTransit: afterTransit,
    );
    if (res.hour == null) return null;
    return _toUtc(res.hour! / 24.0);
  }

  DateTime? asr({double shadowFactor = 1.0}) {
    final st = computeVsopState(_jd0 + transitFrac);
    final tangent = (observer.latitude - st.decDeg).abs();
    final alt = radiansToDegrees(
      math.atan(1.0 / (shadowFactor + math.tan(degreesToRadians(tangent)))),
    );
    return crossing(alt, afterTransit: true);
  }
}

DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

DateTime sourceClockToUtc(DateTime date, String clock, Duration offset) {
  final p = clock.split(':').map(int.parse).toList();
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
    p[0],
    p[1],
  ).subtract(offset);
}

void evalJplFixture(String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final records = raw['records'] as List<dynamic>;
  print('\n================================================================');
  print('JPL ORACLE: $path (${records.length} cases)');
  print('================================================================');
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
    // Pick the UTC date whose transit is closest to refTransit
    final d = DateTime.utc(refTransit.year, refTransit.month, refTransit.day);
    var sched = VsopDaySchedule(d, coords, topocentric: true);
    if (sched.transitUtc.difference(refTransit).inHours.abs() > 12) {
      final altD = sched.transitUtc.isAfter(refTransit)
          ? d.subtract(const Duration(days: 1))
          : d.add(const Duration(days: 1));
      sched = VsopDaySchedule(altD, coords, topocentric: true);
    }

    final preds = <String, DateTime?>{
      'transit': sched.transitUtc,
      'sunrise': sched.crossing(-0.833, afterTransit: false),
      'sunset': sched.crossing(-0.833, afterTransit: true),
      'asr_shafii': sched.asr(shadowFactor: 1.0),
      'fajr_18': sched.crossing(-18.0, afterTransit: false),
      'isha_17': sched.crossing(-17.0, afterTransit: true),
      'dhuha_4_5': sched.crossing(4.5, afterTransit: false),
    };
    for (final e in eventNames) {
      final refIso = evs[e] as String?;
      final pred = preds[e];
      if (refIso == null || pred == null) continue;
      final ref = DateTime.parse(refIso).toUtc();
      errs[e]!.add(pred.difference(ref).inMicroseconds / 1e6);
    }
  }
  for (final e in eventNames) {
    final v = errs[e]!;
    final abs = v.map((x) => x.abs()).toList()..sort();
    final bias = v.reduce((a, b) => a + b) / v.length;
    final mae = abs.reduce((a, b) => a + b) / abs.length;
    final p95 = abs[(abs.length * 0.95).ceil() - 1];
    final maxE = abs.last;
    print(
      '${e.padRight(11)} | n=${v.length.toString().padLeft(2)} | '
      'bias=${bias >= 0 ? '+' : ''}${bias.toStringAsFixed(3)}s | '
      'MAE=${mae.toStringAsFixed(3)}s | P95=${p95.toStringAsFixed(3)}s | Max=${maxE.toStringAsFixed(3)}s',
    );
  }
}

void evalLfnu(String name, String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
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

  print('\n================================================================');
  print('LFNU DATASET: $name (${records.length} days) — F4 vs VSOP87D+dT');
  print('================================================================');

  for (final variant in ['F4_baseline_topo', 'VSOP87D_topo', 'VSOP87D_geo']) {
    final events = [
      'imsak',
      'fajr',
      'sunrise',
      'duha',
      'dhuhr',
      'asr',
      'maghrib',
      'isha',
    ];
    final mis = {for (final e in events) e: 0};
    final early = {for (final e in events) e: 0};
    final late = {for (final e in events) e: 0};
    var diagMis = 0;
    var holdMis = 0;

    final ramadanMap = <DateTime, bool>{
      for (final item in records)
        parseDate((item as Map)['date'] as String): item['is_ramadan'] as bool,
    };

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

      Map<String, DateTime> eff;
      if (variant == 'F4_baseline_topo') {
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
      } else {
        final vs = VsopDaySchedule(
          d,
          coords,
          topocentric: variant == 'VSOP87D_topo',
        );
        final fajr = vs.crossing(-20.0, afterTransit: false)!;
        final maghrib = vs
            .crossing(vs.horizonDeg, afterTransit: true)!
            .add(Duration(minutes: isRam ? 1 : 0));
        eff = {
          'imsak': fajr.subtract(const Duration(minutes: 10)),
          'fajr': fajr,
          'sunrise': vs.crossing(vs.horizonDeg, afterTransit: false)!,
          'duha': vs.crossing(4.5, afterTransit: false)!,
          'dhuhr': vs.transitUtc.add(const Duration(minutes: 1)),
          'asr': vs.asr(shadowFactor: 1.0)!,
          'maghrib': maghrib,
          'isha': vs.crossing(-18.0, afterTransit: true)!,
        };
      }

      for (final e in events) {
        final pol = e == 'sunrise'
            ? PrayerTimeRounding.nearestMinute
            : PrayerTimeRounding.upToMinute;
        final disp = roundPrayerTime(eff[e]!, pol);
        final src = sourceClockToUtc(d, clocks[e]!, wib);
        final diff = disp.difference(src).inMinutes;
        if (diff != 0) {
          mis[e] = mis[e]! + 1;
          if (diff < 0) {
            early[e] = early[e]! + 1;
          } else {
            late[e] = late[e]! + 1;
          }
          if (isHold) {
            holdMis++;
          } else {
            diagMis++;
          }
        }
      }
    }

    final tot = mis.values.reduce((a, b) => a + b);
    final nonAsr = tot - mis['asr']!;
    final nonAsrE = early.entries
        .where((e) => e.key != 'asr')
        .fold(0, (s, e) => s + e.value);
    final nonAsrL = late.entries
        .where((e) => e.key != 'asr')
        .fold(0, (s, e) => s + e.value);
    final detail = events.map((e) => '$e:${mis[e]}').join(' ');
    print(
      '${variant.padRight(17)} | tot=${tot.toString().padLeft(3)} (diag=$diagMis, hold=$holdMis) '
      '| nonAsr=${nonAsr.toString().padLeft(2)} [E=$nonAsrE L=$nonAsrL] | $detail',
    );
  }
}

void main() {
  evalJplFixture(f3HoldoutPath);
  evalJplFixture(f4HoldoutPath);
  evalLfnu('JEPARA', jeparaPath);
  evalLfnu('BANGSRI', bangsriPath);
}
