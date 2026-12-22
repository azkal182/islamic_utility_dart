import 'package:islamic_utility/src/core/astronomy.dart';
import 'package:islamic_utility/src/calendar_hijri/hijri_calendar.dart';
import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/calculation_method.dart';
import 'package:islamic_utility/src/models/calculation_parameters.dart';
import 'package:islamic_utility/src/models/civil_day_window.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:islamic_utility/src/models/solar_observer_model.dart';
import 'package:islamic_utility/src/models/high_latitude_rule.dart';
import 'package:islamic_utility/src/models/madhab.dart';
import 'package:islamic_utility/src/models/prayer.dart';
import 'package:islamic_utility/src/models/shafaq.dart';
import 'package:islamic_utility/src/prayer/next_prayer_details.dart';
import 'package:islamic_utility/src/prayer/prayer_event_result.dart';
import 'package:islamic_utility/src/prayer/ramadan_calendar.dart';
import 'package:islamic_utility/src/prayer/prayer_time_rounding.dart';
import 'package:islamic_utility/src/prayer/prayer_fallback_policy.dart';
import 'package:islamic_utility/src/prayer/next_prayer_options.dart';
import 'dart:math' as math;

bool _estimatedRamadan(DateTime date) =>
    HijriCalendar().fromGregorian(date).month == 9;

T Function(DateTime) _memoizeDates<T>(T Function(DateTime) resolver) {
  final dates = <DateTime, T>{};
  return (date) {
    if (dates.containsKey(date)) return dates[date] as T;
    final value = resolver(date);
    if (dates.length >= 256) dates.remove(dates.keys.first);
    dates[date] = value;
    return value;
  };
}

PrayerTimeRoundingPolicy _memoizeRounding(PrayerTimeRoundingPolicy policy) {
  final values = <Prayer, PrayerTimeRounding>{};
  return (prayer) => values.putIfAbsent(prayer, () => policy(prayer));
}

/// A daily prayer schedule for one location.
///
/// Calculation parameter maps are copied on construction. Callbacks supplied
/// for Ramadan and civil-day windows must be deterministic for each civil date
/// throughout the lifetime of this schedule and its adjacent-day lookups.
///
/// The LFNU preset automatically applies its dataset-calibrated adjustments and
/// display rounding. Without a Ramadan resolver, all presets estimate Ramadan
/// using the calculated local Hijri calendar; this is not an official ruling.
class PrayerTimes {
  /// Builds a schedule after resolving official/cache-backed Hijri data.
  ///
  /// Supply a reusable [officialCalendar] configured with a backend to use
  /// official anchors. A fresh cache is used without a request. When the
  /// backend is omitted or unavailable, local calculation is
  /// used. Source metadata is available through [ramadanCalendar].
  /// The snapshot covers ten days either side of [date]; other dates use local
  /// fallback. Prepare and pass a wider [RamadanCalendar] for longer ranges.
  static Future<PrayerTimes> withOfficialHijri({
    required DateTime date,
    required Coordinates coordinates,
    required CalculationParameters calculationParameters,
    HijriCalendar? officialCalendar,
    bool precision = false,
    CivilDayWindowProvider? civilDayWindow,
    PrayerTimeRoundingPolicy? displayRounding,
    PrayerTimeBoundary boundary = PrayerTimeBoundary.effective,
    PrayerFallbackPolicy fallbackPolicy = PrayerFallbackPolicy.legacyEstimate,
    SolarObserverModel observerModel = SolarObserverModel.topocentric,
  }) async {
    final day = DateTime.utc(date.year, date.month, date.day);
    final calendar = await RamadanCalendar.prepare(
      from: day.subtract(const Duration(days: 10)),
      to: day.add(const Duration(days: 10)),
      officialCalendar: officialCalendar,
    );
    return PrayerTimes(
      date: day,
      coordinates: coordinates,
      calculationParameters: calculationParameters,
      precision: precision,
      civilDayWindow: civilDayWindow,
      displayRounding: displayRounding,
      boundary: boundary,
      fallbackPolicy: fallbackPolicy,
      observerModel: observerModel,
      ramadanCalendar: calendar,
    );
  }

