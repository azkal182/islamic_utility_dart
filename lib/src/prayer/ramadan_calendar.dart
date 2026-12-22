import 'package:islamic_utility/src/calendar_hijri/hijri_calendar.dart';
import 'package:islamic_utility/src/calendar_hijri/adjustment/anchor_cache.dart';
import 'package:islamic_utility/src/calendar_hijri/models/hijri_date.dart';
import 'package:islamic_utility/src/calendar_hijri/models/hijri_result_meta.dart';

/// Immutable, date-aware snapshot for Ramadan-dependent prayer schedules.
///
/// Official or cached data comes from the caller-supplied calendar. Dates
/// outside the prepared range use a provisional local Hijri calculation.
class RamadanCalendar {
  RamadanCalendar._(this._days);

  final Map<DateTime, HijriDate> _days;
  static final HijriCalendar _local = HijriCalendar();

  static DateTime _dateOnly(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day);

  static HijriDate _fallback(DateTime date) {
    final value = _local.fromGregorian(date);
    return HijriDate(
      year: value.year,
      month: value.month,
      day: value.day,
      meta: const HijriResultMeta(
        source: 'local_fallback',
        isProvisional: true,
        validationStatus: 'provisional',
      ),
    );
  }

  /// Uses a complete fresh cache range first, otherwise refreshes the backend.
  /// On a network failure, existing cache is tried before local fallback.
  /// Cache write failures are reported as [HijriCacheException]. Without an
  /// official calendar, no network is used.
  static Future<RamadanCalendar> prepare({
    required DateTime from,
    required DateTime to,
    HijriCalendar? officialCalendar,
  }) async {
    final start = _dateOnly(from);
    final end = _dateOnly(to);
    if (end.isBefore(start)) {
      throw ArgumentError.value(to, 'to', 'must be on or after from');
    }
    final count = end.difference(start).inDays + 1;
    List<HijriDate>? values;
    if (officialCalendar != null) {
      try {
        values =
            officialCalendar.freshCachedOfficialRange(from: start, to: end) ??
            await officialCalendar.refreshGregorianOfficialRange(
              from: start,
              to: end,
            );
      } on HijriCacheException {
        rethrow;
      } on Exception {
        values = await officialCalendar.fromGregorianOfficialRange(
          from: start,
          to: end,
        );
      } on StateError {
        values = await officialCalendar.fromGregorianOfficialRange(
          from: start,
          to: end,
        );
      }
      if (values.length != count) {
        throw StateError('Hijri calendar returned an incomplete date range.');
      }
    }
    final days = <DateTime, HijriDate>{};
    for (var i = 0; i < count; i++) {
      final day = start.add(Duration(days: i));
      days[day] = values == null ? _fallback(day) : values[i];
    }
    return RamadanCalendar._(Map.unmodifiable(days));
  }

  /// Resolved date and source metadata. Outside the range it is local fallback.
  HijriDate hijriFor(DateTime date) {
    final day = _dateOnly(date);
    return _days[day] ?? _fallback(day);
  }

  bool isRamadanOn(DateTime date) => hijriFor(date).month == 9;
}
