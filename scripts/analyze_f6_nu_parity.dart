import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/core/topocentric_solar.dart';

const jeparaPath =
    'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
const bangsriPath = 'test/data/reference/lfnu/bangsri-2026.json';
const f4JeparaCsv = 'doc/audit/f5/jepara_detailed_comparison.csv';
const f4BangsriCsv = 'doc/audit/f5/bangsri_detailed_comparison.csv';
const f3JplPath = 'test/data/reference/astronomy/f3-jpl-holdout.json';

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

String jeparaKey(Prayer p) => switch (p) {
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

String bangsriKey(Prayer p) => switch (p) {
  Prayer.dhuha => 'dhuha',
  _ => jeparaKey(p),
};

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

CivilDayWindow jakartaWindow(DateTime date) => CivilDayWindow(
  start: date.subtract(const Duration(hours: 7)),
  end: date.add(const Duration(hours: 17)),
);

double bennettRefractionDeg(double hDeg) {
  final arg = degreesToRadians(hDeg + 10.3 / (hDeg + 5.11));
  return (1.02 / math.tan(arg)) / 60.0;
}

DateTime roundMode(
  DateTime instant,
  Prayer prayer,
  String mode, {
  bool truncSubSeconds = false,
}) {
  var u = instant.toUtc();
  if (truncSubSeconds) {
    u = DateTime.utc(u.year, u.month, u.day, u.hour, u.minute, u.second);
  }
  if (mode == 'up') {
    return roundPrayerTime(u, PrayerTimeRounding.upToMinute);
  }
  if (mode == 'mixed') {
    return roundPrayerTime(
      u,
      prayer == Prayer.sunrise
          ? PrayerTimeRounding.nearestMinute
          : PrayerTimeRounding.upToMinute,
    );
  }
  if (mode == 'nearest') {
    return roundPrayerTime(u, PrayerTimeRounding.nearestMinute);
  }
  throw ArgumentError('Unknown mode: $mode');
}

Map<String, double> stats(List<double> values) {
  final s = [...values]..sort();
  double q(double p) => s[((s.length - 1) * p).round()];
  final mean = s.reduce((a, b) => a + b) / s.length;
  return {
    'min': double.parse(s.first.toStringAsFixed(3)),
    'p05': double.parse(q(0.05).toStringAsFixed(3)),
    'p50': double.parse(q(0.50).toStringAsFixed(3)),
    'p95': double.parse(q(0.95).toStringAsFixed(3)),
    'max': double.parse(s.last.toStringAsFixed(3)),
    'mean': double.parse(mean.toStringAsFixed(3)),
  };
}

class DayRow {
  DayRow({
    required this.dateStr,
    required this.date,
    required this.isRamadan,
    required this.isHoldout,
    required this.clocks,
  });

  final String dateStr;
  final DateTime date;
  final bool isRamadan;
  final bool isHoldout;
  final Map<Prayer, String> clocks;
}

class LfnuDataset {
  LfnuDataset({
    required this.name,
    required this.coordinates,
    required this.displayHorizonDeg,
    required this.f4CsvPath,
    required this.rows,
  });

  final String name;
  final Coordinates coordinates;
  final double displayHorizonDeg;
  final String f4CsvPath;
  final List<DayRow> rows;
}

LfnuDataset loadDataset(String name) {
  final isJepara = name == 'jepara';
  final path = isJepara ? jeparaPath : bangsriPath;
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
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
  final rows = <DayRow>[];
  for (final item in raw['records'] as List<dynamic>) {
    final m = item as Map<String, dynamic>;
    final d = parseDate(m['date'] as String);
    final isHold = isJepara && d.year == 2027 && (d.month <= 4 || d.month == 9);
    final clocks = <Prayer, String>{};
    for (final p in eventOrder) {
      clocks[p] = isJepara
          ? m[jeparaKey(p)] as String
          : (m['times_wib'] as Map<String, dynamic>)[bangsriKey(p)] as String;
    }
    rows.add(
      DayRow(
        dateStr: m['date'] as String,
        date: d,
        isRamadan: m['is_ramadan'] as bool,
        isHoldout: isHold,
        clocks: clocks,
      ),
    );
  }
  return LfnuDataset(
    name: name,
    coordinates: coords,
    displayHorizonDeg: isJepara ? -59.0 / 60.0 : -64.0 / 60.0,
    f4CsvPath: isJepara ? f4JeparaCsv : f4BangsriCsv,
    rows: rows,
  );
}

DateTime? solveAsrVariant(SolarTime solar, String variant) {
  final lat = solar.observer.latitude;
  double? hour;
  switch (variant) {
    case 'F5_transit_decl':
      final alt = solar.afternoonAltitude(1.0);
      if (!alt.isFinite) return null;
      hour = solar.hourAngle(alt, true);
      break;
    case 'F5_topo_transit_alt':
      final hT = topocentricAltitude(solar, solar.transit / 24.0);
      if (!hT.isFinite || hT <= 0) return null;
      final zT = (90.0 - hT).abs();
      final alt = radiansToDegrees(
        math.atan(1.0 / (1.0 + math.tan(degreesToRadians(zT)))),
      );
      hour = solveTopocentric(solar, alt, afterTransit: true).hour;
      break;
    case 'F5_iter_decl':
      final start = solar.approxTransit;
      final end = solar.approxTransit + 0.5;
      hour = searchCandidateCrossing(start, end, (frac) {
        final dec = interpolate(
          solar.solar.declination,
          solar.prevSolar.declination,
          solar.nextSolar.declination,
          frac,
        )!;
        final alt = radiansToDegrees(
          math.atan(
            1.0 / (1.0 + math.tan(degreesToRadians((lat - dec).abs()))),
          ),
        );
        return topocentricAltitude(solar, frac) - alt;
      }, afterTransit: true).hour;
      break;
    case 'F5_refraction_bennett':
      final baseAlt = solar.afternoonAltitude(1.0);
      if (!baseAlt.isFinite) return null;
      final geomAlt = baseAlt - bennettRefractionDeg(baseAlt);
      hour = solveTopocentric(solar, geomAlt, afterTransit: true).hour;
      break;
    case 'F5_decl_00utc':
      final alt = radiansToDegrees(
        math.atan(
          1.0 /
              (1.0 +
                  math.tan(
                    degreesToRadians((lat - solar.solar.declination).abs()),
                  )),
        ),
      );
      hour = solveTopocentric(solar, alt, afterTransit: true).hour;
      break;
    case 'F5_decl_00wib':
      // 00:00 WIB = -7h UTC = fraction -7/24
      final dec = interpolate(
        solar.solar.declination,
        solar.prevSolar.declination,
        solar.nextSolar.declination,
        -7.0 / 24.0,
      )!;
      final alt = radiansToDegrees(
        math.atan(1.0 / (1.0 + math.tan(degreesToRadians((lat - dec).abs())))),
      );
      hour = solveTopocentric(solar, alt, afterTransit: true).hour;
      break;
    case 'F5_decl_12utc':
      final dec = interpolate(
        solar.solar.declination,
        solar.prevSolar.declination,
        solar.nextSolar.declination,
        0.5,
      )!;
      final alt = radiansToDegrees(
        math.atan(1.0 / (1.0 + math.tan(degreesToRadians((lat - dec).abs())))),
      );
      hour = solveTopocentric(solar, alt, afterTransit: true).hour;
      break;
    case 'F5_classic_single_pass_transit':
      final decT = interpolate(
        solar.solar.declination,
        solar.prevSolar.declination,
        solar.nextSolar.declination,
        solar.approxTransit,
      )!;
      final hAsr = math.atan(
        1.0 / (1.0 + math.tan(degreesToRadians((lat - decT).abs()))),
      );
      final phiR = degreesToRadians(lat);
      final decR = degreesToRadians(decT);
      final cosH =
          (math.sin(hAsr) - math.sin(phiR) * math.sin(decR)) /
          (math.cos(phiR) * math.cos(decR));
      if (cosH < -1 || cosH > 1) return null;
      hour = solar.transit + radiansToDegrees(math.acos(cosH)) / 15.0;
      break;
    default:
      throw ArgumentError('Unknown Asr variant: $variant');
  }
  if (hour == null || !hour.isFinite) return null;
  return TimeComponents(
    hour,
  ).utcDate(solar.date.year, solar.date.month, solar.date.day);
}

void main() {
  const outDir = 'doc/audit/f6';
  Directory(outDir).createSync(recursive: true);
  const wib = Duration(hours: 7);

  final fullReport = <String, Object?>{};

  for (final name in ['jepara', 'bangsri']) {
    final ds = loadDataset(name);
    final ramadanMap = {for (final r in ds.rows) r.date: r.isRamadan};
    final schedules = <DayRow, PrayerTimes>{};
    final solars = <DayRow, SolarTime>{};
    for (final r in ds.rows) {
      schedules[r] = PrayerTimes(
        date: r.date,
        coordinates: ds.coordinates,
        calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
          method: CalculationMethod.other,
        ),
        precision: true,
        isRamadanOn: (d) => ramadanMap[d] ?? false,
        civilDayWindow: jakartaWindow,
      );
      solars[r] = SolarTime(r.date, ds.coordinates);
    }

    // Load archived F4 per-date effective times from doc/audit/f5/*_detailed_comparison.csv
    final f4DeltaByDateEvent = <(String, String), double>{};
    for (final line in File(ds.f4CsvPath).readAsLinesSync().skip(1)) {
      final c = line.split(',');
      f4DeltaByDateEvent[(c[0], c[3])] = double.parse(c[6]);
    }

    print('\n================================================================');
    print(
      'F6 NU PARITY INVESTIGATION — ${name.toUpperCase()} (${ds.rows.length} days, F5 baseline)',
    );
    print('================================================================');

    // -----------------------------------------------------------------------
    // 1. TERBIT & HORIZON MODELS (up vs mixed separately, Sunrise & Maghrib)
    // -----------------------------------------------------------------------
    print('\n--- 1. TERBIT & HORIZON MODELS (F5 baseline, up vs mixed) ---');
    final elev = ds.coordinates.elevation;
    final dynDeg = -(50.0 + 1.76 * math.sqrt(elev)) / 60.0;
    final horizonCases = <String, double>{
      'H02_dynamic_1.76 (F5)': dynDeg,
      'H01_fixed_display': ds.displayHorizonDeg,
      'H03_zero_elev': -50.0 / 60.0,
      'H04_display_low (-0.5m)': ds.displayHorizonDeg - 0.5 / 60.0,
      'H04_display_high (+0.5m)': ds.displayHorizonDeg + 0.5 / 60.0,
      'H05_dip_1.92': -(50.0 + 1.92 * math.sqrt(elev)) / 60.0,
      'H06_base50.5_dip1.76': -(50.5 + 1.76 * math.sqrt(elev)) / 60.0,
    };
    final horizonOut = <String, Object?>{};
    for (final hc in horizonCases.entries) {
      int srUp = 0, srUpD = 0, srUpH = 0;
      int srMix = 0, srMixD = 0, srMixH = 0;
      int mgUp = 0, mgUpD = 0, mgUpH = 0;
      int mgRamMis = 0;
      final srDeltas = <double>[];
      final mgDeltas = <double>[];
      for (final r in ds.rows) {
        final s = solars[r]!;
        final srEff = TimeComponents(
          s.hourAngle(hc.value, false),
        ).utcDate(r.date.year, r.date.month, r.date.day);
        var mgEff = TimeComponents(
          s.hourAngle(hc.value, true),
        ).utcDate(r.date.year, r.date.month, r.date.day);
        if (r.isRamadan) mgEff = mgEff.add(const Duration(minutes: 1));
        final srSrc = sourceClockToUtc(r.date, r.clocks[Prayer.sunrise]!, wib);
        final mgSrc = sourceClockToUtc(r.date, r.clocks[Prayer.maghrib]!, wib);
        srDeltas.add(srEff.difference(srSrc).inMicroseconds / 1e6);
        mgDeltas.add(mgEff.difference(mgSrc).inMicroseconds / 1e6);

        if (roundMode(srEff, Prayer.sunrise, 'up') != srSrc) {
          srUp++;
          if (r.isHoldout) {
            srUpH++;
          } else {
            srUpD++;
          }
        }
        if (roundMode(srEff, Prayer.sunrise, 'mixed') != srSrc) {
          srMix++;
          if (r.isHoldout) {
            srMixH++;
          } else {
            srMixD++;
          }
        }
        if (roundMode(mgEff, Prayer.maghrib, 'up') != mgSrc) {
          mgUp++;
          if (r.isHoldout) {
            mgUpH++;
          } else {
            mgUpD++;
          }
          if (r.isRamadan) mgRamMis++;
        }
      }
      horizonOut[hc.key] = {
        'angle_deg': hc.value,
        'sunrise_up': {'total': srUp, 'diag': srUpD, 'holdout': srUpH},
        'sunrise_mixed': {'total': srMix, 'diag': srMixD, 'holdout': srMixH},
        'maghrib_up_and_mixed': {
          'total': mgUp,
          'diag': mgUpD,
          'holdout': mgUpH,
          'ramadan_mismatch': mgRamMis,
        },
        'sunrise_residual_sec': stats(srDeltas),
        'maghrib_residual_sec': stats(mgDeltas),
      };
      print(
        '${hc.key.padRight(24)} (${hc.value.toStringAsFixed(6)}°) | '
        'SR_up=$srUp($srUpD/$srUpH) SR_mix=$srMix($srMixD/$srMixH) | '
        'MG=$mgUp($mgUpD/$mgUpH, ram=$mgRamMis) | '
        'p50(SR=${stats(srDeltas)['p50']}s, MG=${stats(mgDeltas)['p50']}s)',
      );
    }

    // -----------------------------------------------------------------------
    // 2. ASR: F4 vs F5 RAW PER-DATE SHIFT + ASR DEFINITION VARIANTS
    // -----------------------------------------------------------------------
    print('\n--- 2. ASR: F4 vs F5 RAW SHIFT & DEFINITION VARIANTS ---');
    final f5MinusF4Asr = <double>[];
    for (final r in ds.rows) {
      final f5Eff = schedules[r]!.effectiveTimeForPrayer(Prayer.asr);
      final src = sourceClockToUtc(r.date, r.clocks[Prayer.asr]!, wib);
      final f5Delta = f5Eff.difference(src).inMicroseconds / 1e6;
      final f4Delta = f4DeltaByDateEvent[(r.dateStr, 'asr')]!;
      f5MinusF4Asr.add(f5Delta - f4Delta);
    }
    final shiftStats = stats(f5MinusF4Asr);
    print('Asr raw shift (F5 - F4) seconds: $shiftStats');

    final asrVariants = [
      'F5_transit_decl',
      'F5_topo_transit_alt',
      'F5_iter_decl',
      'F5_refraction_bennett',
      'F5_classic_single_pass_transit',
      'F5_decl_00utc',
      'F5_decl_00wib',
      'F5_decl_12utc',
    ];
    final asrOut = <String, Object?>{'f5_minus_f4_raw_seconds': shiftStats};
    for (final v in asrVariants) {
      int mis = 0, diag = 0, hold = 0, early = 0, late = 0;
      final deltas = <double>[];
      for (final r in ds.rows) {
        final eff = solveAsrVariant(solars[r]!, v)!;
        final src = sourceClockToUtc(r.date, r.clocks[Prayer.asr]!, wib);
        deltas.add(eff.difference(src).inMicroseconds / 1e6);
        final diffMin = roundMode(
          eff,
          Prayer.asr,
          'up',
        ).difference(src).inMinutes;
        if (diffMin != 0) {
          mis++;
          if (r.isHoldout) {
            hold++;
          } else {
            diag++;
          }
          if (diffMin < 0) {
            early++;
          } else {
            late++;
          }
        }
      }
      final st = stats(deltas);
      asrOut[v] = {
        'mismatch_up_and_mixed': mis,
        'diag': diag,
        'holdout': hold,
        'early': early,
        'late': late,
        'residual_sec': st,
      };
      print(
        '${v.padRight(31)} | mis=${mis.toString().padLeft(3)} (diag=$diag, hold=$hold) '
        '[E=${early.toString().padLeft(2)} L=${late.toString().padLeft(2)}] | '
        'min=${st['min']}s p50=${st['p50']}s max=${st['max']}s',
      );
    }

    // -----------------------------------------------------------------------
    // 3. REMAINING MISMATCHES: RESIDUALS, SUB-SECOND TRUNCATION, OFFSET ORDER
    // -----------------------------------------------------------------------
    print(
      '\n--- 3. REMAINING MISMATCHES (F5 BASELINE: SUB-SEC vs WHOLE-SEC TRUNCATION) ---',
    );
    final remOut = <String, Object?>{};
    final perEventCsv = <String>[
      'date,ramadan,holdout,event,source_wib,f5_effective_wib,delta_sec,err_up,err_mixed,err_up_whole_sec,err_mixed_whole_sec',
    ];

    for (final trunc in [false, true]) {
      final label = trunc ? 'whole_sec_trunc' : 'subsec_exact';
      final modeRes = <String, Object?>{};
      for (final mode in ['up', 'mixed']) {
        int tot = 0, diag = 0, hold = 0;
        final perEv = <String, Map<String, int>>{};
        for (final p in eventOrder) {
          int em = 0, ee = 0, el = 0;
          for (final r in ds.rows) {
            final eff = schedules[r]!.effectiveTimeForPrayer(p);
            final disp = roundMode(eff, p, mode, truncSubSeconds: trunc);
            final src = sourceClockToUtc(r.date, r.clocks[p]!, wib);
            final dm = disp.difference(src).inMinutes;
            if (dm != 0) {
              tot++;
              em++;
              if (r.isHoldout) {
                hold++;
              } else {
                diag++;
              }
              if (dm < 0) {
                ee++;
              } else {
                el++;
              }
            }
          }
          perEv[jeparaKey(p)] = {'mismatch': em, 'early': ee, 'late': el};
        }
        modeRes[mode] = {
          'total': tot,
          'diag': diag,
          'holdout': hold,
          'per_event': perEv,
        };
        final evStr = eventOrder
            .map((p) {
              final m = perEv[jeparaKey(p)]!;
              return '${jeparaKey(p)}:${m['mismatch']}(E${m['early']}/L${m['late']})';
            })
            .join(' ');
        print(
          '${label.padRight(16)} | ${mode.padRight(5)} | tot=${tot.toString().padLeft(3)} '
          '(diag=${diag.toString().padLeft(3)}, hold=${hold.toString().padLeft(3)}) | $evStr',
        );
      }
      remOut[label] = modeRes;
    }

    // Also record per-event residual seconds & write detailed F5 CSV
    final f5Residuals = <String, Object?>{};
    for (final p in eventOrder) {
      final deltas = <double>[];
      for (final r in ds.rows) {
        final eff = schedules[r]!.effectiveTimeForPrayer(p);
        final src = sourceClockToUtc(r.date, r.clocks[p]!, wib);
        final dSec = eff.difference(src).inMicroseconds / 1e6;
        deltas.add(dSec);
        final effWib = eff.add(wib);
        final effStr =
            '${effWib.hour.toString().padLeft(2, '0')}:'
            '${effWib.minute.toString().padLeft(2, '0')}:'
            '${effWib.second.toString().padLeft(2, '0')}.'
            '${effWib.millisecond.toString().padLeft(3, '0')}';
        final eUp = roundMode(eff, p, 'up').difference(src).inMinutes;
        final eMix = roundMode(eff, p, 'mixed').difference(src).inMinutes;
        final eUpW = roundMode(
          eff,
          p,
          'up',
          truncSubSeconds: true,
        ).difference(src).inMinutes;
        final eMixW = roundMode(
          eff,
          p,
          'mixed',
          truncSubSeconds: true,
        ).difference(src).inMinutes;
        perEventCsv.add(
          '${r.dateStr},${r.isRamadan},${r.isHoldout},${jeparaKey(p)},'
          '${r.clocks[p]},$effStr,${dSec.toStringAsFixed(3)},$eUp,$eMix,$eUpW,$eMixW',
        );
      }
      f5Residuals[jeparaKey(p)] = stats(deltas);
    }
    File(
      '$outDir/${name}_f5_detailed.csv',
    ).writeAsStringSync('${perEventCsv.join('\n')}\n');

    // Check Dhuha with Bennett refraction (4.5 deg apparent vs geometric)
    int dhuhaRefrMis = 0;
    for (final r in ds.rows) {
      final s = solars[r]!;
      final geomTarget = 4.5 - bennettRefractionDeg(4.5);
      final eff = TimeComponents(
        s.hourAngle(geomTarget, false),
      ).utcDate(r.date.year, r.date.month, r.date.day);
      final src = sourceClockToUtc(r.date, r.clocks[Prayer.dhuha]!, wib);
      if (roundMode(eff, Prayer.dhuha, 'up') != src) dhuhaRefrMis++;
    }
    print(
      'Dhuha +4.5° with Bennett refraction (~10.7\') mismatch: $dhuhaRefrMis / ${ds.rows.length}',
    );

    // Check adjustment-before-rounding vs rounding-before-adjustment for Dhuhr (+1m), Imsak (-10m), Maghrib Ramadan (+1m)
    var orderDiffCount = 0;
    for (final r in ds.rows) {
      final pt = schedules[r]!;
      for (final p in [Prayer.imsak, Prayer.dhuhr, Prayer.maghrib]) {
        final raw = p == Prayer.imsak
            ? pt.effectiveTimeForPrayer(Prayer.fajr)
            : pt.eventForPrayer(p).rawAstronomicalTime!;
        final offsetMin = p == Prayer.imsak
            ? -10
            : (p == Prayer.dhuhr ? 1 : (r.isRamadan ? 1 : 0));
        final offsetThenRound = roundPrayerTime(
          raw.add(Duration(minutes: offsetMin)),
          PrayerTimeRounding.upToMinute,
        );
        final roundThenOffset = roundPrayerTime(
          raw,
          PrayerTimeRounding.upToMinute,
        ).add(Duration(minutes: offsetMin));
        if (offsetThenRound != roundThenOffset) orderDiffCount++;
      }
    }
    print(
      'Offset-then-round vs round-then-offset differences (Imsak/Dhuhr/Maghrib): $orderDiffCount',
    );

    fullReport[name] = {
      'days': ds.rows.length,
      'horizon_experiments': horizonOut,
      'asr_investigation': asrOut,
      'rounding_and_subsec': remOut,
      'f5_residual_seconds': f5Residuals,
      'dhuha_bennett_refraction_mismatch': dhuhaRefrMis,
      'offset_vs_round_order_diffs': orderDiffCount,
    };
  }

  // Evaluate Asr variants on F3 JPL DE421 Holdout (32 cases)
  print(
    '\n--- 4. ASR VARIANTS ON INDEPENDENT JPL DE421 (F3 HOLDOUT, 32 CASES) ---',
  );
  final jplRaw =
      jsonDecode(File(f3JplPath).readAsStringSync()) as Map<String, dynamic>;
  final jplRecs = jplRaw['records'] as List<dynamic>;
  final jplAsrOut = <String, Object?>{};
  for (final v in [
    'F5_transit_decl',
    'F5_topo_transit_alt',
    'F5_iter_decl',
    'F5_refraction_bennett',
    'F5_classic_single_pass_transit',
    'F5_decl_00utc',
    'F5_decl_00wib',
    'F5_decl_12utc',
  ]) {
    final errs = <double>[];
    for (final item in jplRecs) {
      final rec = item as Map<String, dynamic>;
      final evs = rec['events_utc'] as Map<String, dynamic>;
      final win = rec['civil_window_utc'] as Map<String, dynamic>;
      final winStart = DateTime.parse(win['start'] as String).toUtc();
      final winEnd = DateTime.parse(win['end'] as String).toUtc();
      final civil = parseDate(rec['date'] as String);
      final coords = Coordinates(
        (rec['latitude'] as num).toDouble(),
        (rec['longitude'] as num).toDouble(),
      );
      SolarTime? selected;
      for (final off in [0, -1, 1]) {
        final cand = SolarTime(civil.add(Duration(days: off)), coords);
        final t = TimeComponents(
          cand.transit,
        ).utcDate(cand.date.year, cand.date.month, cand.date.day);
        if (!t.isBefore(winStart) && t.isBefore(winEnd)) {
          selected = cand;
          break;
        }
      }
      final pred = solveAsrVariant(selected!, v);
      final ref = DateTime.parse(evs['asr_shafii'] as String).toUtc();
      if (pred != null) {
        errs.add(pred.difference(ref).inMicroseconds.abs() / 1e6);
      }
    }
    errs.sort();
    final mae = errs.reduce((a, b) => a + b) / errs.length;
    final p95 = errs[(errs.length * 0.95).ceil() - 1];
    final maxE = errs.last;
    jplAsrOut[v] = {
      'samples': errs.length,
      'mae_sec': double.parse(mae.toStringAsFixed(3)),
      'p95_sec': double.parse(p95.toStringAsFixed(3)),
      'max_sec': double.parse(maxE.toStringAsFixed(3)),
    };
    print(
      '${v.padRight(31)} | n=${errs.length} | MAE=${mae.toStringAsFixed(3)}s P95=${p95.toStringAsFixed(3)}s Max=${maxE.toStringAsFixed(3)}s',
    );
  }
  fullReport['jpl_f3_holdout_asr_variants'] = jplAsrOut;
  fullReport['script_sha256'] = sha256
      .convert(File(Platform.script.toFilePath()).readAsBytesSync())
      .toString();

  File('$outDir/f6_nu_parity_report.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(fullReport)}\n',
  );
  print('\nWrote $outDir/f6_nu_parity_report.json and detailed CSVs.');
}
