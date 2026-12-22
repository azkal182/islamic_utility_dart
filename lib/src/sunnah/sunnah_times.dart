import 'package:islamic_utility/src/models/prayer.dart';
import 'package:islamic_utility/src/prayer/prayer_event_result.dart';
import 'package:islamic_utility/src/prayer/prayer_time_rounding.dart';
import 'package:islamic_utility/src/prayer/prayer_times.dart';

/// Night fractions based on effective Maghrib and the following effective Fajr.
/// This is an explicit software convention, subject to methodological review.
class SunnahTimes {
  SunnahTimes(PrayerTimes prayerTimes, {bool precision = true}) {
    final start = prayerTimes.eventForPrayer(Prayer.maghrib);
    final end = prayerTimes.eventForPrayer(Prayer.fajrAfter);
    final maghrib = start.effectiveTime;
    final fajr = end.effectiveTime;
    if (maghrib == null || fajr == null || !fajr.isAfter(maghrib)) {
      throw StateError(
        'Sunnah times require available Maghrib and next Fajr with a positive night interval.',
      );
    }
    maghribDependency = start;
    fajrAfterDependency = end;
    usesFallback =
        start.source == PrayerEventSource.highLatitudeFallback ||
        end.source == PrayerEventSource.highLatitudeFallback;
    final duration = fajr.difference(maghrib);
    final rounding = precision
        ? PrayerTimeRounding.exact
        : PrayerTimeRounding.nearestMinute;
    middleOfTheNight = roundPrayerTime(maghrib.add(duration ~/ 2), rounding);
    lastThirdOfTheNight = roundPrayerTime(
      maghrib.add(duration * 2 ~/ 3),
      rounding,
    );
  }

  late final DateTime middleOfTheNight;
  late final DateTime lastThirdOfTheNight;
  late final bool usesFallback;

  /// Effective Maghrib and its provenance used for this interval.
  late final PrayerEventResult maghribDependency;

  /// Effective next Fajr and its provenance used for this interval.
  late final PrayerEventResult fajrAfterDependency;
}
