import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/islamic_utility.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:test/test.dart';

import '../scripts/reference_time_comparison.dart';

const _jeparaPath =
    'test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json';
const _bangsriPath = 'test/data/reference/lfnu/bangsri-2026.json';
const _jplPath = 'test/data/reference/astronomy/jpl-de421-2026.json';
const _f5UnseenPath =
    'test/data/reference/astronomy/f5-unseen-jpl-holdout.json';

const _events = <({Prayer prayer, String jeparaKey, String bangsriKey})>[
  (prayer: Prayer.imsak, jeparaKey: 'imsak', bangsriKey: 'imsak'),
  (prayer: Prayer.fajr, jeparaKey: 'fajr', bangsriKey: 'fajr'),
  (prayer: Prayer.sunrise, jeparaKey: 'sunrise', bangsriKey: 'sunrise'),
  (prayer: Prayer.dhuha, jeparaKey: 'duha', bangsriKey: 'dhuha'),
  (prayer: Prayer.dhuhr, jeparaKey: 'dhuhr', bangsriKey: 'dhuhr'),
  (prayer: Prayer.asr, jeparaKey: 'asr', bangsriKey: 'asr'),
  (prayer: Prayer.maghrib, jeparaKey: 'maghrib', bangsriKey: 'maghrib'),
  (prayer: Prayer.isha, jeparaKey: 'isha', bangsriKey: 'isha'),
];

DateTime _parseDate(String value) {
  final parts = value.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}

CivilDayWindow _jakartaWindow(DateTime date) => CivilDayWindow(
  start: date.subtract(const Duration(hours: 7)),
  end: date.add(const Duration(hours: 17)),
);

PrayerTimeRounding _webPdfRounding(Prayer prayer) => prayer == Prayer.sunrise
    ? PrayerTimeRounding.nearestMinute
    : PrayerTimeRounding.upToMinute;