  PrayerTimes({
    required DateTime date,
    required Coordinates coordinates,
    required CalculationParameters calculationParameters,
    bool precision = false,
    bool Function(DateTime date)? isRamadanOn,
    RamadanCalendar? ramadanCalendar,
    CivilDayWindowProvider? civilDayWindow,
    PrayerTimeRoundingPolicy? displayRounding,
    PrayerTimeBoundary boundary = PrayerTimeBoundary.effective,
    PrayerFallbackPolicy fallbackPolicy = PrayerFallbackPolicy.legacyEstimate,
    SolarObserverModel observerModel = SolarObserverModel.topocentric,
  }) : _date = DateTime.utc(date.year, date.month, date.day),
       _coordinates = coordinates,
       _parameters = calculationParameters.copyWith(),
       _precision = precision,
       _boundary = boundary,
       _displayRounding = displayRounding == null
           ? null
           : _memoizeRounding(displayRounding),
       _fallbackPolicy = fallbackPolicy,
       _observerModel = observerModel,
       _civilDayWindow = civilDayWindow == null
           ? null
           : _memoizeDates(civilDayWindow),
       _ramadanCalendar = ramadanCalendar,
       _isRamadanOn = _memoizeDates(
         isRamadanOn ?? ramadanCalendar?.isRamadanOn ?? _estimatedRamadan,
       ) {
    if (isRamadanOn != null && ramadanCalendar != null) {
      throw ArgumentError('Provide isRamadanOn or ramadanCalendar, not both.');
    }
    if (!coordinates.latitude.isFinite ||
        coordinates.latitude.abs() > 90 ||
        !coordinates.longitude.isFinite ||
        coordinates.longitude.abs() > 180 ||
        !coordinates.elevation.isFinite) {
      throw ArgumentError.value(
        coordinates,
        'coordinates',
        'coordinates and elevation must be finite, with latitude in [-90, 90] and longitude in [-180, 180]',
      );
    }
    void validateAngle(String name, double? value) {
      if (value != null && (!value.isFinite || value < 0 || value > 90)) {
        throw ArgumentError.value(
          value,
          name,
          'must be finite and between 0 and 90 degrees',
        );
      }
    }

    validateAngle('fajrAngle', _parameters.fajrAngle);
    validateAngle('ishaAngle', _parameters.ishaAngle);
    validateAngle('dhuhaAngle', _parameters.dhuhaAngle);
    validateAngle('maghribAngle', _parameters.maghribAngle);
    if ((_parameters.ishaInterval ?? 0) < 0) {
      throw ArgumentError.value(
        _parameters.ishaInterval,
        'ishaInterval',
        'must not be negative',
      );
    }
    int largest(Map<Prayer, int> values) => values.values.fold(
      0,
      (maximum, value) => math.max(maximum, value.abs()),
    );
    final adjustmentBound =
        largest(_parameters.adjustments) +
        largest(_parameters.methodAdjustments);
    final displacement =
        2 * adjustmentBound +
        _parameters.ramadanMaghribAdjustmentMinutes.abs() +
        math.max(
          _parameters.dhuhaOffsetMinutes.abs(),
          _parameters.ishaInterval ?? 0,
        ) +
        10;
    if (displacement > 10080) {
      throw ArgumentError(
        'Combined time adjustments and offsets must fit within seven days.',
      );
    }
    _timelineRadius = 2 + (displacement + 1439) ~/ 1440;
    if (_parameters.fajrAngle == 0 ||
        ((_parameters.ishaInterval ?? 0) == 0 && _parameters.ishaAngle == 0)) {
      throw ArgumentError(
        'Configure a positive Fajr angle and either a positive Isha angle or fixed Isha interval.',
      );
    }
    if ((_parameters.ishaInterval ?? 0) > 0 &&
        _parameters.highLatitudeRule == HighLatitudeRule.twilightAngle &&
        _parameters.ishaAngle == 0) {
      throw ArgumentError(
        'A fixed Isha interval cannot use twilightAngle with a zero Isha angle. Select a different high-latitude rule.',
      );
    }
    final civilBefore = _date.subtract(const Duration(days: 1));
    final civilAfter = _date.add(const Duration(days: 1));
    _isRamadanOn(civilBefore);
    _isRamadanOn(_date);
    _isRamadanOn(civilAfter);
    final windowProvider = _civilDayWindow;
    if (windowProvider != null) {
      final previousWindow = windowProvider(civilBefore);
      final todayWindow = windowProvider(_date);
      final nextWindow = windowProvider(civilAfter);
      if (previousWindow.end != todayWindow.start ||
          todayWindow.end != nextWindow.start) {
        throw ArgumentError(
          'Civil-day windows must be contiguous between adjacent dates.',
        );
      }
    }
    final solarTime = _solarTimeFor(_date);
    final solarTimeBefore = _solarTimeFor(civilBefore);
    final solarTimeAfter = _solarTimeFor(civilAfter);
    final solarDate = solarTime.date;
    final dateBefore = solarTimeBefore.date;
    final dateAfter = solarTimeAfter.date;

    final sunriseAvailable = solarTime.canReachAltitude(
      solarTime.horizonAltitude,
      afterTransit: false,
    );
    final sunsetAvailable = solarTime.canReachAltitude(
      solarTime.horizonAltitude,
      afterTransit: true,
    );
    final sunriseAfterAvailable = solarTimeAfter.canReachAltitude(
      solarTimeAfter.horizonAltitude,
      afterTransit: false,
    );
    final sunsetBeforeAvailable = solarTimeBefore.canReachAltitude(
      solarTimeBefore.horizonAltitude,
      afterTransit: true,
    );
    final fajrAngleAvailable = solarTime.canReachAltitude(
      -_parameters.fajrAngle,
      afterTransit: false,
    );
    final fajrAfterAngleAvailable = solarTimeAfter.canReachAltitude(
      -_parameters.fajrAngle,
      afterTransit: false,
    );
    final ishaAngleAvailable = solarTime.canReachAltitude(
      -_parameters.ishaAngle,
      afterTransit: true,
    );
    final ishaBeforeAngleAvailable = solarTimeBefore.canReachAltitude(
      -_parameters.ishaAngle,
      afterTransit: true,
    );

    final dhuhrTime = TimeComponents(
      solarTime.transit,
    ).utcDate(solarDate.year, solarDate.month, solarDate.day);
    final sunriseTime = _solarAnchor(
      solarTime,
      beforeTransit: true,
      isAvailable: sunriseAvailable,
      date: solarDate,
    );
    final sunsetTime = _solarAnchor(
      solarTime,
      beforeTransit: false,
      isAvailable: sunsetAvailable,
      date: solarDate,
    );
    final sunriseAfterTime = _solarAnchor(
      solarTimeAfter,
      beforeTransit: true,
      isAvailable: sunriseAfterAvailable,
      date: dateAfter,
    );
    final sunsetBeforeTime = _solarAnchor(
      solarTimeBefore,
      beforeTransit: false,
      isAvailable: sunsetBeforeAvailable,
      date: dateBefore,
    );

    final madhab = _parameters.madhab ?? Madhab.shafi;
    final asrAltitude = solarTime.afternoonAltitude(
      madhab.shadowLength.toDouble(),
      useUtcMidnightDeclination: _parameters.method == CalculationMethod.lfnu,
    );
    final asrAvailable =
        asrAltitude.isFinite &&
        solarTime.canReachAltitude(asrAltitude, afterTransit: true);
    final asrFallbackTime = dhuhrTime.add(
      Duration(
        microseconds: sunsetTime.difference(dhuhrTime).inMicroseconds ~/ 2,
      ),
    );
    final dhuhaAngle = _parameters.dhuhaAngle;
    final dhuhaAngleAvailable =
        dhuhaAngle != null &&
        solarTime.canReachAltitude(dhuhaAngle, afterTransit: false);
    final dhuhaTime = dhuhaAngleAvailable
        ? TimeComponents(
            solarTime.hourAngle(dhuhaAngle, false),
          ).utcDate(solarDate.year, solarDate.month, solarDate.day)
        : null;
    _dhuhaUsesSunrise = dhuhaTime == null;
    final asrTime = asrAvailable
        ? TimeComponents(
            solarTime.hourAngle(asrAltitude, true),
          ).utcDate(solarDate.year, solarDate.month, solarDate.day)
        : asrFallbackTime;

    final tomorrowSolarTime = solarTimeAfter;
    final tomorrowSunrise = _solarAnchor(
      tomorrowSolarTime,
      beforeTransit: true,
      isAvailable: tomorrowSolarTime.canReachAltitude(
        tomorrowSolarTime.horizonAltitude,
        afterTransit: false,
      ),
      date: dateAfter,
    );
    final previousNightDuration = sunriseTime.difference(sunsetBeforeTime);
    final currentNightDuration = tomorrowSunrise.difference(sunsetTime);

    DateTime? fajrCandidate;
    if (fajrAngleAvailable) {
      fajrCandidate = TimeComponents(
        solarTime.hourAngle(-_parameters.fajrAngle, false),
      ).utcDate(solarDate.year, solarDate.month, solarDate.day);
    }
    DateTime? fajrAfterCandidate;
    if (fajrAfterAngleAvailable) {
      fajrAfterCandidate = TimeComponents(
        solarTimeAfter.hourAngle(-_parameters.fajrAngle, false),
      ).utcDate(dateAfter.year, dateAfter.month, dateAfter.day);
    }
    final rawFajrCandidate = fajrCandidate;
    final rawFajrAfterCandidate = fajrAfterCandidate;

    if (_parameters.method == CalculationMethod.moonsightingCommittee &&
        _coordinates.latitude >= 55) {
      final previousNightFraction = Duration(
        microseconds: (previousNightDuration.inMicroseconds / 7).round(),
      );
      final currentNightFraction = Duration(
        microseconds: (currentNightDuration.inMicroseconds / 7).round(),
      );
      fajrCandidate = sunriseTime.subtract(previousNightFraction);
      fajrAfterCandidate = sunriseAfterTime.subtract(currentNightFraction);
    }

    final safeFajrTime = _safeFajr(sunriseTime, previousNightDuration);
    final fajrFallbackApplied =
        fajrCandidate == null || safeFajrTime.isAfter(fajrCandidate);
    var fajrTime = fajrCandidate ?? safeFajrTime;
    if (safeFajrTime.isAfter(fajrTime)) {
      fajrTime = safeFajrTime;
    }
    final safeFajrAfterTime = _safeFajr(
      sunriseAfterTime,
      currentNightDuration,
      year: civilAfter.year,
      dayOfYearValue: dayOfYear(civilAfter),
    );
    final fajrAfterFallbackApplied =
        fajrAfterCandidate == null ||
        safeFajrAfterTime.isAfter(fajrAfterCandidate);
    var fajrAfterTime = fajrAfterCandidate ?? safeFajrAfterTime;
    if (safeFajrAfterTime.isAfter(fajrAfterTime)) {
      fajrAfterTime = safeFajrAfterTime;
    }

    DateTime? ishaCandidate;
    DateTime? ishaBeforeCandidate;
    final ishaInterval = _parameters.ishaInterval ?? 0;
    if (ishaInterval > 0) {
      ishaCandidate = dateByAddingMinutes(sunsetTime, ishaInterval);
      ishaBeforeCandidate = dateByAddingMinutes(sunsetBeforeTime, ishaInterval);
    } else {
      if (ishaAngleAvailable) {
        ishaCandidate = TimeComponents(
          solarTime.hourAngle(-_parameters.ishaAngle, true),
        ).utcDate(solarDate.year, solarDate.month, solarDate.day);
      }
      if (ishaBeforeAngleAvailable) {
        ishaBeforeCandidate = TimeComponents(
          solarTimeBefore.hourAngle(-_parameters.ishaAngle, true),
        ).utcDate(dateBefore.year, dateBefore.month, dateBefore.day);
      }
    }
    final rawIshaCandidate = ishaInterval == 0 ? ishaCandidate : null;
    final rawIshaBeforeCandidate = ishaInterval == 0
        ? ishaBeforeCandidate
        : null;

    if (_parameters.method == CalculationMethod.moonsightingCommittee &&
        _coordinates.latitude >= 55) {
      final previousNightFraction = Duration(
        microseconds: (previousNightDuration.inMicroseconds / 7).round(),
      );
      final currentNightFraction = Duration(
        microseconds: (currentNightDuration.inMicroseconds / 7).round(),
      );
      ishaCandidate = sunsetTime.add(currentNightFraction);
      ishaBeforeCandidate = sunsetBeforeTime.add(previousNightFraction);
    }

    final safeIshaTime = _safeIsha(sunsetTime, currentNightDuration);
    final ishaFallbackApplied =
        ishaCandidate == null || safeIshaTime.isBefore(ishaCandidate);
    var ishaTime = ishaCandidate ?? safeIshaTime;
    if (safeIshaTime.isBefore(ishaTime)) {
      ishaTime = safeIshaTime;
    }
    final safeIshaBeforeTime = _safeIsha(
      sunsetBeforeTime,
      previousNightDuration,
      year: civilBefore.year,
      dayOfYearValue: dayOfYear(civilBefore),
    );
    final ishaBeforeFallbackApplied =
        ishaBeforeCandidate == null ||
        safeIshaBeforeTime.isBefore(ishaBeforeCandidate);
    var ishaBeforeTime = ishaBeforeCandidate ?? safeIshaBeforeTime;
    if (safeIshaBeforeTime.isBefore(ishaBeforeTime)) {
      ishaBeforeTime = safeIshaBeforeTime;
    }

    var maghribTime = sunsetTime;
    DateTime? rawMaghribTime = sunsetAvailable ? sunsetTime : null;
    if (_parameters.maghribAngle != null &&
        solarTime.canReachAltitude(
          -_parameters.maghribAngle!,
          afterTransit: true,
        )) {
      final angleBased = TimeComponents(
        solarTime.hourAngle(-1 * _parameters.maghribAngle!, true),
      ).utcDate(solarDate.year, solarDate.month, solarDate.day);
      if (sunsetTime.isBefore(angleBased) && ishaTime.isAfter(angleBased)) {
        maghribTime = angleBased;
        rawMaghribTime = angleBased;
      }
    }

    final fajrValue = _apply(Prayer.fajr, fajrTime);
    final sunriseValue = _apply(Prayer.sunrise, sunriseTime);
    final maghribValue = _apply(
      Prayer.maghrib,
      maghribTime,
      extraMinutes: _isRamadanOn(_date)
          ? _parameters.ramadanMaghribAdjustmentMinutes
          : 0,
    );

    final usesMoonsightingHighLatitudeRule =
        _parameters.method == CalculationMethod.moonsightingCommittee &&
        _coordinates.latitude >= 55;
    _eventSources = {
      Prayer.imsak: (fajrFallbackApplied || usesMoonsightingHighLatitudeRule)
          ? PrayerEventSource.highLatitudeFallback
          : PrayerEventSource.derivedOffset,
      Prayer.fajr: (fajrFallbackApplied || usesMoonsightingHighLatitudeRule)
          ? PrayerEventSource.highLatitudeFallback
          : PrayerEventSource.astronomical,
      Prayer.sunrise: sunriseAvailable
          ? PrayerEventSource.astronomical
          : PrayerEventSource.highLatitudeFallback,
      Prayer.dhuha: _parameters.dhuhaAngle != null
          ? (dhuhaAngleAvailable
                ? PrayerEventSource.astronomical
                : PrayerEventSource.highLatitudeFallback)
          : (sunriseAvailable
                ? PrayerEventSource.derivedOffset
                : PrayerEventSource.highLatitudeFallback),
      Prayer.dhuhr: PrayerEventSource.astronomical,
      Prayer.asr: asrAvailable
          ? PrayerEventSource.astronomical
          : PrayerEventSource.highLatitudeFallback,
      Prayer.maghrib: sunsetAvailable
          ? PrayerEventSource.astronomical
          : PrayerEventSource.highLatitudeFallback,
      Prayer.isha: !sunsetAvailable && ishaTime.isBefore(sunsetTime)
          ? PrayerEventSource.unavailable
          : ishaInterval > 0
          ? (!sunsetAvailable
                ? PrayerEventSource.highLatitudeFallback
                : (ishaFallbackApplied
                      ? PrayerEventSource.highLatitudeFallback
                      : PrayerEventSource.calculationInterval))
          : ((ishaFallbackApplied || usesMoonsightingHighLatitudeRule)
                ? PrayerEventSource.highLatitudeFallback
                : PrayerEventSource.astronomical),
      Prayer.ishaBefore:
          !sunsetBeforeAvailable && ishaBeforeTime.isBefore(sunsetBeforeTime)
          ? PrayerEventSource.unavailable
          : ishaInterval > 0
          ? (!sunsetBeforeAvailable
                ? PrayerEventSource.highLatitudeFallback
                : (ishaBeforeFallbackApplied
                      ? PrayerEventSource.highLatitudeFallback
                      : PrayerEventSource.calculationInterval))
          : ((ishaBeforeFallbackApplied || usesMoonsightingHighLatitudeRule)
                ? PrayerEventSource.highLatitudeFallback
                : PrayerEventSource.astronomical),
      Prayer.fajrAfter:
          (fajrAfterFallbackApplied || usesMoonsightingHighLatitudeRule)
          ? PrayerEventSource.highLatitudeFallback
          : PrayerEventSource.astronomical,
    };
    _fallbackReasons = {
      if (!sunriseAvailable)
        Prayer.sunrise: PrayerFallbackReason.horizonCrossingUnavailable,
      if (!sunsetAvailable)
        Prayer.maghrib: PrayerFallbackReason.horizonCrossingUnavailable,
      if (!asrAvailable)
        Prayer.asr: !asrAltitude.isFinite
            ? PrayerFallbackReason.invalidSolarGeometry
            : PrayerFallbackReason.altitudeCrossingUnavailableOrSolverFailure,
      if (fajrFallbackApplied || usesMoonsightingHighLatitudeRule)
        Prayer.fajr: rawFajrCandidate == null
            ? PrayerFallbackReason.altitudeCrossingUnavailableOrSolverFailure
            : PrayerFallbackReason.methodLimit,
      if (fajrAfterFallbackApplied || usesMoonsightingHighLatitudeRule)
        Prayer.fajrAfter: rawFajrAfterCandidate == null
            ? PrayerFallbackReason.altitudeCrossingUnavailableOrSolverFailure
            : PrayerFallbackReason.methodLimit,
      if (fajrFallbackApplied || usesMoonsightingHighLatitudeRule)
        Prayer.imsak: PrayerFallbackReason.dependencyFallback,
      if (_eventSources[Prayer.dhuha] == PrayerEventSource.highLatitudeFallback)
        Prayer.dhuha: _parameters.dhuhaAngle == null
            ? PrayerFallbackReason.dependencyFallback
            : PrayerFallbackReason.altitudeCrossingUnavailableOrSolverFailure,
      if (_eventSources[Prayer.isha] == PrayerEventSource.unavailable)
        Prayer.isha: PrayerFallbackReason.incoherentFallback
      else if (_eventSources[Prayer.isha] ==
          PrayerEventSource.highLatitudeFallback)
        Prayer.isha: !sunsetAvailable
            ? PrayerFallbackReason.dependencyFallback
            : (rawIshaCandidate == null && ishaInterval == 0
                  ? PrayerFallbackReason
                        .altitudeCrossingUnavailableOrSolverFailure
                  : PrayerFallbackReason.methodLimit),
      if (_eventSources[Prayer.ishaBefore] == PrayerEventSource.unavailable)
        Prayer.ishaBefore: PrayerFallbackReason.incoherentFallback
      else if (_eventSources[Prayer.ishaBefore] ==
          PrayerEventSource.highLatitudeFallback)
        Prayer.ishaBefore: !sunsetBeforeAvailable
            ? PrayerFallbackReason.dependencyFallback
            : (rawIshaBeforeCandidate == null && ishaInterval == 0
                  ? PrayerFallbackReason
                        .altitudeCrossingUnavailableOrSolverFailure
                  : PrayerFallbackReason.methodLimit),
    };
    if (_fallbackPolicy == PrayerFallbackPolicy.unavailable) {
      _eventSources.updateAll(
        (_, source) => source == PrayerEventSource.highLatitudeFallback
            ? PrayerEventSource.unavailable
            : source,
      );
    }
    _effectiveTimes = {
      Prayer.imsak: _apply(
        Prayer.imsak,
        fajrValue.subtract(const Duration(minutes: 10)),
      ),
      Prayer.fajr: fajrValue,
      Prayer.sunrise: sunriseValue,
      Prayer.dhuha: _apply(
        Prayer.dhuha,
        dhuhaTime ??
            sunriseValue.add(Duration(minutes: _parameters.dhuhaOffsetMinutes)),
      ),
      Prayer.dhuhr: _apply(Prayer.dhuhr, dhuhrTime),
      Prayer.asr: _apply(Prayer.asr, asrTime),
      Prayer.maghrib: maghribValue,
      Prayer.isha: _apply(Prayer.isha, ishaTime),
      Prayer.ishaBefore: _apply(Prayer.isha, ishaBeforeTime),
      Prayer.fajrAfter: _apply(Prayer.fajr, fajrAfterTime),
    };
    _rawTimes = {
      Prayer.fajr: rawFajrCandidate,
      Prayer.sunrise: sunriseAvailable ? sunriseTime : null,
      Prayer.dhuha: dhuhaAngleAvailable ? dhuhaTime : null,
      Prayer.dhuhr: dhuhrTime,
      Prayer.asr: asrAvailable ? asrTime : null,
      Prayer.maghrib: rawMaghribTime,
      Prayer.isha: rawIshaCandidate,
      Prayer.ishaBefore: rawIshaBeforeCandidate,
      Prayer.fajrAfter: rawFajrAfterCandidate,
    };
    _times = _effectiveTimes.map(
      (prayer, time) => MapEntry(
        prayer,
        roundPrayerTime(
          time,
          _displayRounding?.call(prayer) ??
              (_precision
                  ? PrayerTimeRounding.exact
                  : _parameters.method == CalculationMethod.lfnu &&
                        prayer != Prayer.sunrise
                  ? PrayerTimeRounding.upToMinute
                  : PrayerTimeRounding.nearestMinute),
        ),
      ),
    );
  }

