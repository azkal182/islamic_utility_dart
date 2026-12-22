import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/core/topocentric_solar.dart';

const jeparaPath =
    'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
const bangsriPath = 'test/data/reference/lfnu/bangsri-2026.json';
const jplPath = 'test/data/reference/astronomy/jpl-de421-2026.json';

const eventOrder = <Prayer>[
  Prayer.imsak,
  Prayer.fajr,
  Prayer.sunrise,
  Prayer.dhuha,
  Prayer.dhuhr,
  Prayer.asr,
  Prayer.maghrib,
  Prayer.isha,
];

String eventName(Prayer p) => switch (p) {
  Prayer.imsak => 'imsak',
  Prayer.fajr => 'fajr',
  Prayer.sunrise => 'sunrise',
  Prayer.dhuha => 'duha',
  Prayer.dhuhr => 'dhuhr',
  Prayer.asr => 'asr',
  Prayer.maghrib => 'maghrib',
  Prayer.isha => 'isha',
  _ => p.name,
};

DateTime parseDate(String s) {
  final p = s.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

DateTime sourceClockToUtc(DateTime date, String clock, Duration utcOffset) {
  final p = clock.split(':').map(int.parse).toList();
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
    p[0],
    p[1],
  ).subtract(utcOffset);
}

DateTime floorMinute(DateTime instant) {
  final u = instant.toUtc();
  return DateTime.utc(u.year, u.month, u.day, u.hour, u.minute);
}

DateTime roundWithPolicy(DateTime instant, String policy) {
  final u = instant.toUtc();
  switch (policy) {
    case 'floor':
      return floorMinute(u);
    case 'nearest':
      return roundPrayerTime(u, PrayerTimeRounding.nearestMinute);
    case 'ceil':
      return roundPrayerTime(u, PrayerTimeRounding.upToMinute);
    case 'ceil_whole_sec':
      final truncSec = DateTime.utc(
        u.year,
        u.month,
        u.day,
        u.hour,
        u.minute,
        u.second,
      );
      return roundPrayerTime(truncSec, PrayerTimeRounding.upToMinute);
    case 'nearest_whole_sec':
      final truncSec = DateTime.utc(
        u.year,
        u.month,
        u.day,
        u.hour,
        u.minute,
        u.second,
      );
      return roundPrayerTime(truncSec, PrayerTimeRounding.nearestMinute);
    default:
      throw ArgumentError('Unknown rounding policy: $policy');
  }
}

class DayRecord {
  DayRecord({
    required this.dateStr,
    required this.date,
    required this.isRamadan,
    required this.isHoldout,
    required this.sourceClocks,
  });

  final String dateStr;
  final DateTime date;
  final bool isRamadan;
  final bool isHoldout;
  final Map<Prayer, String> sourceClocks;
}

class Dataset {
  Dataset({
    required this.name,
    required this.coordinates,
    required this.displayHorizonDeg,
    required this.records,
  });

  final String name;
  final Coordinates coordinates;
  final double displayHorizonDeg;
  final List<DayRecord> records;
}

Dataset loadJepara() {
  final raw =
      jsonDecode(File(jeparaPath).readAsStringSync()) as Map<String, dynamic>;
  final meta = raw['metadata'] as Map<String, dynamic>;
  final loc = meta['coordinates'] as Map<String, dynamic>;
  final coords = Coordinates(
    (loc['latitude'] as num).toDouble(),
    (loc['longitude'] as num).toDouble(),
    elevation: (meta['elevation_m'] as num).toDouble(),
  );
  final records = <DayRecord>[];
  for (final item in raw['records'] as List<dynamic>) {
    final m = item as Map<String, dynamic>;
    final d = parseDate(m['date'] as String);
    final isHoldout = d.year == 2027 && (d.month <= 4 || d.month == 9);
    records.add(
      DayRecord(
        dateStr: m['date'] as String,
        date: d,
        isRamadan: m['is_ramadan'] as bool,
        isHoldout: isHoldout,
        sourceClocks: {
          Prayer.imsak: m['imsak'] as String,
          Prayer.fajr: m['fajr'] as String,
          Prayer.sunrise: m['sunrise'] as String,
          Prayer.dhuha: m['duha'] as String,
          Prayer.dhuhr: m['dhuhr'] as String,
          Prayer.asr: m['asr'] as String,
          Prayer.maghrib: m['maghrib'] as String,
          Prayer.isha: m['isha'] as String,
        },
      ),
    );
  }
  return Dataset(
    name: 'jepara',
    coordinates: coords,
    displayHorizonDeg: -59 / 60.0, // -0.983333333333...
    records: records,
  );
}

