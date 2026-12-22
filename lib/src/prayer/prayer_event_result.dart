import 'package:islamic_utility/src/models/prayer.dart';
import 'package:islamic_utility/src/prayer/prayer_times.dart';
import 'package:islamic_utility/src/prayer/prayer_fallback_policy.dart';

/// How a prayer event time was obtained by [PrayerTimes].
enum PrayerEventSource {
  /// A solar-angle crossing or transit was calculated by the model.
  astronomical,

  /// The event follows a method-defined interval from sunset.
  calculationInterval,

  /// A fallback or configured high-latitude method limit affected the time.
  highLatitudeFallback,

  /// The event has no valid time, including an incoherent polar fallback.
  unavailable,

  /// A time derived from another scheduled event by an offset.
  derivedOffset,
}

/// Solar anchors used by a derived event or fallback rule.
enum SolarAnchor { transit, sunrise, sunset, previousSunset, nextSunrise }

/// Availability and provenance for one event in a [PrayerTimes] schedule.
///
/// [time] is the presentation value and is null if no schedule time is usable.
/// A raw crossing can be absent while an estimated effective time is available,
/// or present while a strict policy suppresses the effective time.
class PrayerEventResult {
  const PrayerEventResult({
    required this.prayer,
    required this.time,
    required this.source,
    this.rawAstronomicalTime,
    this.effectiveTime,
    this.fallbackReason,
    this.dependencies = const [],
    this.solarDependencies = const [],
  });

  final Prayer prayer;
  final DateTime? time;
  final PrayerEventSource source;

  /// Unadjusted solar crossing, when one exists for this event.
  final DateTime? rawAstronomicalTime;

  /// Method-adjusted schedule time, before presentation rounding.
  final DateTime? effectiveTime;

  /// Explains fallback or unavailability when known.
  final PrayerFallbackReason? fallbackReason;

  /// Schedule events on which this event depends, excluding raw solar anchors.
  final List<Prayer> dependencies;

  /// Astronomical anchors used by the method, before prayer adjustments.
  final List<SolarAnchor> solarDependencies;

  /// The legacy [time] value, expressed as a presentation time.
  DateTime? get displayTime => time;

  bool get isAvailable => time != null;
  bool get isAstronomical => source == PrayerEventSource.astronomical;
}