  final DateTime _date;
  final Coordinates _coordinates;
  final CalculationParameters _parameters;
  final bool _precision;
  final PrayerTimeBoundary _boundary;
  final PrayerTimeRoundingPolicy? _displayRounding;
  final PrayerFallbackPolicy _fallbackPolicy;
  final SolarObserverModel _observerModel;
  final CivilDayWindowProvider? _civilDayWindow;
  late final int _timelineRadius;
  final bool Function(DateTime date) _isRamadanOn;
  final RamadanCalendar? _ramadanCalendar;

  /// Prepared Ramadan data and source metadata, when supplied.
  RamadanCalendar? get ramadanCalendar => _ramadanCalendar;
  final Map<DateTime, PrayerTimes> _adjacentSchedules = {};
  late final Map<Prayer, PrayerEventSource> _eventSources;
  late final Map<Prayer, DateTime> _times;
  late final Map<Prayer, DateTime> _effectiveTimes;
  late final Map<Prayer, DateTime?> _rawTimes;
  late final Map<Prayer, PrayerFallbackReason> _fallbackReasons;
  late final bool _dhuhaUsesSunrise;

  DateTime get imsak => _requiredTime(Prayer.imsak);
  DateTime get fajr => _requiredTime(Prayer.fajr);
  DateTime get dhuha => _requiredTime(Prayer.dhuha);
  DateTime get sunrise => _requiredTime(Prayer.sunrise);
  DateTime get dhuhr => _requiredTime(Prayer.dhuhr);
  DateTime get asr => _requiredTime(Prayer.asr);
  DateTime get maghrib => _requiredTime(Prayer.maghrib);
  DateTime get isha => _requiredTime(Prayer.isha);
  DateTime get ishaBefore => _requiredTime(Prayer.ishaBefore);
  DateTime get fajrAfter => _requiredTime(Prayer.fajrAfter);

