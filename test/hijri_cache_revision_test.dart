import 'dart:async';
import 'dart:io';

import 'package:hive/hive.dart';
import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

import '../scripts/audit_hijri_cache.dart' as audit;

class FailingScopedCache implements HijriAnchorCache, ScopedHijriAnchorCache {
  @override
  AnchorCacheEntry? get(DateTime date) => null;
  @override
  AnchorCacheEntry? getScoped(DateTime date, String namespace) => null;
  @override
  Future<void> put(DateTime date, AnchorCacheEntry entry) =>
      Future.error(StateError('disk full'));
  @override
  Future<void> putRangeScoped(
    DateTime from,
    DateTime to,
    AnchorCacheEntry entry,
    String namespace,
  ) => Future.error(StateError('disk full'));
}

void main() {
  test('explicit refresh exposes cache write failure', () async {
    final calendar = HijriCalendar.withOfficial(
      adjustmentClient: audit.Backend(),
      anchorCache: FailingScopedCache(),
    );
    final day = DateTime.utc(2026, 6, 15);
    await expectLater(
      calendar.refreshGregorianOfficialRange(from: day, to: day),
      throwsA(isA<HijriCacheException>()),
    );
    await expectLater(
      PrayerTimes.withOfficialHijri(
        date: day,
        coordinates: const Coordinates(-6.2, 106.8),
        calculationParameters: CalculationMethod.lfnu.parameters,
        officialCalendar: calendar,
      ),
      throwsA(isA<HijriCacheException>()),
    );
  });
  test(
    'revised month start replaces old anchor in range and single lookup',
    () async {
      final backend = audit.RevisingBackend();
      final calendar = HijriCalendar.withOfficial(adjustmentClient: backend);
      final from = DateTime.utc(2026, 3, 19), to = DateTime.utc(2026, 3, 23);
      final before = await calendar.refreshGregorianOfficialRange(
        from: from,
        to: to,
      );
      expect((before[2].month, before[2].day), (9, 1));
      backend.revised = true;
      final after = await calendar.refreshGregorianOfficialRange(
        from: from,
        to: to,
      );
      final single = await calendar.fromGregorianOfficial(
        DateTime.utc(2026, 3, 21),
      );
      expect((after[2].month, after[2].day), (9, 2));
      expect((single.month, single.day), (9, 2));
      expect(single.meta.isProvisional, isFalse);
      expect(single.meta.cacheIsStale, isFalse);
      await calendar.refreshGregorianOfficialRange(
        from: from,
        to: from.add(const Duration(days: 1)),
      );
      expect(calendar.freshCachedOfficialRange(from: to, to: to), isNull);
      backend.revised = false;
      final restored = await calendar.refreshGregorianOfficialRange(
        from: from,
        to: to,
      );
      expect((restored[2].month, restored[2].day), (9, 1));
    },
  );

  test(
    'scope and backend namespaces do not share cached entries or TTL',
    () async {
      final cache = InMemoryHijriAnchorCache();
      final a = audit.Backend();
      final b = audit.Backend(scope: 'region-b');
      final day = DateTime.utc(2026, 6, 15);
      final first = HijriCalendar.withOfficial(
        adjustmentClient: a,
        anchorCache: cache,
        cacheNamespace: 'server-a',
      );
      final second = HijriCalendar.withOfficial(
        adjustmentClient: b,
        anchorCache: cache,
        cacheNamespace: 'server-a',
        regionScope: 'region-b',
      );
      await first.refreshGregorianOfficial(day);
      expect(second.freshCachedOfficialRange(from: day, to: day), isNull);
      await second.refreshGregorianOfficial(day);
      expect(
        first
            .freshCachedOfficialRange(from: day, to: day)!
            .single
            .meta
            .authority,
        'kemenag_ri',
      );
      final anotherServer = HijriCalendar.withOfficial(
        adjustmentClient: a,
        anchorCache: cache,
        cacheNamespace: 'server-b',
      );
      expect(
        anotherServer.freshCachedOfficialRange(from: day, to: day),
        isNull,
      );
    },
  );

  test('cached result exposes stale metadata while refreshing', () async {
    final gate = Completer<void>();
    final backend = audit.Backend(gate: gate);
    final cache = InMemoryHijriAnchorCache();
    const namespace = '["test-server","kemenag_ri","national"]';
    final day = DateTime.utc(2026, 6, 15);
    await cache.putRangeScoped(
      day,
      day,
      AnchorCacheEntry(
        records: backend.records(),
        cachedAt: DateTime.now().toUtc().subtract(const Duration(days: 3)),
        ttl: const Duration(hours: 24),
      ),
      namespace,
    );
    final calendar = HijriCalendar.withOfficial(
      adjustmentClient: backend,
      anchorCache: cache,
      cacheNamespace: 'test-server',
    );
    final result = await calendar.fromGregorianOfficial(day);
    expect(result.meta.cacheIsStale, isTrue);
    expect(result.meta.cacheUpdatedAt, isNotNull);
    gate.complete();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  test(
    'same month requests coalesce across instances sharing backend and cache',
    () async {
      final gate = Completer<void>();
      final backend = audit.Backend(gate: gate);
      final cache = InMemoryHijriAnchorCache();
      final a = HijriCalendar.withOfficial(
        adjustmentClient: backend,
        anchorCache: cache,
      );
      final b = HijriCalendar.withOfficial(
        adjustmentClient: backend,
        anchorCache: cache,
      );
      await Future.wait(
        List.generate(
          30,
          (i) => (i.isEven ? a : b).fromGregorianOfficial(
            DateTime.utc(2026, 6, 1 + i),
          ),
        ),
      );
      expect(backend.calls, 1);
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(
        (await a.fromGregorianOfficial(DateTime.utc(2026, 6, 15))).meta.source,
        startsWith('cache_anchor'),
      );
    },
  );

  test(
    'fresh cached Ramadan snapshots do not repeatedly request backend',
    () async {
      final backend = audit.Backend();
      final calendar = HijriCalendar.withOfficial(adjustmentClient: backend);
      final day = DateTime.utc(2026, 6, 15);
      for (var i = 0; i < 3; i++) {
        await PrayerTimes.withOfficialHijri(
          date: day,
          coordinates: const Coordinates(-6.2, 106.8),
          calculationParameters: CalculationMethod.lfnu.parameters,
          officialCalendar: calendar,
        );
      }
      expect(backend.calls, 1);
    },
  );

  test(
    'Hive batch persists across reopen and surfaces storage failures',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hijri-cache-test-',
      );
      addTearDown(() async {
        await Hive.close();
        if (directory.existsSync()) await directory.delete(recursive: true);
      });
      Hive.init(directory.path);
      var box = await Hive.openBox<dynamic>('anchors');
      final backend = audit.Backend();
      final start = DateTime.utc(2026, 6, 1), end = DateTime.utc(2026, 6, 30);
      final cache = HiveHijriAnchorCache(box);
      final calendar = HijriCalendar.withOfficial(
        adjustmentClient: backend,
        anchorCache: cache,
        cacheNamespace: 'persisted-backend',
      );
      await calendar.refreshGregorianOfficialRange(from: start, to: end);
      expect(box.length, 1); // One bounded snapshot for the namespace.
      await box.close();
      box = await Hive.openBox<dynamic>('anchors');
      final reopened = HijriCalendar.withOfficial(
        adjustmentClient: backend,
        anchorCache: HiveHijriAnchorCache(box),
        cacheNamespace: 'persisted-backend',
      );
      expect(
        reopened.freshCachedOfficialRange(from: start, to: end),
        hasLength(30),
      );
      final failing = HiveHijriAnchorCache(audit.FailingBox());
      await expectLater(
        failing.put(
          start,
          AnchorCacheEntry(
            records: backend.records(),
            cachedAt: DateTime.now().toUtc(),
            ttl: const Duration(hours: 1),
          ),
        ),
        throwsStateError,
      );
    },
  );
}