Dataset loadBangsri() {
  final raw =
      jsonDecode(File(bangsriPath).readAsStringSync()) as Map<String, dynamic>;
  final loc = raw['location'] as Map<String, dynamic>;
  final coords = Coordinates(
    (loc['latitude'] as num).toDouble(),
    (loc['longitude'] as num).toDouble(),
    elevation: (loc['elevation_m'] as num).toDouble(),
  );
  final records = <DayRecord>[];
  for (final item in raw['records'] as List<dynamic>) {
    final m = item as Map<String, dynamic>;
    final t = m['times_wib'] as Map<String, dynamic>;
    final d = parseDate(m['date'] as String);
    records.add(
      DayRecord(
        dateStr: m['date'] as String,
        date: d,
        isRamadan: m['is_ramadan'] as bool,
        isHoldout: false,
        sourceClocks: {
          Prayer.imsak: t['imsak'] as String,
          Prayer.fajr: t['fajr'] as String,
          Prayer.sunrise: t['sunrise'] as String,
          Prayer.dhuha: t['dhuha'] as String,
          Prayer.dhuhr: t['dhuhr'] as String,
          Prayer.asr: t['asr'] as String,
          Prayer.maghrib: t['maghrib'] as String,
          Prayer.isha: t['isha'] as String,
        },
      ),
    );
  }
  return Dataset(
    name: 'bangsri',
    coordinates: coords,
    displayHorizonDeg: -64 / 60.0, // -1.066666666667...
    records: records,
  );
}

CivilDayWindow jakartaWindow(DateTime date) => CivilDayWindow(
  start: date.subtract(const Duration(hours: 7)),
  end: date.add(const Duration(hours: 17)),
);

Map<String, double> quantStats(List<double> values) {
  final sorted = [...values]..sort();
  double q(double p) {
    if (sorted.isEmpty) return double.nan;
    final idx = ((sorted.length - 1) * p).round();
    return sorted[idx];
  }

  final mean = sorted.reduce((a, b) => a + b) / sorted.length;
  return {
    'min': sorted.first,
    'p05': q(0.05),
    'p25': q(0.25),
    'p50': q(0.50),
    'p75': q(0.75),
    'p95': q(0.95),
    'max': sorted.last,
    'mean': mean,
  };
}

/// Bennett (1982) atmospheric refraction in degrees for true altitude hDeg (deg).
/// At standard 1010 mbar, 10 C: R = 1.02 / tan(h + 10.3/(h + 5.11)) arcmin.
double bennettRefractionDeg(double hDeg) {
  final arg = degreesToRadians(hDeg + 10.3 / (hDeg + 5.11));
  return (1.02 / math.tan(arg)) / 60.0;
}