  DateTime _requiredTime(Prayer prayer) {
    final source = _eventSources[prayer];
    if (source == PrayerEventSource.unavailable) {
      throw StateError(
        'The ${prayer.name} event has no valid schedule time for this date and location. '
        'Use eventForPrayer() to inspect event availability.',
      );
    }
    return _times[prayer]!;
  }

  /// Returns the computed value and its provenance for [prayer].
  ///
  /// A null time with [PrayerEventSource.unavailable] means the requested
  /// event is unavailable or a fallback conflicts with its dependency. Use
  /// this method to distinguish real solar events from estimated schedule times.
  PrayerEventResult eventForPrayer(Prayer prayer) {
    final source = _eventSources[prayer] ?? PrayerEventSource.unavailable;
    final time = source == PrayerEventSource.unavailable
        ? null
        : _times[prayer];
    final solarDependencies = switch (prayer) {
      Prayer.fajr when _fallbackReasons.containsKey(prayer) => const [
        SolarAnchor.sunrise,
        SolarAnchor.previousSunset,
      ],
      Prayer.fajrAfter when _fallbackReasons.containsKey(prayer) => const [
        SolarAnchor.nextSunrise,
        SolarAnchor.sunset,
      ],
      Prayer.isha
          when _parameters.ishaInterval != null &&
              _parameters.ishaInterval! > 0 &&
              !_fallbackReasons.containsKey(prayer) =>
        const [SolarAnchor.sunset],
      Prayer.isha when _fallbackReasons.containsKey(prayer) => const [
        SolarAnchor.sunset,
        SolarAnchor.nextSunrise,
      ],
      Prayer.ishaBefore
          when _parameters.ishaInterval != null &&
              _parameters.ishaInterval! > 0 &&
              !_fallbackReasons.containsKey(prayer) =>
        const [SolarAnchor.previousSunset],
      Prayer.ishaBefore when _fallbackReasons.containsKey(prayer) => const [
        SolarAnchor.previousSunset,
        SolarAnchor.sunrise,
      ],
      Prayer.asr when _fallbackReasons.containsKey(prayer) => const [
        SolarAnchor.transit,
        SolarAnchor.sunset,
      ],
      _ => const <SolarAnchor>[],
    };
    return PrayerEventResult(
      prayer: prayer,
      time: time,
      source: source,
      rawAstronomicalTime: _rawTimes[prayer],
      effectiveTime: source == PrayerEventSource.unavailable
          ? null
          : _effectiveTimes[prayer],
      fallbackReason: _fallbackReasons[prayer],
      dependencies: prayer == Prayer.imsak
          ? const [Prayer.fajr]
          : prayer == Prayer.dhuha && _dhuhaUsesSunrise
          ? const [Prayer.sunrise]
          : const [],
      solarDependencies: solarDependencies,
    );
  }