void main() {
  group('F5 LFNU regression guards (default topocentric model)', () {
    test('locks Jepara diagnostic/holdout parity and Ramadan Maghrib', () {
      final raw =
          jsonDecode(File(_jeparaPath).readAsStringSync())
              as Map<String, dynamic>;
      final meta = raw['metadata'] as Map<String, dynamic>;
      final loc = meta['coordinates'] as Map<String, dynamic>;
      final records = raw['records'] as List<dynamic>;
      final coordinates = Coordinates(
        (loc['latitude'] as num).toDouble(),
        (loc['longitude'] as num).toDouble(),
        elevation: (meta['elevation_m'] as num).toDouble(),
      );

      final ramadanDays = <DateTime, bool>{
        for (final item in records)
          _parseDate((item as Map<String, dynamic>)['date'] as String):
              item['is_ramadan'] as bool,
      };

      final perEventMismatches = {for (final e in _events) e.jeparaKey: 0};
      var diagnosticMismatches = 0;
      var holdoutMismatches = 0;
      var ramadanMaghribMismatches = 0;
      var maxAbsErrorMinutes = 0;

      for (final item in records) {
        final record = item as Map<String, dynamic>;
        final date = _parseDate(record['date'] as String);
        final isRamadan = record['is_ramadan'] as bool;
        final isHoldout =
            date.year == 2027 && (date.month <= 4 || date.month == 9);
        final schedule = PrayerTimes(
          date: date,
          coordinates: coordinates,
          // Preserve the published F5 baseline prior to automatic LFNU
          // compatibility, using identical angles and offsets.
          calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
            method: CalculationMethod.other,
          ),
          displayRounding: _webPdfRounding,
          isRamadanOn: (d) => ramadanDays[d] ?? false,
          civilDayWindow: _jakartaWindow,
        );

        // Imsak must remain exactly 10 minutes before Fajr both before and
        // after minute rounding.
        expect(
          schedule
              .effectiveTimeForPrayer(Prayer.fajr)
              .difference(schedule.effectiveTimeForPrayer(Prayer.imsak))
              .inMinutes,
          10,
        );
        expect(schedule.fajr.difference(schedule.imsak).inMinutes, 10);

        for (final event in _events) {
          final comparison = compareReferenceTime(
            actualUtc: schedule.timeForPrayer(event.prayer),
            sourceDate: date,
            sourceClock: record[event.jeparaKey] as String,
            utcOffset: const Duration(hours: 7),
          );
          final absMin = (comparison.signedErrorSeconds.abs() / 60).round();
          if (absMin > maxAbsErrorMinutes) maxAbsErrorMinutes = absMin;
          if (!comparison.dateAndMinuteMatch) {
            perEventMismatches[event.jeparaKey] =
                perEventMismatches[event.jeparaKey]! + 1;
            if (isHoldout) {
              holdoutMismatches++;
            } else {
              diagnosticMismatches++;
            }
            if (isRamadan && event.prayer == Prayer.maghrib) {
              ramadanMaghribMismatches++;
            }
          }
        }
      }

      // F4 Meeus-topocentric baseline for comparison (total 109: diag 56 / hold 53):
      // {'imsak': 12, 'fajr': 12, 'sunrise': 7, 'duha': 16, 'dhuhr': 5, 'asr': 50, 'maghrib': 2, 'isha': 5}
      // F5 VSOP87D-topocentric integrated candidate (total 109: diag 57 / hold 52):
      expect(perEventMismatches, {
        'imsak': 11,
        'fajr': 11,
        'sunrise': 5,
        'duha': 14,
        'dhuhr': 4,
        'asr': 50,
        'maghrib': 7,
        'isha': 7,
      });
      expect(diagnosticMismatches, 57);
      expect(holdoutMismatches, 52);
      expect(ramadanMaghribMismatches, 0);
      expect(maxAbsErrorMinutes, 1);
    });

    test('locks Bangsri parity and Ramadan Maghrib under topocentric model', () {
      final raw =
          jsonDecode(File(_bangsriPath).readAsStringSync())
              as Map<String, dynamic>;
      final loc = raw['location'] as Map<String, dynamic>;
      final records = raw['records'] as List<dynamic>;
      final coordinates = Coordinates(
        (loc['latitude'] as num).toDouble(),
        (loc['longitude'] as num).toDouble(),
        elevation: (loc['elevation_m'] as num).toDouble(),
      );

      final ramadanDays = <DateTime, bool>{
        for (final item in records)
          _parseDate((item as Map<String, dynamic>)['date'] as String):
              item['is_ramadan'] as bool,
      };

      final perEventMismatches = {for (final e in _events) e.bangsriKey: 0};
      var ramadanMaghribMismatches = 0;

      for (final item in records) {
        final record = item as Map<String, dynamic>;
        final date = _parseDate(record['date'] as String);
        final isRamadan = record['is_ramadan'] as bool;
        final published = record['times_wib'] as Map<String, dynamic>;
        final schedule = PrayerTimes(
          date: date,
          coordinates: coordinates,
          calculationParameters: CalculationMethod.lfnu.parameters.copyWith(
            method: CalculationMethod.other,
          ),
          displayRounding: _webPdfRounding,
          isRamadanOn: (d) => ramadanDays[d] ?? false,
          civilDayWindow: _jakartaWindow,
        );

        for (final event in _events) {
          final comparison = compareReferenceTime(
            actualUtc: schedule.timeForPrayer(event.prayer),
            sourceDate: date,
            sourceClock: published[event.bangsriKey] as String,
            utcOffset: const Duration(hours: 7),
          );
          if (!comparison.dateAndMinuteMatch) {
            perEventMismatches[event.bangsriKey] =
                perEventMismatches[event.bangsriKey]! + 1;
            if (isRamadan && event.prayer == Prayer.maghrib) {
              ramadanMaghribMismatches++;
            }
          }
        }
      }

      // F4 Meeus-topocentric baseline for comparison (total 74):
      // {'imsak': 7, 'fajr': 7, 'sunrise': 6, 'duha': 14, 'dhuhr': 5, 'asr': 31, 'maghrib': 2, 'isha': 2}
      // F5 VSOP87D-topocentric integrated candidate (total 52):
      expect(perEventMismatches, {
        'imsak': 2,
        'fajr': 2,
        'sunrise': 3,
        'dhuha': 5,
        'dhuhr': 2,
        'asr': 31,
        'maghrib': 4,
        'isha': 3,
      });
      // F4 baseline had 0/30 Ramadan Maghrib mismatches on Bangsri; F5 shifts
      // one day across the minute boundary (1/30, still within 1 minute).
      expect(ramadanMaghribMismatches, 1);
    });

    test('protects topocentric Asr astronomical accuracy against JPL DE421', () {
      final raw =
          jsonDecode(File(_jplPath).readAsStringSync()) as Map<String, dynamic>;
      final records = raw['records'] as List<dynamic>;
      final absErrorsSeconds = <double>[];

      for (final item in records) {
        final record = item as Map<String, dynamic>;
        final methods = record['method_events_utc'] as Map<String, dynamic>;
        final ind = methods['indonesian_20_18_shafii'] as Map<String, dynamic>;
        final refIso = ind['asr'] as String?;
        if (refIso == null) continue;
        final refUtc = DateTime.parse(refIso).toUtc();
        final date = _parseDate(record['date'] as String);
        final coords = Coordinates(
          (record['latitude'] as num).toDouble(),
          (record['longitude'] as num).toDouble(),
        );
        final solar = SolarTime(date, coords);
        final altitude = solar.afternoonAltitude(1.0);
        if (!altitude.isFinite) continue;
        final hour = solar.hourAngle(altitude, true);
        if (!hour.isFinite) continue;
        final predicted = DateTime.utc(
          date.year,
          date.month,
          date.day,
        ).add(Duration(microseconds: (hour * 3600 * 1e6).round()));
        absErrorsSeconds.add(
          predicted.difference(refUtc).inMicroseconds.abs() / 1e6,
        );
      }

      expect(absErrorsSeconds.length, greaterThanOrEqualTo(30));
      final mae =
          absErrorsSeconds.reduce((a, b) => a + b) / absErrorsSeconds.length;
      final maxErr = absErrorsSeconds.reduce((a, b) => a > b ? a : b);
      // Guards against reverting Asr declination to 00:00 UTC (~63s MAE, >1000s max).
      expect(mae, lessThanOrEqualTo(1.5));
      expect(maxErr, lessThanOrEqualTo(3.0));
    });

    test(
      'matches F5 unseen 1995-2040 JPL DE421 holdout availability and accuracy',
      () {
        final raw =
            jsonDecode(File(_f5UnseenPath).readAsStringSync())
                as Map<String, dynamic>;
        final records = raw['records'] as List<dynamic>;
        expect(records, hasLength(40));

        var checkedEvents = 0;
        var matchedUnavailable = 0;
        var maxAbsErrorSec = 0.0;

        for (final item in records) {
          final rec = item as Map<String, dynamic>;
          final evs = rec['events_utc'] as Map<String, dynamic>;
          final win = rec['civil_window_utc'] as Map<String, dynamic>;
          final winStart = DateTime.parse(win['start'] as String).toUtc();
          final winEnd = DateTime.parse(win['end'] as String).toUtc();
          final prevStart = DateTime.parse(
            win['previous_start'] as String,
          ).toUtc();
          final nextEnd = DateTime.parse(win['next_end'] as String).toUtc();
          final date = _parseDate(rec['date'] as String);
          final coords = Coordinates(
            (rec['latitude'] as num).toDouble(),
            (rec['longitude'] as num).toDouble(),
            elevation: (rec['elevation_m'] as num).toDouble(),
          );
          final params = CalculationMethod.muslimWorldLeague.parameters
              .copyWith(dhuhaAngle: 4.5);
          params.methodAdjustments[Prayer.dhuhr] = 0;

          final schedule = PrayerTimes(
            date: date,
            coordinates: coords,
            calculationParameters: params,
            precision: true,
            fallbackPolicy: PrayerFallbackPolicy.unavailable,
            civilDayWindow: (d) {
              if (d == date) {
                return CivilDayWindow(start: winStart, end: winEnd);
              }
              if (d.isBefore(date)) {
                return CivilDayWindow(start: prevStart, end: winStart);
              }
              return CivilDayWindow(start: winEnd, end: nextEnd);
            },
          );

          const map = <String, Prayer>{
            'transit': Prayer.dhuhr,
            'sunrise': Prayer.sunrise,
            'sunset': Prayer.maghrib,
            'asr_shafii': Prayer.asr,
            'fajr_18': Prayer.fajr,
            'isha_17': Prayer.isha,
            'dhuha_4_5': Prayer.dhuha,
          };
          for (final entry in map.entries) {
            checkedEvents++;
            final refIso = evs[entry.key] as String?;
            final res = schedule.eventForPrayer(entry.value);
            if (refIso == null) {
              expect(
                res.rawAstronomicalTime,
                isNull,
                reason: '${rec['location']} ${rec['date']} ${entry.key}',
              );
              matchedUnavailable++;
            } else {
              final refUtc = DateTime.parse(refIso).toUtc();
              final predUtc = res.rawAstronomicalTime;
              expect(
                predUtc,
                isNotNull,
                reason: '${rec['location']} ${rec['date']} ${entry.key}',
              );
              final errSec =
                  predUtc!.difference(refUtc).inMicroseconds.abs() / 1e6;
              if (errSec > maxAbsErrorSec) maxAbsErrorSec = errSec;
            }
          }
        }

        expect(checkedEvents, 280);
        expect(matchedUnavailable, 11);
        expect(maxAbsErrorSec, lessThanOrEqualTo(1.0));
      },
    );
  });
}
