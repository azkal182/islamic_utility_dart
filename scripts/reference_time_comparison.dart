/// Date-aware comparison against a minute-resolution civil-time source.
///
/// The source's Gregorian date is treated as the event occurrence date. When
/// the source does not specify midnight rollover, that is an explicit assumption
/// and callers must report it, not treat a match as verified date evidence.
class ReferenceTimeComparison {
  const ReferenceTimeComparison({
    required this.signedErrorSeconds,
    required this.clockOnlyErrorSeconds,
    required this.dateMismatch,
    required this.clockMinuteMatch,
    required this.dateAndMinuteMatch,
    required this.actualLocal,
    required this.expectedLocal,
  });

  final double signedErrorSeconds;
  final double clockOnlyErrorSeconds;
  final bool dateMismatch;
  final bool clockMinuteMatch;
  final bool dateAndMinuteMatch;

  /// UTC-labelled wall-clock components, not an instant in the local zone.
  final DateTime actualLocal;
  final DateTime expectedLocal;
}

ReferenceTimeComparison compareReferenceTime({
  required DateTime actualUtc,
  required DateTime sourceDate,
  required String sourceClock,
  required Duration utcOffset,
}) {
  if (!actualUtc.isUtc) {
    throw ArgumentError.value(actualUtc, 'actualUtc', 'must be UTC');
  }
  if (utcOffset.abs() > const Duration(hours: 24)) {
    throw ArgumentError.value(
      utcOffset,
      'utcOffset',
      'must not exceed 24 hours',
    );
  }
  final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(sourceClock);
  if (match == null) throw FormatException('Expected HH:mm: $sourceClock');
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  if (hour > 23 || minute > 59) {
    throw FormatException('Invalid time: $sourceClock');
  }
  final expected = DateTime.utc(
    sourceDate.year,
    sourceDate.month,
    sourceDate.day,
    hour,
    minute,
  );
  final actual = actualUtc.add(utcOffset);
  final signed =
      actual.difference(expected).inMicroseconds /
      Duration.microsecondsPerSecond;
  final actualClock = actual.difference(
    DateTime.utc(actual.year, actual.month, actual.day),
  );
  final expectedClock = Duration(hours: hour, minutes: minute);
  var clockMicros = (actualClock - expectedClock).inMicroseconds;
  const day = Duration.microsecondsPerDay;
  if (clockMicros > day ~/ 2) clockMicros -= day;
  if (clockMicros < -day ~/ 2) clockMicros += day;
  final dateMismatch =
      actual.year != expected.year ||
      actual.month != expected.month ||
      actual.day != expected.day;
  final clockMatch = actual.hour == hour && actual.minute == minute;
  return ReferenceTimeComparison(
    signedErrorSeconds: signed,
    clockOnlyErrorSeconds: clockMicros / Duration.microsecondsPerSecond,
    dateMismatch: dateMismatch,
    clockMinuteMatch: clockMatch,
    dateAndMinuteMatch: !dateMismatch && clockMatch,
    actualLocal: actual,
    expectedLocal: expected,
  );
}
