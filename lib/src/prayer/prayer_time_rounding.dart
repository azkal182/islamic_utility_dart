import 'package:islamic_utility/src/models/prayer.dart';

/// Presentation rounding applied to an effective prayer time.
enum PrayerTimeRounding { exact, nearestMinute, upToMinute }

/// Determines which schedule time controls current and next event selection.
enum PrayerTimeBoundary { effective, display }

/// Selects a presentation policy for a prayer event.
typedef PrayerTimeRoundingPolicy = PrayerTimeRounding Function(Prayer prayer);

/// Rounds a UTC instant without leaving sub-second residue.
DateTime roundPrayerTime(DateTime instant, PrayerTimeRounding rounding) {
  final utc = instant.toUtc();
  if (rounding == PrayerTimeRounding.exact) return utc;
  final minute = DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
  );
  final elapsed = utc.difference(minute);
  switch (rounding) {
    case PrayerTimeRounding.exact:
      return utc;
    case PrayerTimeRounding.nearestMinute:
      return elapsed >= const Duration(seconds: 30)
          ? minute.add(const Duration(minutes: 1))
          : minute;
    case PrayerTimeRounding.upToMinute:
      return elapsed == Duration.zero
          ? minute
          : minute.add(const Duration(minutes: 1));
  }
}
