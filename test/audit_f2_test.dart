import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

void main() {
  test('prayer boundaries follow the displayed time', () {
    final date = DateTime.utc(2026, 1, 1);
    PrayerTimes schedule(bool precision) => PrayerTimes(
      date: date,
      coordinates: const Coordinates(-6.5227777778, 110.76, elevation: 64),
      calculationParameters: CalculationMethod.lfnu.parameters,
      precision: precision,
      boundary: PrayerTimeBoundary.display,
    );
    final exact = schedule(true);
    final rounded = schedule(false);
    final boundary = exact.maghrib;
    final legacy = PrayerTimes(
      date: date,
      coordinates: const Coordinates(-6.5227777778, 110.76, elevation: 64),
      calculationParameters: CalculationMethod.lfnu.parameters,
    );
    expect(
      legacy.currentPrayer(date: boundary, locationDate: date),
      Prayer.maghrib,
    );
    final legacyNext = legacy.nextPrayerDetails(
      at: boundary.subtract(const Duration(microseconds: 1)),
      locationDate: date,
    );
    expect(legacyNext.prayer, Prayer.maghrib);
    expect(legacyNext.time, boundary);
    expect(rounded.maghrib, isNot(boundary));
    expect(boundary.isBefore(rounded.maghrib), isTrue);
    expect(
      exact.currentPrayer(date: boundary, locationDate: date),
      Prayer.maghrib,
    );
    expect(
      rounded.currentPrayer(date: boundary, locationDate: date),
      isNot(Prayer.maghrib),
    );
    final next = rounded.nextPrayerDetails(at: boundary, locationDate: date);
    expect(next.prayer, Prayer.maghrib);
    expect(next.time, rounded.maghrib);
    expect(
      rounded.currentPrayer(date: rounded.maghrib, locationDate: date),
      Prayer.maghrib,
    );
    expect(
      rounded.nextPrayerDetails(at: rounded.maghrib, locationDate: date).prayer,
      isNot(Prayer.maghrib),
    );
  });

  test('official Hijri factory forwards display boundary', () async {
    final date = DateTime.utc(2026, 1, 1);
    final times = await PrayerTimes.withOfficialHijri(
      date: date,
      coordinates: const Coordinates(-6.5227777778, 110.76, elevation: 64),
      calculationParameters: CalculationMethod.lfnu.parameters,
      boundary: PrayerTimeBoundary.display,
    );
    final before = times.maghrib.subtract(const Duration(microseconds: 1));
    expect(
      times.nextPrayerDetails(at: before, locationDate: date).time,
      times.maghrib,
    );
  });

  test('AUD-003 rounding handles seconds, fractions, and date rollover', () {
    final minute = DateTime.utc(2026, 12, 31, 23, 59);
    for (final seconds in [0, 1, 29, 30, 59]) {
      final instant = minute.add(Duration(seconds: seconds));
      expect(roundPrayerTime(instant, PrayerTimeRounding.exact), instant);
      expect(
        roundPrayerTime(instant, PrayerTimeRounding.nearestMinute),
        seconds < 30 ? minute : DateTime.utc(2027),
      );
      expect(
        roundPrayerTime(instant, PrayerTimeRounding.upToMinute),
        seconds == 0 ? minute : DateTime.utc(2027),
      );
    }
    expect(
      roundPrayerTime(
        minute.add(const Duration(microseconds: 1)),
        PrayerTimeRounding.upToMinute,
      ),
      DateTime.utc(2027),
    );
    expect(
      roundPrayerTime(
        minute.add(const Duration(seconds: 29, microseconds: 999999)),
        PrayerTimeRounding.nearestMinute,
      ),
      minute,
    );
    expect(
      roundPrayerTime(
        minute.add(const Duration(seconds: 30)),
        PrayerTimeRounding.nearestMinute,
      ),
      DateTime.utc(2027),
    );
    final beforeEpoch = DateTime.utc(1969, 12, 31, 23, 59, 59, 999, 999);
    expect(
      roundPrayerTime(beforeEpoch, PrayerTimeRounding.upToMinute),
      DateTime.utc(1970),
    );
  });

  test(
    'AUD-003 per-event rounding leaves effective and raw times unchanged',
    () {
      final date = DateTime.utc(2026, 1, 1);
      final params = CalculationMethod.lfnu.parameters;
      params.adjustments[Prayer.maghrib] = 2;
      final times = PrayerTimes(
        date: date,
        coordinates: const Coordinates(-6.5227777778, 110.76, elevation: 64),
        calculationParameters: params,
        isRamadanOn: (_) => true,
        displayRounding: (prayer) => prayer == Prayer.sunrise
            ? PrayerTimeRounding.nearestMinute
            : PrayerTimeRounding.upToMinute,
      );
      final maghrib = times.eventForPrayer(Prayer.maghrib);
      expect(maghrib.rawAstronomicalTime, isNotNull);
      expect(
        maghrib.effectiveTime!.difference(maghrib.rawAstronomicalTime!),
        const Duration(minutes: 3),
      );
      expect(
        maghrib.displayTime,
        roundPrayerTime(maghrib.effectiveTime!, PrayerTimeRounding.upToMinute),
      );
      expect(
        times.effectiveTimeForPrayer(Prayer.maghrib),
        maghrib.effectiveTime,
      );
      expect(times.eventForPrayer(Prayer.imsak).rawAstronomicalTime, isNull);
      expect(
        times.eventForPrayer(Prayer.imsak).dependencies,
        contains(Prayer.fajr),
      );
      expect(
        times.eventForPrayer(Prayer.imsak).source,
        PrayerEventSource.derivedOffset,
      );
    },
  );

  test('AUD-004 strict policy preserves normal events', () {
    final day = DateTime.utc(2026, 5, 1);
    final normal = PrayerTimes(
      date: day,
      coordinates: const Coordinates(-6.2, 106.8),
      calculationParameters: CalculationMethod.indonesian.parameters,
      fallbackPolicy: PrayerFallbackPolicy.unavailable,
      precision: true,
    );
    for (final prayer in [
      Prayer.fajr,
      Prayer.sunrise,
      Prayer.dhuhr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    ]) {
      final event = normal.eventForPrayer(prayer);
      expect(event.isAvailable, isTrue, reason: prayer.name);
      expect(event.source, PrayerEventSource.astronomical, reason: prayer.name);
      expect(event.rawAstronomicalTime, isNotNull, reason: prayer.name);
      expect(event.fallbackReason, isNull, reason: prayer.name);
    }
  });

  test('AUD-013 interval and offset events expose their dependencies', () {
    final date = DateTime.utc(2026, 5, 1);
    final times = PrayerTimes(
      date: date,
      coordinates: const Coordinates(-6.2, 106.8),
      calculationParameters: CalculationMethod.qatar.parameters,
      precision: true,
    );
    final isha = times.eventForPrayer(Prayer.isha);
    expect(isha.source, PrayerEventSource.calculationInterval);
    expect(isha.rawAstronomicalTime, isNull);
    expect(isha.solarDependencies, contains(SolarAnchor.sunset));
    final dhuha = times.eventForPrayer(Prayer.dhuha);
    expect(dhuha.source, PrayerEventSource.derivedOffset);
    expect(dhuha.rawAstronomicalTime, isNull);
    expect(dhuha.dependencies, contains(Prayer.sunrise));
  });

  test('rounding policy determines next event boundary and returned time', () {
    final day = DateTime.utc(2026, 5, 1);
    PrayerTimes schedule(PrayerTimeRounding policy) => PrayerTimes(
      date: day,
      coordinates: const Coordinates(-6.2, 106.8),
      calculationParameters: CalculationMethod.indonesian.parameters,
      displayRounding: (_) => policy,
      boundary: PrayerTimeBoundary.display,
    );
    for (final policy in PrayerTimeRounding.values) {
      final value = schedule(policy);
      final before = value.fajr.subtract(const Duration(microseconds: 1));
      final result = value.nextPrayerDetails(at: before, locationDate: day);
      expect(result.prayer, Prayer.fajr);
      expect(result.time, value.fajr);
      expect(
        value.currentPrayer(date: value.fajr, locationDate: day),
        Prayer.fajr,
      );
    }
  });

  test(
    'AUD-004 strict mode preserves raw crossing suppressed by method limit',
    () {
      PrayerTimes? found;
      for (final latitude in [48.0, 52.0, 55.0, 59.0, 62.0]) {
        for (final month in [4, 5, 6, 7, 8]) {
          final times = PrayerTimes(
            date: DateTime.utc(2026, month, 15),
            coordinates: Coordinates(latitude, 0),
            calculationParameters: CalculationMethod.indonesian.parameters
                .copyWith(highLatitudeRule: HighLatitudeRule.seventhOfTheNight),
            fallbackPolicy: PrayerFallbackPolicy.unavailable,
            precision: true,
          );
          final event = times.eventForPrayer(Prayer.fajr);
          if (event.rawAstronomicalTime != null &&
              event.fallbackReason == PrayerFallbackReason.methodLimit) {
            found = times;
            break;
          }
        }
        if (found != null) break;
      }
      expect(found, isNotNull);
      final result = found!.eventForPrayer(Prayer.fajr);
      expect(result.source, PrayerEventSource.unavailable);
      expect(result.effectiveTime, isNull);
      expect(result.rawAstronomicalTime, isNotNull);
      expect(
        result.solarDependencies,
        containsAll([SolarAnchor.sunrise, SolarAnchor.previousSunset]),
      );
    },
  );

  test(
    'AUD-004 polar estimates expose reason and strict policy suppresses them',
    () {
      for (final latitude in [69.6492, -69.6492]) {
        for (final date in [
          DateTime.utc(2026, 6, 21),
          DateTime.utc(2026, 12, 21),
        ]) {
          PrayerTimes schedule(PrayerFallbackPolicy policy) => PrayerTimes(
            date: date,
            coordinates: Coordinates(latitude, 18.9553),
            calculationParameters: CalculationMethod.indonesian.parameters,
            fallbackPolicy: policy,
            precision: true,
          );
          final estimated = schedule(PrayerFallbackPolicy.legacyEstimate);
          final strict = schedule(PrayerFallbackPolicy.unavailable);
          final sunrise = estimated.eventForPrayer(Prayer.sunrise);
          expect(sunrise.source, PrayerEventSource.highLatitudeFallback);
          expect(sunrise.rawAstronomicalTime, isNull);
          expect(
            sunrise.fallbackReason,
            PrayerFallbackReason.horizonCrossingUnavailable,
          );
          expect(strict.eventForPrayer(Prayer.sunrise).effectiveTime, isNull);
          expect(
            strict.eventForPrayer(Prayer.sunrise).source,
            PrayerEventSource.unavailable,
          );
          expect(() => strict.sunrise, throwsStateError);
          expect(
            strict
                .nextPrayerDetails(
                  at: date.add(const Duration(hours: 12)),
                  locationDate: date,
                )
                .time,
            isNotNull,
          );
          expect(() => SunnahTimes(strict), throwsStateError);
        }
      }
    },
  );

  test(
    'AUD-013 Sunnah fractions use effective times without double rounding',
    () {
      final date = DateTime.utc(2026, 1, 1);
      PrayerTimes schedule(bool precision) => PrayerTimes(
        date: date,
        coordinates: const Coordinates(-6.2, 106.8),
        calculationParameters: CalculationMethod.indonesian.parameters,
        precision: precision,
      );
      final exact = schedule(true);
      final displayed = schedule(false);
      final a = SunnahTimes(exact);
      final b = SunnahTimes(displayed);
      final start = exact.effectiveTimeForPrayer(Prayer.maghrib);
      final duration = exact
          .effectiveTimeForPrayer(Prayer.fajrAfter)
          .difference(start);
      expect(a.middleOfTheNight, start.add(duration ~/ 2));
      expect(a.lastThirdOfTheNight, start.add(duration * 2 ~/ 3));
      expect(b.middleOfTheNight, a.middleOfTheNight);
      expect(b.lastThirdOfTheNight, a.lastThirdOfTheNight);
      expect(b.usesFallback, isFalse);
      expect(b.maghribDependency.effectiveTime, start);
      expect(
        b.fajrAfterDependency.effectiveTime,
        exact.effectiveTimeForPrayer(Prayer.fajrAfter),
      );
      final rounded = SunnahTimes(displayed, precision: false);
      expect(
        rounded.middleOfTheNight,
        roundPrayerTime(a.middleOfTheNight, PrayerTimeRounding.nearestMinute),
      );
    },
  );

  test('AUD-013 Sunnah rejects nonpositive intervals and marks estimates', () {
    final day = DateTime.utc(2026, 6, 21);
    final polar = PrayerTimes(
      date: day,
      coordinates: const Coordinates(69.6492, 18.9553),
      calculationParameters: CalculationMethod.indonesian.parameters,
      precision: true,
    );
    expect(SunnahTimes(polar).usesFallback, isTrue);
    final params = CalculationMethod.indonesian.parameters;
    params.adjustments[Prayer.maghrib] = 1000;
    params.adjustments[Prayer.fajr] = -1000;
    final invalid = PrayerTimes(
      date: day,
      coordinates: const Coordinates(-6.2, 106.8),
      calculationParameters: params,
      precision: true,
    );
    expect(() => SunnahTimes(invalid), throwsStateError);
  });
}