  /// Returns the method-adjusted time without presentation rounding.
  DateTime effectiveTimeForPrayer(Prayer prayer) {
    final value = eventForPrayer(prayer).effectiveTime;
    if (value == null) {
      throw StateError('The ${prayer.name} event has no valid schedule time.');
    }
    return value;
  }

  DateTime? _boundaryTime(Prayer prayer) {
    final event = eventForPrayer(prayer);
    return _boundary == PrayerTimeBoundary.display
        ? event.displayTime
        : event.effectiveTime;
  }

  /// Returns the prayer window containing [date] using the configured boundary.
  ///
  /// Pass [locationDate] when [date] is an instant in UTC or another timezone
  /// and its civil date at the target location differs. Its year, month, and
  /// day select the location's prayer schedule.
  Prayer currentPrayer({required DateTime date, DateTime? locationDate}) {
    final at = date.toUtc();
    if (locationDate != null) {
      _validateLocationDate(at, _calendarDate(locationDate));
    }
    final schedule = locationDate == null
        ? _scheduleForInstant(at)
        : _scheduleForLocationDate(_calendarDate(locationDate));
    final events = <({Prayer prayer, DateTime time, int ownerOffset})>[];
    for (
      var offset = -schedule._timelineRadius;
      offset <= schedule._timelineRadius;
      offset++
    ) {
      final owner = schedule._date.add(Duration(days: offset));
      final ownerSchedule = schedule._scheduleForLocationDate(owner);
      for (final prayer in [
        Prayer.fajr,
        Prayer.sunrise,
        Prayer.dhuhr,
        Prayer.asr,
        Prayer.maghrib,
        Prayer.isha,
      ]) {
        final time = ownerSchedule._boundaryTime(prayer);
        if (time != null && !time.isAfter(at)) {
          events.add((prayer: prayer, time: time, ownerOffset: offset));
        }
      }
    }
    if (events.isEmpty) {
      throw StateError(
        'No available prayer boundary precedes the requested instant.',
      );
    }
    events.sort((a, b) {
      final byTime = a.time.compareTo(b.time);
      if (byTime != 0) return byTime;
      final byOwner = a.ownerOffset.compareTo(b.ownerOffset);
      if (byOwner != 0) return byOwner;
      return a.prayer.index.compareTo(b.prayer.index);
    });
    final current = events.last;
    return current.prayer == Prayer.isha && current.ownerOffset < 0
        ? Prayer.ishaBefore
        : current.prayer;
  }

