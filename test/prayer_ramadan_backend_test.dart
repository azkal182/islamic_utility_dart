import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

class FakeBackend extends HijriAdjustmentClient {
  bool offline = false;
  int requests = 0;
  final anchors = [
    HijriAnchorRecord(
      officialGregorianDate: DateTime.utc(2026, 2, 20),
      hijriYear: 1447,
      hijriMonth: 8,
      revision: 1,
      publishedAt: DateTime.utc(2026, 2, 20),
    ),
    HijriAnchorRecord(
      officialGregorianDate: DateTime.utc(2026, 3, 21),
      hijriYear: 1447,
      hijriMonth: 9,
      revision: 1,
      publishedAt: DateTime.utc(2026, 3, 21),
    ),
    HijriAnchorRecord(
      officialGregorianDate: DateTime.utc(2026, 4, 20),
      hijriYear: 1447,
      hijriMonth: 10,
      revision: 1,
      publishedAt: DateTime.utc(2026, 4, 20),
    ),
  ];

  @override
  Future<AdjustmentFetchResult> fetchByDate({
    required DateTime date,
    String? etag,
  }) async => const AdjustmentFetchResult(statusCode: 404);
  @override
  Future<AnchorFetchResult> fetchAnchorsByDate({
    required DateTime date,
    String? etag,
  }) => fetchAnchorsRange(from: date, to: date, etag: etag);
  @override
  Future<AnchorFetchResult> fetchAnchorsRange({
    required DateTime from,
    required DateTime to,
    String? etag,
  }) async {
    requests++;
    if (offline) throw Exception('backend offline');
    return AnchorFetchResult(statusCode: 200, records: anchors);
  }
}

void main() {
  final date = DateTime.utc(2026, 3, 21);
  const coords = Coordinates(-6.58879, 110.674333, elevation: 26);
  final parameters = CalculationMethod.lfnu.parameters;

  test(
    'official snapshot controls Maghrib and default Imsak consistently',
    () async {
      final client = FakeBackend();
      final calendar = HijriCalendar.withOfficial(adjustmentClient: client);
      final official = await PrayerTimes.withOfficialHijri(
        date: date,
        coordinates: coords,
        calculationParameters: parameters,
        officialCalendar: calendar,
        precision: true,
      );
      final ordinary = PrayerTimes(
        date: date,
        coordinates: coords,
        calculationParameters: parameters,
        isRamadanOn: (_) => false,
        precision: true,
      );
      expect(client.requests, 1);
      expect(official.ramadanCalendar!.hijriFor(date).month, 9);
      expect(
        official.ramadanCalendar!.hijriFor(date).meta.source,
        startsWith('cache_anchor'),
      );
      expect(
        official.maghrib,
        ordinary.maghrib.add(const Duration(minutes: 1)),
      );
      final beforeImsak = official
          .effectiveTimeForPrayer(Prayer.imsak)
          .subtract(const Duration(minutes: 1));
      expect(official.nextPrayer(date: beforeImsak), Prayer.imsak);
      expect(ordinary.nextPrayer(date: beforeImsak), Prayer.fajr);
      // A future schedule built from this instance must use the same snapshot.
      final tomorrow = date.add(const Duration(days: 1));
      final next = PrayerTimes(
        date: tomorrow,
        coordinates: coords,
        calculationParameters: parameters,
        ramadanCalendar: official.ramadanCalendar,
        precision: true,
      );
      expect(
        official.nextPrayer(
          date: next.imsak.subtract(const Duration(minutes: 1)),
        ),
        Prayer.imsak,
      );
      expect(
        official.ramadanCalendar!
            .hijriFor(date.add(const Duration(days: 20)))
            .meta
            .source,
        'local_fallback',
      );
    },
  );

  test(
    'offline backend reuses cache and otherwise uses visible local fallback',
    () async {
      final backend = FakeBackend();
      final calendar = HijriCalendar.withOfficial(adjustmentClient: backend);
      await PrayerTimes.withOfficialHijri(
        date: date,
        coordinates: coords,
        calculationParameters: parameters,
        officialCalendar: calendar,
      );
      backend.offline = true;
      final cached = await PrayerTimes.withOfficialHijri(
        date: date,
        coordinates: coords,
        calculationParameters: parameters,
        officialCalendar: calendar,
      );
      expect(
        cached.ramadanCalendar!.hijriFor(date).meta.source,
        startsWith('cache_anchor'),
      );
      final empty = HijriCalendar.withOfficial(adjustmentClient: backend);
      final fallback = await PrayerTimes.withOfficialHijri(
        date: date,
        coordinates: coords,
        calculationParameters: parameters,
        officialCalendar: empty,
      );
      expect(
        fallback.ramadanCalendar!.hijriFor(date).meta.source,
        'local_fallback',
      );
      expect(
        fallback.ramadanCalendar!.hijriFor(date).meta.isProvisional,
        isTrue,
      );
    },
  );

  test(
    'optional backend uses local fallback and explicit overrides are exclusive',
    () async {
      final local = await PrayerTimes.withOfficialHijri(
        date: date,
        coordinates: coords,
        calculationParameters: parameters,
      );
      expect(
        local.ramadanCalendar!.hijriFor(date).meta.source,
        'local_fallback',
      );
      expect(
        () => PrayerTimes(
          date: date,
          coordinates: coords,
          calculationParameters: parameters,
          ramadanCalendar: local.ramadanCalendar,
          isRamadanOn: (_) => true,
        ),
        throwsArgumentError,
      );
    },
  );

  test('manual Ramadan parameter controls next-day Imsak and Maghrib', () {
    final tomorrow = date.add(const Duration(days: 1));
    PrayerTimes make(DateTime d, bool Function(DateTime) resolver) =>
        PrayerTimes(
          date: d,
          coordinates: coords,
          calculationParameters: parameters,
          isRamadanOn: resolver,
          precision: true,
        );
    final today = make(date, (d) => d == tomorrow);
    final nextDay = make(tomorrow, (d) => d == tomorrow);
    final noRamadan = make(tomorrow, (_) => false);
    final details = today.nextPrayerDetails(
      at: today.isha.add(const Duration(minutes: 1)),
      locationDate: date,
    );
    expect(details.prayer, Prayer.imsak);
    expect(details.ownerDate, tomorrow);
    expect(nextDay.maghrib, noRamadan.maghrib.add(const Duration(minutes: 1)));
    expect(nextDay.imsak, nextDay.fajr.subtract(const Duration(minutes: 10)));
  });
}
