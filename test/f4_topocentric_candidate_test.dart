import 'package:test/test.dart';
import 'dart:convert';
import 'dart:io';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/islamic_utility.dart';

import 'package:islamic_utility/src/core/topocentric_solar.dart';

void main() {
  test('AUD-005 candidate detects short crossing with same-sign endpoints', () {
    double curve(double x) => (x - .1000) * (x - .1010);
    final result = searchCandidateCrossing(0, .5, curve, afterTransit: false);
    expect(result.status, 'crossing');
    expect(result.hour!, closeTo(.101 * 24, 1e-6));
  });

  test('AUD-005 candidate distinguishes no root and numeric failure', () {
    final absent = searchCandidateCrossing(
      0,
      .5,
      (x) => (x - .1) * (x - .1) + .01,
      afterTransit: false,
    );
    expect(absent.status, 'no_crossing_in_model');
    final failure = searchCandidateCrossing(
      0,
      .5,
      (_) => double.nan,
      afterTransit: false,
    );
    expect(failure.status, 'numeric_failure');
  });

  test('AUD-005 exact endpoint is returned without moving the root', () {
    final result = searchCandidateCrossing(
      0,
      .5,
      (x) => x,
      afterTransit: false,
    );
    expect(result.status, 'crossing');
    expect(result.hour, 0);
  });

  test('AUD-005 Asr below the horizon is marked as an invalid dependency', () {
    final times = PrayerTimes(
      date: DateTime.utc(2026, 1, 15),
      coordinates: const Coordinates(69.6492, 18.9553),
      calculationParameters: CalculationMethod.indonesian.parameters,
      precision: true,
    );
    final asr = times.eventForPrayer(Prayer.asr);
    expect(asr.rawAstronomicalTime, isNull);
    expect(asr.source, PrayerEventSource.highLatitudeFallback);
    expect(asr.fallbackReason, PrayerFallbackReason.invalidSolarGeometry);
    final strict = PrayerTimes(
      date: DateTime.utc(2026, 1, 15),
      coordinates: const Coordinates(69.6492, 18.9553),
      calculationParameters: CalculationMethod.indonesian.parameters,
      fallbackPolicy: PrayerFallbackPolicy.unavailable,
    );
    expect(
      strict.eventForPrayer(Prayer.asr).source,
      PrayerEventSource.unavailable,
    );
  });

  test(
    'AUD-005 experimental candidate identifies all three oracle crossings',
    () {
      final fixture =
          jsonDecode(
                File(
                  'test/data/reference/astronomy/f4-near-grazing-oracle.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final cases = <String>{
        '2026-06-21/65.73/sunrise',
        '2026-06-21/65.73/sunset',
        '2026-12-21/-65.73/sunset',
      };
      var matched = 0;
      for (final raw in fixture['records'] as List<dynamic>) {
        final row = raw as Map<String, dynamic>;
        final parts = (row['date'] as String)
            .split('-')
            .map(int.parse)
            .toList();
        final solar = SolarTime(
          DateTime.utc(parts[0], parts[1], parts[2]),
          Coordinates((row['latitude'] as num).toDouble(), 0),
        );
        for (final event in ['sunrise', 'sunset']) {
          final key = '${row['date']}/${row['latitude']}/$event';
          if (!cases.contains(key)) continue;
          final result = solveTopocentric(
            solar,
            -50 / 60,
            afterTransit: event == 'sunset',
          );
          expect(result.status, 'crossing', reason: key);
          expect(result.hour, isNotNull, reason: key);
          matched++;
        }
      }
      expect(matched, 3);
    },
  );
}