  /// Returns the next prayer event by name.
  ///
  /// Pass [locationDate] when [date] is an instant in UTC or another timezone
  /// and its civil date at the target location differs. Use
  /// [nextPrayerDetails] when the event time or whether it falls on another
  /// local day is also needed.
  Prayer nextPrayer({
    DateTime? date,
    DateTime? locationDate,
    NextPrayerOptions options = const NextPrayerOptions(),
  }) {
    final at = date ?? DateTime.now();
    final instant = at.toUtc();
    final schedule = locationDate == null
        ? _scheduleForInstant(instant)
        : _scheduleForLocationDate(_calendarDate(locationDate));
    final details = schedule.nextPrayerDetails(
      at: at,
      locationDate: schedule._date,
      options: options,
    );
    if (details.isNextDay && details.prayer == Prayer.fajr) {
      return Prayer.fajrAfter;
    }
    return details.prayer;
  }

  /// Returns the next prayer-time event and whether it falls on the next
  /// calendar day at the target location.
  ///
  /// [at] is the instant to compare against. [locationDate] must represent
  /// that same instant in the target location's calendar (for example, a
  /// `TZDateTime` from the app's timezone package). Its year, month, and day
  /// select the local schedule date. This explicit local date is needed because
  /// this package does not resolve timezone identifiers from coordinates.
  ///
  /// Imsak is included only during Ramadan by default. [options] can change
  /// this policy and skip other events.
  NextPrayerDetails nextPrayerDetails({
    required DateTime at,
    required DateTime locationDate,
    NextPrayerOptions options = const NextPrayerOptions(),
  }) {
    final instant = at.toUtc();
    final todayDate = DateTime.utc(
      locationDate.year,
      locationDate.month,
      locationDate.day,
    );
    _validateLocationDate(instant, todayDate);
    final today = _scheduleForLocationDate(todayDate);
    final enabledPrayers = {
      Prayer.fajr,
      Prayer.sunrise,
      Prayer.dhuha,
      Prayer.dhuhr,
      Prayer.asr,
      Prayer.maghrib,
      Prayer.isha,
    };
    if (options.imsakPolicy != ImsakPolicy.never &&
        !options.skip.contains(Prayer.imsak)) {
      enabledPrayers.add(Prayer.imsak);
    }
    if (enabledPrayers.every(options.skip.contains)) {
      throw ArgumentError(
        'No prayer events remain after applying skip options.',
      );
    }
    final events = <({Prayer prayer, DateTime time, int ownerOffset})>[];

    void addDayEvents(
      PrayerTimes schedule,
      DateTime localDate,
      int ownerOffset,
    ) {
      if (options.imsakPolicy != ImsakPolicy.never &&
          !options.skip.contains(Prayer.imsak) &&
          options.includesImsak(localDate, fallback: schedule._isRamadanOn)) {
        final imsak = schedule._boundaryTime(Prayer.imsak);
        if (imsak != null) {
          events.add((
            prayer: Prayer.imsak,
            time: imsak,
            ownerOffset: ownerOffset,
          ));
        }
      }
      for (final prayer in [
        Prayer.fajr,
        Prayer.sunrise,
        Prayer.dhuha,
        Prayer.dhuhr,
        Prayer.asr,
        Prayer.maghrib,
        Prayer.isha,
      ]) {
        final time = schedule._boundaryTime(prayer);
        if (time == null) continue;
        events.add((prayer: prayer, time: time, ownerOffset: ownerOffset));
      }
    }

    for (
      var offset = -today._timelineRadius;
      offset <= today._timelineRadius;
      offset++
    ) {
      final ownerDate = todayDate.add(Duration(days: offset));
      addDayEvents(
        offset == 0 ? today : _scheduleForLocationDate(ownerDate),
        ownerDate,
        offset,
      );
    }
    events.sort((a, b) {
      final byTime = a.time.compareTo(b.time);
      if (byTime != 0) return byTime;
      final byOwner = a.ownerOffset.compareTo(b.ownerOffset);
      return byOwner != 0 ? byOwner : a.prayer.index.compareTo(b.prayer.index);
    });

    for (final event in events) {
      final isSkipped =
          options.skip.contains(event.prayer) ||
          (event.prayer == Prayer.fajr &&
              event.ownerOffset > 0 &&
              options.skip.contains(Prayer.fajrAfter));
      if (!isSkipped && event.time.isAfter(instant)) {
        return NextPrayerDetails(
          prayer: event.prayer,
          time: event.time,
          isNextDay: event.ownerOffset > 0,
          ownerDate: todayDate.add(Duration(days: event.ownerOffset)),
        );
      }
    }

    throw ArgumentError.value(
      todayDate,
      'locationDate',
      'must be the target location calendar date for the instant in at',
    );
  }

