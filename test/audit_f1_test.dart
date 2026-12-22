import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

void main() {
  final day = DateTime.utc(2026, 5, 1);
  const coordinates = Coordinates(-6.2, 106.8);

  test('AUD-001 solar transits do not jump or repeat near Date Line', () {
    DateTime transit(DateTime date) => PrayerTimes(
      date: date,
      coordinates: const Coordinates(0, 179.9),
      calculationParameters: CalculationMethod.indonesian.parameters,
      precision: true,
    ).dhuhr;
    for (final start in [
      DateTime.utc(2026, 4, 17),
      DateTime.utc(2026, 6, 11),
    ]) {
      final difference = transit(
        start.add(const Duration(days: 1)),
      ).difference(transit(start));
      expect(difference, greaterThan(const Duration(hours: 23)));
      expect(difference, lessThan(const Duration(hours: 25)));
    }
  });

  test('AUD-001 civil-day windows select Samoa solar day', () {
    CivilDayWindow window(DateTime date) => CivilDayWindow(
      start: date.subtract(const Duration(hours: 13)),
      end: date.add(const Duration(hours: 11)),
    );
    final date = DateTime.utc(2026, 1, 15);
    final times = PrayerTimes(
      date: date,
      coordinates: const Coordinates(-13.833, -171.75),
      calculationParameters: CalculationMethod.indonesian.parameters,
      civilDayWindow: window,
      precision: true,
    );
    expect(times.dhuhr.isBefore(window(date).end), isTrue);
    expect(times.dhuhr.isBefore(window(date).start), isFalse);
    final tomorrow = PrayerTimes(
      date: date.add(const Duration(days: 1)),
      coordinates: const Coordinates(-13.833, -171.75),
      calculationParameters: CalculationMethod.indonesian.parameters,
      civilDayWindow: window,
      precision: true,
    );
    expect(times.fajrAfter, tomorrow.fajr);
    final instant = tomorrow.fajr.add(const Duration(minutes: 1));
    expect(times.currentPrayer(date: instant), Prayer.fajr);
    expect(
      times.currentPrayer(
        date: instant,
        locationDate: date.add(const Duration(days: 1)),
      ),
      Prayer.fajr,
    );
    expect(
      () => times.currentPrayer(date: instant, locationDate: date),
      throwsArgumentError,
    );
  });

  test('AUD-001 accepts 23 and 25 hour local days across DST transitions', () {
    final spring = DateTime.utc(2026, 3, 8);
    final autumn = DateTime.utc(2026, 11, 1);
    CivilDayWindow newYork(DateTime date) {
      int offset(DateTime d) =>
          d.isAfter(spring) && !d.isAfter(autumn) ? -4 : -5;
      final next = date.add(const Duration(days: 1));
      return CivilDayWindow(
        start: date.subtract(Duration(hours: offset(date))),
        end: next.subtract(Duration(hours: offset(next))),
      );
    }

    for (final day in [spring, autumn]) {
      final times = PrayerTimes(
        date: day,
        coordinates: const Coordinates(40.7128, -74.006),
        calculationParameters: CalculationMethod.northAmerica.parameters,
        civilDayWindow: newYork,
        precision: true,
      );
      expect(times.dhuhr.isBefore(newYork(day).end), isTrue);
      expect(times.dhuhr.isBefore(newYork(day).start), isFalse);
    }
    expect(
      newYork(spring).end.difference(newYork(spring).start),
      const Duration(hours: 23),
    );
    expect(
      newYork(autumn).end.difference(newYork(autumn).start),
      const Duration(hours: 25),
    );
  });

  test('AUD-001 rejects noncontiguous civil-day windows', () {
    CivilDayWindow broken(DateTime date) =>
        CivilDayWindow(start: date, end: date.add(const Duration(hours: 23)));
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: CalculationMethod.indonesian.parameters,
        civilDayWindow: broken,
      ),
      throwsArgumentError,
    );
  });

  test('AUD-001 supports extreme and fractional-hour UTC offsets', () {
    final cases = <({Coordinates coordinates, Duration offset})>[
      (
        coordinates: const Coordinates(1.87, -157.43),
        offset: const Duration(hours: 14),
      ),
      (
        coordinates: const Coordinates(-43.95, -176.56),
        offset: const Duration(hours: 12, minutes: 45),
      ),
      (
        coordinates: const Coordinates(27.72, 85.32),
        offset: const Duration(hours: 5, minutes: 45),
      ),
      (
        coordinates: const Coordinates(0, -179),
        offset: const Duration(hours: -12),
      ),
    ];
    for (final item in cases) {
      CivilDayWindow window(DateTime date) => CivilDayWindow(
        start: date.subtract(item.offset),
        end: date.add(const Duration(days: 1)).subtract(item.offset),
      );
      for (final date in [
        DateTime.utc(2024, 2, 29),
        DateTime.utc(2026, 12, 31),
      ]) {
        final times = PrayerTimes(
          date: date,
          coordinates: item.coordinates,
          calculationParameters: CalculationMethod.indonesian.parameters,
          civilDayWindow: window,
          precision: true,
        );
        expect(times.dhuhr.isBefore(window(date).start), isFalse);
        expect(times.dhuhr.isBefore(window(date).end), isTrue);
      }
    }
  });

  test('AUD-002 fixed Isya interval is not reduced to sunset', () {
    for (final method in [
      CalculationMethod.ummAlQura,
      CalculationMethod.qatar,
    ]) {
      expect(
        () => PrayerTimes(
          date: day,
          coordinates: coordinates,
          calculationParameters: method.parameters.copyWith(
            highLatitudeRule: HighLatitudeRule.twilightAngle,
          ),
          precision: true,
        ),
        throwsArgumentError,
      );
      for (final rule in [
        HighLatitudeRule.middleOfTheNight,
        HighLatitudeRule.seventhOfTheNight,
      ]) {
        final times = PrayerTimes(
          date: day,
          coordinates: coordinates,
          calculationParameters: method.parameters.copyWith(
            highLatitudeRule: rule,
          ),
          precision: true,
        );
        expect(
          times.isha.difference(times.maghrib),
          const Duration(minutes: 90),
        );
      }
    }
  });

  test('AUD-002 angle and interval modes across rules and latitudes', () {
    for (final latitude in [-6.2, 60.0, -60.0, 75.0]) {
      for (final date in [
        DateTime.utc(2026, 3, 20),
        DateTime.utc(2026, 6, 21),
        DateTime.utc(2026, 12, 21),
      ]) {
        for (final rule in HighLatitudeRule.values) {
          for (final interval in [null, 90]) {
            final params = CalculationMethod.other.parameters.copyWith(
              fajrAngle: 18,
              ishaAngle: 18,
              ishaInterval: interval,
              highLatitudeRule: rule,
            );
            final times = PrayerTimes(
              date: date,
              coordinates: Coordinates(latitude, 0),
              calculationParameters: params,
              precision: true,
            );
            final isha = times.eventForPrayer(Prayer.isha);
            if (isha.isAvailable) {
              expect(
                isha.time!.isBefore(times.maghrib),
                isFalse,
                reason: '$latitude $date $rule interval=$interval',
              );
              expect(
                isha.time,
                isNot(times.maghrib),
                reason: '$latitude $date $rule interval=$interval',
              );
            } else {
              expect(
                times.eventForPrayer(Prayer.maghrib).source,
                PrayerEventSource.highLatitudeFallback,
              );
              expect(() => times.isha, throwsStateError);
            }
          }
        }
      }
    }
  });

  test('AUD-002 incoherent polar Isya is explicitly unavailable', () {
    final times = PrayerTimes(
      date: DateTime.utc(2026, 12, 21),
      coordinates: const Coordinates(75, 0),
      calculationParameters: CalculationMethod.other.parameters.copyWith(
        fajrAngle: 18,
        ishaAngle: 18,
      ),
      precision: true,
    );
    expect(
      times.eventForPrayer(Prayer.maghrib).source,
      PrayerEventSource.highLatitudeFallback,
    );
    expect(
      times.eventForPrayer(Prayer.isha).source,
      PrayerEventSource.unavailable,
    );
    expect(times.eventForPrayer(Prayer.isha).time, isNull);
    expect(() => times.isha, throwsStateError);
    expect(times.nextPrayer(date: times.dhuhr), isA<Prayer>());
    expect(times.currentPrayer(date: times.dhuhr), isA<Prayer>());
  });

  test('AUD-006 later lookups use a snapshot of adjustment maps', () {
    final parameters = CalculationMethod.indonesian.parameters;
    final times = PrayerTimes(
      date: day,
      coordinates: coordinates,
      calculationParameters: parameters,
      precision: true,
    );
    final original = times.fajrAfter;
    parameters.adjustments[Prayer.fajr] = 10;
    final next = times.nextPrayerDetails(
      at: original.subtract(const Duration(minutes: 1)),
      locationDate: day.add(const Duration(days: 1)),
      options: const NextPrayerOptions(imsakPolicy: ImsakPolicy.never),
    );
    expect(next.prayer, Prayer.fajr);
    expect(next.time, original);
  });

  test(
    'AUD-006 adjacent-day callbacks are snapshotted for repeated lookups',
    () {
      var ramadan = false;
      var offset = 7;
      CivilDayWindow window(DateTime date) => CivilDayWindow(
        start: date.subtract(Duration(hours: offset)),
        end: date.add(Duration(hours: 24 - offset)),
      );
      final times = PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: CalculationMethod.lfnu.parameters,
        precision: true,
        isRamadanOn: (_) => ramadan,
        civilDayWindow: window,
      );
      final tomorrow = day.add(const Duration(days: 1));
      final at = times.fajrAfter.subtract(const Duration(minutes: 1));
      final options = const NextPrayerOptions(imsakPolicy: ImsakPolicy.never);
      final before = times.nextPrayerDetails(
        at: at,
        locationDate: tomorrow,
        options: options,
      );
      ramadan = true;
      offset = 6;
      final after = times.nextPrayerDetails(
        at: at,
        locationDate: tomorrow,
        options: options,
      );
      expect(after.time, before.time);
      expect(after.prayer, before.prayer);
    },
  );

  test('AUD-007 previous owner day Isya after midnight is not skipped', () {
    final parameters = CalculationMethod.indonesian.parameters;
    parameters.adjustments[Prayer.isha] = 360;
    final previous = PrayerTimes(
      date: day,
      coordinates: const Coordinates(0, 0),
      calculationParameters: parameters,
      precision: true,
    );
    final todayDate = day.add(const Duration(days: 1));
    final today = PrayerTimes(
      date: todayDate,
      coordinates: const Coordinates(0, 0),
      calculationParameters: parameters,
      precision: true,
    );
    final beforeIsha = previous.isha.subtract(const Duration(minutes: 1));
    expect(beforeIsha.isAfter(todayDate), isTrue);
    final next = today.nextPrayerDetails(
      at: beforeIsha,
      locationDate: todayDate,
      options: const NextPrayerOptions(imsakPolicy: ImsakPolicy.never),
    );
    expect(next.prayer, Prayer.isha);
    expect(next.time, previous.isha);
    expect(next.isNextDay, isFalse);
    expect(
      today.currentPrayer(date: beforeIsha, locationDate: todayDate),
      Prayer.maghrib,
    );
    expect(
      today.currentPrayer(date: previous.isha, locationDate: todayDate),
      Prayer.ishaBefore,
    );
  });

  test('AUD-007 stale schedule lookup also works backwards', () {
    final params = CalculationMethod.indonesian.parameters;
    final stale = PrayerTimes(
      date: DateTime.utc(2026, 6, 1),
      coordinates: const Coordinates(0, 0),
      calculationParameters: params,
      precision: true,
    );
    final reference = PrayerTimes(
      date: day,
      coordinates: const Coordinates(0, 0),
      calculationParameters: params,
      precision: true,
    );
    final instant = reference.fajr.add(const Duration(minutes: 1));
    expect(stale.currentPrayer(date: instant), Prayer.fajr);
    expect(stale.nextPrayer(date: instant), Prayer.sunrise);
  });

  test('AUD-007 finds delayed events owned more than one day earlier', () {
    final params = CalculationMethod.indonesian.parameters;
    params.adjustments[Prayer.isha] = 2000;
    final owner = PrayerTimes(
      date: day,
      coordinates: const Coordinates(0, 0),
      calculationParameters: params,
      precision: true,
    );
    final at = owner.isha.subtract(const Duration(seconds: 1));
    final localDay = DateTime.utc(at.year, at.month, at.day);
    expect(localDay.difference(day).inDays, greaterThanOrEqualTo(2));
    final result = owner.nextPrayerDetails(
      at: at,
      locationDate: localDay,
      options: const NextPrayerOptions(
        imsakPolicy: ImsakPolicy.never,
        skip: {
          Prayer.fajr,
          Prayer.sunrise,
          Prayer.dhuha,
          Prayer.dhuhr,
          Prayer.asr,
          Prayer.maghrib,
        },
      ),
    );
    expect(result.prayer, Prayer.isha);
    expect(result.time, owner.isha);
    expect(result.ownerDate, day);
    expect(result.isNextDay, isFalse);
  });

  test('AUD-007 tied events have deterministic boundary behavior', () {
    final params = CalculationMethod.indonesian.parameters;
    params.adjustments[Prayer.imsak] = 10;
    final tied = PrayerTimes(
      date: day,
      coordinates: coordinates,
      calculationParameters: params,
      precision: true,
    );
    expect(tied.imsak, tied.fajr);
    expect(tied.currentPrayer(date: tied.fajr, locationDate: day), Prayer.fajr);
    final next = tied.nextPrayerDetails(
      at: tied.fajr.subtract(const Duration(seconds: 1)),
      locationDate: day,
      options: const NextPrayerOptions(imsakPolicy: ImsakPolicy.always),
    );
    expect(next.prayer, Prayer.imsak);
  });

  test('AUD-007 skipping all events produces a bounded explicit error', () {
    final times = PrayerTimes(
      date: day,
      coordinates: coordinates,
      calculationParameters: CalculationMethod.indonesian.parameters,
    );
    expect(
      () => times.nextPrayerDetails(
        at: times.fajr,
        locationDate: day,
        options: NextPrayerOptions(skip: Prayer.values.toSet()),
      ),
      throwsArgumentError,
    );
  });

  test('AUD-007 next event is the earliest eligible owner-day event', () {
    for (final coordinates in [
      const Coordinates(-6.2, 106.8),
      const Coordinates(40.7128, -74.006),
      const Coordinates(60, 10),
    ]) {
      final params = CalculationMethod.indonesian.parameters;
      params.adjustments[Prayer.isha] = 360;
      final today = PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: params,
        precision: true,
      );
      final candidates = <({Prayer prayer, DateTime time, DateTime owner})>[];
      for (var offset = -3; offset <= 3; offset++) {
        final owner = day.add(Duration(days: offset));
        final schedule = PrayerTimes(
          date: owner,
          coordinates: coordinates,
          calculationParameters: params,
          precision: true,
        );
        for (final prayer in [
          Prayer.fajr,
          Prayer.sunrise,
          Prayer.dhuha,
          Prayer.dhuhr,
          Prayer.asr,
          Prayer.maghrib,
          Prayer.isha,
        ]) {
          final time = schedule.eventForPrayer(prayer).time;
          if (time != null) {
            candidates.add((prayer: prayer, time: time, owner: owner));
          }
        }
      }
      for (final hour in [0, 4, 12, 18, 23]) {
        final at = day.add(Duration(hours: hour));
        final future =
            candidates.where((item) => item.time.isAfter(at)).toList()
              ..sort((a, b) {
                final time = a.time.compareTo(b.time);
                if (time != 0) return time;
                final owner = a.owner.compareTo(b.owner);
                return owner != 0
                    ? owner
                    : a.prayer.index.compareTo(b.prayer.index);
              });
        final result = today.nextPrayerDetails(
          at: at,
          locationDate: day,
          options: const NextPrayerOptions(imsakPolicy: ImsakPolicy.never),
        );
        expect(result.time, future.first.time);
        expect(result.prayer, future.first.prayer);
        expect(result.ownerDate, future.first.owner);
      }
    }
  });

  test('AUD-008 invalid coordinates fail at runtime', () {
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: Coordinates(double.nan, 0),
        calculationParameters: CalculationMethod.indonesian.parameters,
      ),
      throwsA(anyOf(isA<ArgumentError>(), isA<AssertionError>())),
    );
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: const Coordinates(0, 0, elevation: double.infinity),
        calculationParameters: CalculationMethod.indonesian.parameters,
      ),
      throwsArgumentError,
    );
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: CalculationMethod.other.parameters,
      ),
      throwsArgumentError,
    );
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: CalculationMethod.indonesian.parameters.copyWith(
          fajrAngle: double.nan,
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: CalculationMethod.indonesian.parameters.copyWith(
          ishaInterval: -1,
        ),
      ),
      throwsArgumentError,
    );
  });

  test('AUD-008 nullable calculation options can be cleared explicitly', () {
    final params = CalculationMethod.ummAlQura.parameters.copyWith(
      dhuhaAngle: 4.5,
      maghribAngle: 4,
      madhab: Madhab.hanafi,
      shafaq: Shafaq.general,
      highLatitudeRule: HighLatitudeRule.seventhOfTheNight,
    );
    final cleared = params.copyWith(
      clearIshaInterval: true,
      clearDhuhaAngle: true,
      clearMaghribAngle: true,
      clearMadhab: true,
      clearShafaq: true,
      clearHighLatitudeRule: true,
    );
    expect(cleared.ishaInterval, isNull);
    expect(cleared.dhuhaAngle, isNull);
    expect(cleared.maghribAngle, isNull);
    expect(cleared.madhab, isNull);
    expect(cleared.shafaq, isNull);
    expect(cleared.highLatitudeRule, isNull);
  });

  test('AUD-008 rejects extreme offsets before timeline construction', () {
    final params = CalculationMethod.indonesian.parameters;
    params.adjustments[Prayer.isha] = 1000000;
    expect(
      () => PrayerTimes(
        date: day,
        coordinates: coordinates,
        calculationParameters: params,
      ),
      throwsArgumentError,
    );
  });
}