/// Solve custom Asr candidate using SolarTime directly. Returns null if unreachable.
DateTime? solveCustomAsr(
  SolarTime solar,
  String mode, {
  double shadowLength = 1.0,
}) {
  final lat = solar.observer.latitude;
  double? hour;
  switch (mode) {
    case 'current_topo':
      final alt = solar.afternoonAltitude(shadowLength);
      if (!alt.isFinite) return null;
      hour = solar.hourAngle(alt, true);
      if (!hour.isFinite) return null;
      break;
    case 'geocentric_legacy':
      final geo = SolarTime(
        solar.date,
        solar.observer,
        observerModel: SolarObserverModel.geocentricLegacy,
      );
      final alt = geo.afternoonAltitude(shadowLength);
      if (!alt.isFinite) return null;
      hour = geo.hourAngle(alt, true);
      if (!hour.isFinite) return null;
      break;
    case 'iter_decl':
      // Solve topocentricAltitude(t) - atan(1 / (s + tan(|lat - decl(t)|))) = 0
      final start = solar.approxTransit;
      final end = solar.approxTransit + 0.5;
      double f(double frac) {
        final decl = interpolate(
          solar.solar.declination,
          solar.prevSolar.declination,
          solar.nextSolar.declination,
          frac,
        )!;
        final tangent = (lat - decl).abs();
        final target = radiansToDegrees(
          math.atan(1.0 / (shadowLength + math.tan(degreesToRadians(tangent)))),
        );
        return topocentricAltitude(solar, frac) - target;
      }
      hour = searchCandidateCrossing(start, end, f, afterTransit: true).hour;
      if (hour == null || !hour.isFinite) return null;
      break;
    case 'topo_transit_alt':
      final hTransit = topocentricAltitude(solar, solar.transit / 24.0);
      if (!hTransit.isFinite || hTransit <= 0) return null;
      final zTransit = (90.0 - hTransit).abs();
      final target = radiansToDegrees(
        math.atan(1.0 / (shadowLength + math.tan(degreesToRadians(zTransit)))),
      );
      hour = solveTopocentric(solar, target, afterTransit: true).hour;
      if (hour == null || !hour.isFinite) return null;
      break;
    case 'refraction_bennett':
      final baseTarget = solar.afternoonAltitude(shadowLength);
      if (!baseTarget.isFinite) return null;
      // Apparent altitude = baseTarget => geometric altitude = baseTarget - R
      final geomTarget = baseTarget - bennettRefractionDeg(baseTarget);
      hour = solveTopocentric(solar, geomTarget, afterTransit: true).hour;
      if (hour == null || !hour.isFinite) return null;
      break;
    case 'iter_decl_refraction':
      final start = solar.approxTransit;
      final end = solar.approxTransit + 0.5;
      double f(double frac) {
        final decl = interpolate(
          solar.solar.declination,
          solar.prevSolar.declination,
          solar.nextSolar.declination,
          frac,
        )!;
        final tangent = (lat - decl).abs();
        final appTarget = radiansToDegrees(
          math.atan(1.0 / (shadowLength + math.tan(degreesToRadians(tangent)))),
        );
        final geomTarget = appTarget - bennettRefractionDeg(appTarget);
        return topocentricAltitude(solar, frac) - geomTarget;
      }
      hour = searchCandidateCrossing(start, end, f, afterTransit: true).hour;
      if (hour == null || !hour.isFinite) return null;
      break;
    case 'decl_00utc_topo':
      // Target h_asr uses 00:00 UTC declination, solved with topocentric time-varying solar pos
      final tangent0 = (lat - solar.solar.declination).abs();
      final target0 = radiansToDegrees(
        math.atan(1.0 / (shadowLength + math.tan(degreesToRadians(tangent0)))),
      );
      hour = solveTopocentric(solar, target0, afterTransit: true).hour;
      if (hour == null || !hour.isFinite) return null;
      break;
    case 'classic_fixed_decl_transit':
      // Classic falak single-pass: transit + hourAngle(h_asr, decl_transit)
      final declT = interpolate(
        solar.solar.declination,
        solar.prevSolar.declination,
        solar.nextSolar.declination,
        solar.approxTransit,
      )!;
      final tangT = (lat - declT).abs();
      final hAsrT = math.atan(
        1.0 / (shadowLength + math.tan(degreesToRadians(tangT))),
      );
      final phiR = degreesToRadians(lat);
      final decR = degreesToRadians(declT);
      final cosH =
          (math.sin(hAsrT) - math.sin(phiR) * math.sin(decR)) /
          (math.cos(phiR) * math.cos(decR));
      if (cosH < -1 || cosH > 1) return null;
      final haHours = radiansToDegrees(math.acos(cosH)) / 15.0;
      hour = solar.transit + haHours;
      break;
    case 'classic_fixed_decl_08utc':
      // Classic falak single-pass using decl at 08:00 UTC (~15:00 WIB)
      final decl8 = interpolate(
        solar.solar.declination,
        solar.prevSolar.declination,
        solar.nextSolar.declination,
        8.0 / 24.0,
      )!;
      final tang8 = (lat - decl8).abs();
      final hAsr8 = math.atan(
        1.0 / (shadowLength + math.tan(degreesToRadians(tang8))),
      );
      final phiR8 = degreesToRadians(lat);
      final decR8 = degreesToRadians(decl8);
      final cosH8 =
          (math.sin(hAsr8) - math.sin(phiR8) * math.sin(decR8)) /
          (math.cos(phiR8) * math.cos(decR8));
      if (cosH8 < -1 || cosH8 > 1) return null;
      final haHours8 = radiansToDegrees(math.acos(cosH8)) / 15.0;
      hour = solar.transit + haHours8;
      break;
    default:
      throw ArgumentError('Unknown Asr mode: $mode');
  }
  return TimeComponents(
    hour,
  ).utcDate(solar.date.year, solar.date.month, solar.date.day);
}