  PrayerTimes _scheduleForLocationDate(DateTime locationDate) {
    if (locationDate.year == _date.year &&
        locationDate.month == _date.month &&
        locationDate.day == _date.day) {
      return this;
    }
    final day = _calendarDate(locationDate);
    final cached = _adjacentSchedules[day];
    if (cached != null) return cached;
    final schedule = PrayerTimes(
      date: locationDate,
      coordinates: _coordinates,
      calculationParameters: _parameters,
      precision: _precision,
      isRamadanOn: _ramadanCalendar == null ? _isRamadanOn : null,
      ramadanCalendar: _ramadanCalendar,
      civilDayWindow: _civilDayWindow,
      displayRounding: _displayRounding,
      boundary: _boundary,
      fallbackPolicy: _fallbackPolicy,
      observerModel: _observerModel,
    );
    if (_adjacentSchedules.length >= 32) {
      _adjacentSchedules.remove(_adjacentSchedules.keys.first);
    }
    _adjacentSchedules[day] = schedule;
    return schedule;
  }

  DateTime _calendarDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  void _validateLocationDate(DateTime instant, DateTime locationDate) {
    final provider = _civilDayWindow;
    if (provider == null) return;
    final window = provider(locationDate);
    if (instant.isBefore(window.start) || !instant.isBefore(window.end)) {
      throw ArgumentError.value(
        locationDate,
        'locationDate',
        'must contain the supplied instant in its civil-day window',
      );
    }
  }

