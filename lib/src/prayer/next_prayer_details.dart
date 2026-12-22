import 'package:islamic_utility/src/models/prayer.dart';

/// Describes the next scheduled prayer-time event relative to a local date.
///
/// [time] follows the configured boundary policy and is a UTC [DateTime].
/// [isNextDay] identifies an
/// event belonging to a schedule after the supplied location date, potentially
/// more than one day later when large offsets are configured. A late
/// event from the previous schedule has `isNextDay == false`, even when its
/// timestamp occurs on the supplied location date.
class NextPrayerDetails {
  const NextPrayerDetails({
    required this.prayer,
    required this.time,
    required this.isNextDay,
    this.ownerDate,
  });

  final Prayer prayer;
  final DateTime time;
  final bool isNextDay;

  /// Gregorian date label of the schedule that owns this event, at UTC midnight.
  final DateTime? ownerDate;
}