DateTime solveCustomHorizon(
  SolarTime solar,
  double horizonDeg, {
  required bool afterTransit,
}) {
  final hour = solar.hourAngle(horizonDeg, afterTransit);
  return TimeComponents(
    hour,
  ).utcDate(solar.date.year, solar.date.month, solar.date.day);
}

void main() {
  const outDir = 'doc/audit/f5';
  Directory(outDir).createSync(recursive: true);

  final jepara = loadJepara();
  final bangsri = loadBangsri();
  const wib = Duration(hours: 7);

  final summary = <String, Object?>{};

  for (final ds in [jepara, bangsri]) {
    print('================================================================');
    print('DATASET: ${ds.name.toUpperCase()} (${ds.records.length} days)');
    print('================================================================');

    final ramadanMap = {for (final r in ds.records) r.date: r.isRamadan};

    // Precompute baseline PrayerTimes + SolarTime for every day
    final schedules = <DayRecord, PrayerTimes>{};
    final solars = <DayRecord, SolarTime>{};
    for (final r in ds.records) {
      schedules[r] = PrayerTimes(
        date: r.date,
        coordinates: ds.coordinates,
        calculationParameters: CalculationMethod.lfnu.parameters,
        precision: true,
        isRamadanOn: (d) => ramadanMap[d] ?? false,
        civilDayWindow: jakartaWindow,
      );
      solars[r] = SolarTime(r.date, ds.coordinates);
    }

    // -----------------------------------------------------------------------
    // 1. Raw effective seconds residual distribution (effective_wib - source_HH:mm:00)
    // -----------------------------------------------------------------------
    print(
      '\n--- 1. EFFECTIVE TIME RESIDUAL (effective - source_HH:mm:00) IN SECONDS ---',
    );
    print(
      'Note: ceil expects (-60, 0], nearest expects [-30, +30), floor expects [0, +60)',
    );
    final residualStats = <String, Object?>{};
    final detailCsv = <String>[
      'date,ramadan,holdout,event,source_wib,effective_wib,delta_sec,err_floor,err_nearest,err_ceil',
    ];

    for (final ev in eventOrder) {
      final deltas = <double>[];
      for (final r in ds.records) {
        final eff = schedules[r]!.eventForPrayer(ev).effectiveTime!;
        final srcUtc = sourceClockToUtc(r.date, r.sourceClocks[ev]!, wib);
        final deltaSec = eff.difference(srcUtc).inMicroseconds / 1e6;
        deltas.add(deltaSec);

        final eFloor = roundWithPolicy(
          eff,
          'floor',
        ).difference(srcUtc).inMinutes;
        final eNear = roundWithPolicy(
          eff,
          'nearest',
        ).difference(srcUtc).inMinutes;
        final eCeil = roundWithPolicy(eff, 'ceil').difference(srcUtc).inMinutes;
        final effWib = eff.add(wib);
        final effStr =
            '${effWib.hour.toString().padLeft(2, '0')}:'
            '${effWib.minute.toString().padLeft(2, '0')}:'
            '${effWib.second.toString().padLeft(2, '0')}.'
            '${(effWib.millisecond).toString().padLeft(3, '0')}';
        detailCsv.add(
          '${r.dateStr},${r.isRamadan},${r.isHoldout},${eventName(ev)},'
          '${r.sourceClocks[ev]},$effStr,${deltaSec.toStringAsFixed(3)},'
          '$eFloor,$eNear,$eCeil',
        );
      }
      final st = quantStats(deltas);
      residualStats[eventName(ev)] = st;
      final inCeil = deltas.where((d) => d > -60 && d <= 0).length;
      final inNear = deltas.where((d) => d >= -30 && d < 30).length;
      final inFloor = deltas.where((d) => d >= 0 && d < 60).length;
      print(
        '${eventName(ev).padRight(8)} | min=${st['min']!.toStringAsFixed(1).padLeft(6)} '
        'p05=${st['p05']!.toStringAsFixed(1).padLeft(6)} '
        'p50=${st['p50']!.toStringAsFixed(1).padLeft(6)} '
        'p95=${st['p95']!.toStringAsFixed(1).padLeft(6)} '
        'max=${st['max']!.toStringAsFixed(1).padLeft(6)} | '
        'in(-60,0]=$inCeil  in[-30,30)=$inNear  in[0,60)=$inFloor',
      );
    }
    File(
      '$outDir/${ds.name}_detailed_comparison.csv',
    ).writeAsStringSync('${detailCsv.join('\n')}\n');

    // -----------------------------------------------------------------------
    // 2. Rounding scenarios (all, diagnostic, holdout) + per-event mismatch
    // -----------------------------------------------------------------------
    print('\n--- 2. ROUNDING SCENARIOS (mismatches / early / late) ---');
    final roundingScenarios = <String, String Function(Prayer)>{
      'R_floor_all': (_) => 'floor',
      'R_nearest_all': (_) => 'nearest',
      'R_ceil_all': (_) => 'ceil',
      'R_mixed_sunrise_nearest': (p) =>
          p == Prayer.sunrise ? 'nearest' : 'ceil',
      'R_falak_sunrise_floor': (p) => p == Prayer.sunrise ? 'floor' : 'ceil',
      'R_ceil_whole_sec_all': (_) => 'ceil_whole_sec',
      'R_falak_floor_sunrise_whole_sec': (p) =>
          p == Prayer.sunrise ? 'floor' : 'ceil_whole_sec',
    };

    final roundingSummary = <String, Object?>{};
    for (final sc in roundingScenarios.entries) {
      int total = 0, diag = 0, hold = 0, early = 0, late = 0;
      final perEvent = <String, Map<String, int>>{};
      for (final ev in eventOrder) {
        int evMis = 0, evEarly = 0, evLate = 0;
        for (final r in ds.records) {
          final eff = schedules[r]!.eventForPrayer(ev).effectiveTime!;
          final disp = roundWithPolicy(eff, sc.value(ev));
          final srcUtc = sourceClockToUtc(r.date, r.sourceClocks[ev]!, wib);
          final diffMin = disp.difference(srcUtc).inMinutes;
          if (diffMin != 0) {
            total++;
            evMis++;
            if (r.isHoldout) {
              hold++;
            } else {
              diag++;
            }
            if (diffMin < 0) {
              early++;
              evEarly++;
            } else {
              late++;
              evLate++;
            }
          }
        }
        perEvent[eventName(ev)] = {
          'mismatch': evMis,
          'early': evEarly,
          'late': evLate,
        };
      }
      roundingSummary[sc.key] = {
        'total_mismatch': total,
        'diagnostic_mismatch': diag,
        'holdout_mismatch': hold,
        'early': early,
        'late': late,
        'per_event': perEvent,
      };
      final evBreakdown = eventOrder
          .map((e) => '${eventName(e)}:${perEvent[eventName(e)]!['mismatch']}')
          .join(' ');
      print(
        '${sc.key.padRight(31)} | tot=${total.toString().padLeft(4)} '
        '(diag=${diag.toString().padLeft(4)}, hold=${hold.toString().padLeft(3)}) '
        '[E=$early L=$late] | $evBreakdown',
      );
    }

    // -----------------------------------------------------------------------
    // 3. Horizon Model Experiments (isolated on Sunrise & Maghrib)
    // -----------------------------------------------------------------------
    print('\n--- 3. HORIZON MODEL EXPERIMENTS (Sunrise & Maghrib) ---');
    final elev = ds.coordinates.elevation;
    final dynDeg = -(50.0 + 1.76 * math.sqrt(elev)) / 60.0;
    final horizonModels = <String, double>{
      'H02_dynamic_1.76': dynDeg,
      'H01_fixed_display': ds.displayHorizonDeg,
      'H03_zero_elev': -50.0 / 60.0,
      'H04_display_low (-0.5 arcmin)': ds.displayHorizonDeg - 0.5 / 60.0,
      'H04_display_high (+0.5 arcmin)': ds.displayHorizonDeg + 0.5 / 60.0,
      'H05_dip_1.92': -(50.0 + 1.92 * math.sqrt(elev)) / 60.0,
      'H06_base50.5_dip1.76': -(50.5 + 1.76 * math.sqrt(elev)) / 60.0,
    };

    final horizonSummary = <String, Object?>{};
    for (final hm in horizonModels.entries) {
      int srFloor = 0, srNear = 0, srCeil = 0;
      int mgCeil = 0, mgCeilDiag = 0, mgCeilHold = 0;
      int srFloorDiag = 0, srFloorHold = 0;
      final srDeltas = <double>[];
      final mgDeltas = <double>[];

      for (final r in ds.records) {
        final s = solars[r]!;
        final srEff = solveCustomHorizon(s, hm.value, afterTransit: false);
        var mgEff = solveCustomHorizon(s, hm.value, afterTransit: true);
        if (r.isRamadan) {
          mgEff = mgEff.add(const Duration(minutes: 1));
        }
        final srSrc = sourceClockToUtc(
          r.date,
          r.sourceClocks[Prayer.sunrise]!,
          wib,
        );
        final mgSrc = sourceClockToUtc(
          r.date,
          r.sourceClocks[Prayer.maghrib]!,
          wib,
        );
        srDeltas.add(srEff.difference(srSrc).inMicroseconds / 1e6);
        mgDeltas.add(mgEff.difference(mgSrc).inMicroseconds / 1e6);

        if (roundWithPolicy(srEff, 'floor') != srSrc) {
          srFloor++;
          if (r.isHoldout) {
            srFloorHold++;
          } else {
            srFloorDiag++;
          }
        }
        if (roundWithPolicy(srEff, 'nearest') != srSrc) srNear++;
        if (roundWithPolicy(srEff, 'ceil') != srSrc) srCeil++;
        if (roundWithPolicy(mgEff, 'ceil') != mgSrc) {
          mgCeil++;
          if (r.isHoldout) {
            mgCeilHold++;
          } else {
            mgCeilDiag++;
          }
        }
      }
      final srSt = quantStats(srDeltas);
      final mgSt = quantStats(mgDeltas);
      horizonSummary[hm.key] = {
        'angle_deg': hm.value,
        'sunrise_mismatch_floor': srFloor,
        'sunrise_mismatch_floor_diag': srFloorDiag,
        'sunrise_mismatch_floor_hold': srFloorHold,
        'sunrise_mismatch_nearest': srNear,
        'sunrise_mismatch_ceil': srCeil,
        'maghrib_mismatch_ceil': mgCeil,
        'maghrib_mismatch_ceil_diag': mgCeilDiag,
        'maghrib_mismatch_ceil_hold': mgCeilHold,
        'sunrise_delta_p50_sec': srSt['p50'],
        'maghrib_delta_p50_sec': mgSt['p50'],
      };
      print(
        '${hm.key.padRight(30)} (${hm.value.toStringAsFixed(6)}°) | '
        'SR[fl=$srFloor($srFloorDiag/$srFloorHold) nr=$srNear cl=$srCeil p50=${srSt['p50']!.toStringAsFixed(1)}s] | '
        'MG[cl=$mgCeil($mgCeilDiag/$mgCeilHold) p50=${mgSt['p50']!.toStringAsFixed(1)}s]',
      );
    }

    // -----------------------------------------------------------------------
    // 4. Asr Investigation
    // -----------------------------------------------------------------------
    print('\n--- 4. ASR INVESTIGATION ---');
    final asrModes = [
      'current_topo',
      'geocentric_legacy',
      'iter_decl',
      'topo_transit_alt',
      'refraction_bennett',
      'iter_decl_refraction',
      'decl_00utc_topo',
      'classic_fixed_decl_transit',
      'classic_fixed_decl_08utc',
    ];
    final asrSummary = <String, Object?>{};
    for (final mode in asrModes) {
      int mis = 0, diag = 0, hold = 0, early = 0, late = 0;
      final deltas = <double>[];
      final monthlyEarly = <String, int>{};
      final monthlyLate = <String, int>{};

      for (final r in ds.records) {
        final eff = solveCustomAsr(solars[r]!, mode)!;
        final src = sourceClockToUtc(r.date, r.sourceClocks[Prayer.asr]!, wib);
        final dSec = eff.difference(src).inMicroseconds / 1e6;
        deltas.add(dSec);
        final diffMin = roundWithPolicy(eff, 'ceil').difference(src).inMinutes;
        if (diffMin != 0) {
          mis++;
          if (r.isHoldout) {
            hold++;
          } else {
            diag++;
          }
          final ym = r.dateStr.substring(0, 7);
          if (diffMin < 0) {
            early++;
            monthlyEarly[ym] = (monthlyEarly[ym] ?? 0) + 1;
          } else {
            late++;
            monthlyLate[ym] = (monthlyLate[ym] ?? 0) + 1;
          }
        }
      }
      final st = quantStats(deltas);
      asrSummary[mode] = {
        'mismatch_ceil': mis,
        'diag': diag,
        'hold': hold,
        'early': early,
        'late': late,
        'delta_sec_stats': st,
        'monthly_early': monthlyEarly,
        'monthly_late': monthlyLate,
      };
      print(
        '${mode.padRight(26)} | mis=${mis.toString().padLeft(3)} (diag=$diag, hold=$hold) '
        '[E=${early.toString().padLeft(2)} L=${late.toString().padLeft(2)}] | '
        'delta_sec min=${st['min']!.toStringAsFixed(1)} p50=${st['p50']!.toStringAsFixed(1)} max=${st['max']!.toStringAsFixed(1)}',
      );
      if (mode == 'current_topo') {
        final months = {...monthlyEarly.keys, ...monthlyLate.keys}.toList()
          ..sort();
        final mLine = months
            .map(
              (m) => '$m(E:${monthlyEarly[m] ?? 0},L:${monthlyLate[m] ?? 0})',
            )
            .join(' ');
        print('  current_topo monthly: $mLine');
      }
    }

    // -----------------------------------------------------------------------
    // 5. Parameter, Imsak, Dhuhr, Ramadan, and DMS coordinate checks
    // -----------------------------------------------------------------------
    print('\n--- 5. PARAMETER, IMSAK, DHUHR, RAMADAN & COORDINATE CHECKS ---');
    int imsakDiffFromFajrMinus10 = 0;
    for (final r in ds.records) {
      final imSrc = sourceClockToUtc(
        r.date,
        r.sourceClocks[Prayer.imsak]!,
        wib,
      );
      final fjSrc = sourceClockToUtc(r.date, r.sourceClocks[Prayer.fajr]!, wib);
      if (fjSrc.difference(imSrc).inMinutes != 10) {
        imsakDiffFromFajrMinus10++;
      }
    }
    print(
      'Source Imsak != (Source Fajr - 10m): $imsakDiffFromFajrMinus10 / ${ds.records.length}',
    );

    // Maghrib Ramadan ablation
    int mgRamPlus1 = 0, mgRamZero = 0, mgNonRamPlus1 = 0, mgNonRamZero = 0;
    for (final r in ds.records) {
      final eff0 = schedules[r]!.eventForPrayer(Prayer.maghrib).effectiveTime!;
      final baseMg = r.isRamadan
          ? eff0.subtract(const Duration(minutes: 1))
          : eff0;
      final plus1Mg = baseMg.add(const Duration(minutes: 1));
      final src = sourceClockToUtc(
        r.date,
        r.sourceClocks[Prayer.maghrib]!,
        wib,
      );
      final m0 = roundWithPolicy(baseMg, 'ceil') != src;
      final m1 = roundWithPolicy(plus1Mg, 'ceil') != src;
      if (r.isRamadan) {
        if (m1) mgRamPlus1++;
        if (m0) mgRamZero++;
      } else {
        if (m1) mgNonRamPlus1++;
        if (m0) mgNonRamZero++;
      }
    }
    print(
      'Maghrib Ramadan (n=${ds.records.where((r) => r.isRamadan).length}): '
      '+1m mismatch=$mgRamPlus1, +0m mismatch=$mgRamZero | '
      'Non-Ramadan (n=${ds.records.where((r) => !r.isRamadan).length}): '
      '+0m mismatch=$mgNonRamZero, +1m mismatch=$mgNonRamPlus1',
    );

    // Dhuhr offset ablation (+0, +1, +2)
    for (final off in [0, 1, 2]) {
      int mis = 0;
      for (final r in ds.records) {
        final rawDhuhr = schedules[r]!
            .eventForPrayer(Prayer.dhuhr)
            .rawAstronomicalTime!;
        final cand = rawDhuhr.add(Duration(minutes: off));
        final src = sourceClockToUtc(
          r.date,
          r.sourceClocks[Prayer.dhuhr]!,
          wib,
        );
        if (roundWithPolicy(cand, 'ceil') != src) mis++;
      }
      print(
        'Dhuhr offset +${off}m (ceil): mismatch=$mis / ${ds.records.length}',
      );
    }

    // Check Jepara DMS vs decimal coordinates
    if (ds.name == 'jepara') {
      final dmsCoords = Coordinates(
        -(6 + 35 / 60 + 19 / 3600),
        110 + 40 / 60 + 27 / 3600,
        elevation: 26,
      );
      int dmsFalakMis = 0;
      for (final r in ds.records) {
        final sc = PrayerTimes(
          date: r.date,
          coordinates: dmsCoords,
          calculationParameters: CalculationMethod.lfnu.parameters,
          precision: true,
          isRamadanOn: (d) => ramadanMap[d] ?? false,
          civilDayWindow: jakartaWindow,
        );
        for (final ev in eventOrder) {
          final eff = sc.eventForPrayer(ev).effectiveTime!;
          final pol = ev == Prayer.sunrise ? 'floor' : 'ceil';
          final src = sourceClockToUtc(r.date, r.sourceClocks[ev]!, wib);
          if (roundWithPolicy(eff, pol) != src) dmsFalakMis++;
        }
      }
      print(
        'Jepara DMS coords (-6°35\'19", 110°40\'27") with R_falak_sunrise_floor: total mismatch=$dmsFalakMis',
      );
    }

    summary[ds.name] = {
      'days': ds.records.length,
      'residual_seconds': residualStats,
      'rounding': roundingSummary,
      'horizon': horizonSummary,
      'asr': asrSummary,
      'imsak_diff_from_fajr_minus_10': imsakDiffFromFajrMinus10,
      'maghrib_ramadan_ablation': {
        'ramadan_plus1_mismatch': mgRamPlus1,
        'ramadan_zero_mismatch': mgRamZero,
        'non_ramadan_zero_mismatch': mgNonRamZero,
        'non_ramadan_plus1_mismatch': mgNonRamPlus1,
      },
    };
  }

  // -------------------------------------------------------------------------
  // 6. Independent Astronomical Check (JPL DE421) for Asr Candidates
  // -------------------------------------------------------------------------
  print('\n================================================================');
  print('INDEPENDENT ASTRONOMICAL REFERENCE: JPL DE421 (Asr Candidates)');
  print('================================================================');
  final jplRaw =
      jsonDecode(File(jplPath).readAsStringSync()) as Map<String, dynamic>;
  final jplRecords = jplRaw['records'] as List<dynamic>;

  final jplAsrSummary = <String, Object?>{};
  for (final mode in [
    'current_topo',
    'geocentric_legacy',
    'iter_decl',
    'topo_transit_alt',
    'refraction_bennett',
    'iter_decl_refraction',
    'decl_00utc_topo',
    'classic_fixed_decl_transit',
    'classic_fixed_decl_08utc',
  ]) {
    final absErrSec = <double>[];
    final signedErrSec = <double>[];
    for (final raw in jplRecords) {
      final m = raw as Map<String, dynamic>;
      final methodEvents = m['method_events_utc'] as Map<String, dynamic>;
      final ind =
          methodEvents['indonesian_20_18_shafii'] as Map<String, dynamic>;
      final refIso = ind['asr'] as String?;
      if (refIso == null) continue;
      final refUtc = DateTime.parse(refIso).toUtc();
      final d = parseDate(m['date'] as String);
      final coords = Coordinates(
        (m['latitude'] as num).toDouble(),
        (m['longitude'] as num).toDouble(),
      );
      final solar = SolarTime(d, coords);
      final pred = solveCustomAsr(solar, mode);
      if (pred == null) continue;
      final diff = pred.difference(refUtc).inMicroseconds / 1e6;
      signedErrSec.add(diff);
      absErrSec.add(diff.abs());
    }
    absErrSec.sort();
    final mae = absErrSec.reduce((a, b) => a + b) / absErrSec.length;
    final maxE = absErrSec.last;
    final p95 = absErrSec[(absErrSec.length * 0.95).ceil() - 1];
    final bias = signedErrSec.reduce((a, b) => a + b) / signedErrSec.length;
    jplAsrSummary[mode] = {
      'samples': absErrSec.length,
      'mae_sec': mae,
      'p95_sec': p95,
      'max_sec': maxE,
      'bias_sec': bias,
    };
    print(
      '${mode.padRight(22)} | n=${absErrSec.length} | '
      'MAE=${mae.toStringAsFixed(2).padLeft(5)}s '
      'P95=${p95.toStringAsFixed(2).padLeft(5)}s '
      'Max=${maxE.toStringAsFixed(2).padLeft(6)}s '
      'Bias=${bias.toStringAsFixed(2).padLeft(6)}s',
    );
  }
  summary['jpl_de421_asr'] = jplAsrSummary;

  File('$outDir/f5_summary.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(summary)}\n',
  );
  print('\nWrote $outDir/f5_summary.json and detailed CSVs.');
}