  SolarTime _solarTimeFor(DateTime civilDate) {
    final provider = _civilDayWindow;
    if (provider == null) {
      return SolarTime(civilDate, _coordinates, observerModel: _observerModel);
    }
    final window = provider(civilDate);
    if (window.start.isBefore(civilDate.subtract(const Duration(days: 1))) ||
        !window.start.isBefore(civilDate.add(const Duration(days: 1)))) {
      throw ArgumentError(
        'The civil-day start must be within 24 hours of its date label.',
      );
    }
    if (window.end.difference(window.start) > const Duration(hours: 48)) {
      throw ArgumentError('A civil-day window cannot exceed 48 hours.');
    }
    final base = DateTime.utc(
      window.start.year,
      window.start.month,
      window.start.day,
    );
    final candidates = <SolarTime>[];
    for (var offset = -1; offset <= 3; offset++) {
      final solar = SolarTime(
        base.add(Duration(days: offset)),
        _coordinates,
        observerModel: _observerModel,
      );
      final transit = TimeComponents(
        solar.transit,
      ).utcDate(solar.date.year, solar.date.month, solar.date.day);
      if (!transit.isBefore(window.start) && transit.isBefore(window.end)) {
        candidates.add(solar);
      }
    }
    if (candidates.length != 1) {
      throw ArgumentError(
        'The civil-day window must contain exactly one solar transit; found ${candidates.length}.',
      );
    }
    return candidates.single;
  }

  /// Supplies a usable anchor when a horizon crossing does not occur.
  /// The fallback convention places sunrise and sunset six hours around
  /// transit; callers can identify these estimates through event provenance.
  DateTime _solarAnchor(
    SolarTime solarTime, {
    required bool beforeTransit,
    required bool isAvailable,
    required DateTime date,
  }) {
    final fractionalHour = isAvailable
        ? (beforeTransit ? solarTime.sunrise : solarTime.sunset)
        : solarTime.transit + (beforeTransit ? -6 : 6);
    return TimeComponents(
      fractionalHour,
    ).utcDate(date.year, date.month, date.day);
  }

  PrayerTimes _scheduleForInstant(DateTime instant) {
    var schedule = this;
    final utcDay = DateTime.utc(instant.year, instant.month, instant.day);
    final provider = _civilDayWindow;
    if (provider != null) {
      final matches = <DateTime>[];
      for (var offset = -2; offset <= 2; offset++) {
        final day = utcDay.add(Duration(days: offset));
        final window = provider(day);
        if (!instant.isBefore(window.start) && instant.isBefore(window.end)) {
          matches.add(day);
        }
      }
      if (matches.length != 1) {
        throw ArgumentError(
          'Civil-day windows must identify exactly one date for the supplied instant.',
        );
      }
      return _scheduleForLocationDate(matches.single);
    }
    final difference = utcDay.difference(_date).inDays;
    if (difference.abs() > 3) {
      schedule = _scheduleForLocationDate(
        utcDay.subtract(const Duration(days: 2)),
      );
    }
    var steps = 0;
    final maximumSteps = 2 * _timelineRadius + 6;
    DateTime? previousIsha() => schedule._boundaryTime(Prayer.ishaBefore);
    while (previousIsha() != null && instant.isBefore(previousIsha()!)) {
      if (++steps > maximumSteps) {
        throw StateError('Unable to locate a schedule for this instant.');
      }
      schedule = schedule._scheduleForLocationDate(
        schedule._date.subtract(const Duration(days: 1)),
      );
    }
    while (schedule._boundaryTime(Prayer.fajrAfter) != null &&
        !instant.isBefore(schedule._boundaryTime(Prayer.fajrAfter)!)) {
      if (++steps > maximumSteps) {
        throw StateError('Unable to locate a schedule for this instant.');
      }
      schedule = schedule._scheduleForLocationDate(
        schedule._date.add(const Duration(days: 1)),
      );
    }
    return schedule;
  }

  DateTime timeForPrayer(Prayer prayer) {
    switch (prayer) {
      case Prayer.imsak:
      case Prayer.fajr:
      case Prayer.dhuha:
      case Prayer.sunrise:
      case Prayer.dhuhr:
      case Prayer.asr:
      case Prayer.maghrib:
      case Prayer.isha:
      case Prayer.ishaBefore:
      case Prayer.fajrAfter:
        return _requiredTime(prayer);
    }
  }

  DateTime _safeFajr(
    DateTime sunrise,
    Duration night, {
    int? year,
    int? dayOfYearValue,
  }) {
    if (_parameters.method == CalculationMethod.moonsightingCommittee) {
      return seasonAdjustedMorningTwilight(
        _coordinates.latitude,
        dayOfYearValue ?? dayOfYear(_date),
        year ?? _date.year,
        sunrise,
      );
    }
    final portion = _parameters.nightPortions()[Prayer.fajr] ?? 0.5;
    final nf = Duration(microseconds: (night.inMicroseconds * portion).round());
    return sunrise.subtract(nf);
  }

  DateTime _safeIsha(
    DateTime sunset,
    Duration night, {
    int? year,
    int? dayOfYearValue,
  }) {
    if (_parameters.method == CalculationMethod.moonsightingCommittee) {
      return seasonAdjustedEveningTwilight(
        _coordinates.latitude,
        dayOfYearValue ?? dayOfYear(_date),
        year ?? _date.year,
        sunset,
        shafaq: _parameters.shafaq ?? Shafaq.general,
      );
    }
    final portion = _parameters.nightPortions()[Prayer.isha] ?? 0.5;
    final nf = Duration(microseconds: (night.inMicroseconds * portion).round());
    return sunset.add(nf);
  }

  DateTime _apply(Prayer prayer, DateTime value, {int extraMinutes = 0}) {
    final user = _parameters.adjustments[prayer] ?? 0;
    final method = _parameters.methodAdjustments[prayer] ?? 0;
    // LFNU compatibility is empirically fitted to published minute schedules.
    // Imsak already derives from adjusted Fajr and must not be shifted twice.
    final seconds = _parameters.method == CalculationMethod.lfnu
        ? switch (prayer) {
            Prayer.fajr || Prayer.dhuhr => -1,
            Prayer.dhuha => -2,
            _ => 0,
          }
        : 0;
    final adjusted = dateByAddingMinutes(
      value,
      user + method + extraMinutes,
    ).add(Duration(seconds: seconds));
    return adjusted.toUtc();
  }
}
