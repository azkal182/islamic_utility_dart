import 'package:islamic_utility/islamic_utility.dart';

/// Experimental presentation choices used to compare against NU datasets.
/// These are not a claim about NU's internal calculation rules.
enum NuBenchmarkProfile { mixed, midnightAsr, midnightAsrEmpirical }

/// Formats a comparison value without modifying the F5 schedule.
///
/// [midnightAsrUtc] is an experimental alternative event, not a correction
/// to the engine's effective event. It is required for Asr in those profiles.
DateTime? nuBenchmarkDisplay({
  required Prayer prayer,
  required DateTime? effectiveUtc,
  required NuBenchmarkProfile profile,
  DateTime? midnightAsrUtc,
}) {
  if (effectiveUtc == null) return null;
  var value = effectiveUtc;
  if (prayer == Prayer.asr && profile != NuBenchmarkProfile.mixed) {
    if (midnightAsrUtc == null) return null;
    value = midnightAsrUtc;
  }
  if (profile == NuBenchmarkProfile.midnightAsrEmpirical) {
    final correctionSeconds = switch (prayer) {
      Prayer.imsak || Prayer.fajr || Prayer.dhuhr => -1,
      Prayer.dhuha => -2,
      _ => 0,
    };
    value = value.add(Duration(seconds: correctionSeconds));
  }
  return roundPrayerTime(
    value,
    prayer == Prayer.sunrise
        ? PrayerTimeRounding.nearestMinute
        : PrayerTimeRounding.upToMinute,
  );
}
