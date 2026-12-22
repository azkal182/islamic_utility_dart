import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:hive/hive.dart';
import 'package:islamic_utility/islamic_utility.dart';

class Backend extends HijriAdjustmentClient {
  Backend({this.gate, this.scope = 'national'});
  final Completer<void>? gate;
  final String scope;
  int calls = 0;
  List<HijriAnchorRecord> records() {
    var start = DateTime.utc(2025, 11, 1);
    var month = 6;
    var year = 1447;
    final list = <HijriAnchorRecord>[];
    for (var i = 0; i < 15; i++) {
      list.add(
        HijriAnchorRecord(
          officialGregorianDate: start,
          hijriYear: year,
          hijriMonth: month,
          revision: 1,
          publishedAt: DateTime.utc(2025),
          regionScope: scope,
        ),
      );
      start = start.add(Duration(days: i.isEven ? 30 : 29));
      month++;
      if (month == 13) {
        month = 1;
        year++;
      }
    }
    return list;
  }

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
    calls++;
    if (gate != null) await gate!.future;
    return AnchorFetchResult(
      statusCode: 200,
      records: records(),
      etag: 'stable',
    );
  }
}

class CountingCache implements HijriAnchorCache, ScopedHijriAnchorCache {
  final inner = InMemoryHijriAnchorCache();
  int reads = 0, writes = 0;
  @override
  AnchorCacheEntry? get(DateTime date) {
    reads++;
    return inner.get(date);
  }

  @override
  Future<void> put(DateTime date, AnchorCacheEntry entry) async {
    writes++;
    await inner.put(date, entry);
  }

  @override
  AnchorCacheEntry? getScoped(DateTime date, String namespace) {
    reads++;
    return inner.getScoped(date, namespace);
  }

  @override
  Future<void> putRangeScoped(
    DateTime from,
    DateTime to,
    AnchorCacheEntry entry,
    String namespace,
  ) async {
    writes += to.difference(from).inDays + 1;
    await inner.putRangeScoped(from, to, entry, namespace);
  }
}

class FailingBox implements Box<dynamic> {
  @override
  Future<void> put(dynamic key, dynamic value) =>
      Future<void>.error(StateError('simulated disk failure'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> hiveWriteFailure() async {
  try {
    final cache = HiveHijriAnchorCache(FailingBox());
    await cache.put(
      DateTime.utc(2026, 6, 1),
      AnchorCacheEntry(
        records: Backend().records(),
        cachedAt: DateTime.now().toUtc(),
        ttl: const Duration(hours: 24),
      ),
    );
    print('hive_write_failure unexpected_success');
  } catch (error) {
    print('hive_write_failure caught=$error');
  }
}

class RevisingBackend extends Backend {
  bool revised = false;
  @override
  List<HijriAnchorRecord> records() {
    HijriAnchorRecord anchor(DateTime d, int month, int rev) =>
        HijriAnchorRecord(
          officialGregorianDate: d,
          hijriYear: 1447,
          hijriMonth: month,
          revision: rev,
          publishedAt: DateTime.utc(2026, 3, rev),
        );
    return [
      anchor(DateTime.utc(2026, 2, 19), 8, 1),
      anchor(DateTime.utc(2026, 3, revised ? 20 : 21), 9, revised ? 2 : 1),
      anchor(DateTime.utc(2026, 4, revised ? 19 : 20), 10, revised ? 2 : 1),
    ];
  }
}

Future<void> concurrency(int days) async {
  final gate = Completer<void>();
  final backend = Backend(gate: gate);
  final cache = CountingCache();
  final calendar = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: cache,
    cacheNamespace: 'audit-hive',
  );
  final date = DateTime.utc(2026, 6, 1);
  final requests = List.generate(
    31,
    (i) => calendar.fromGregorianOfficial(
      date.add(Duration(days: days == 1 ? 0 : i)),
    ),
  );
  final immediate = await Future.wait(requests);
  await Future<void>.delayed(const Duration(milliseconds: 30));
  print(
    'concurrency days=$days lookups=${requests.length} backend_requests_before_completion=${backend.calls} local_fallbacks=${immediate.where((v) => v.meta.source == 'local_fallback').length}',
  );
  gate.complete();
  await Future<void>.delayed(const Duration(seconds: 2));
  print('concurrency days=$days cache_puts=${cache.writes}');
}

Future<void> separateInstances() async {
  final gate = Completer<void>();
  final backend = Backend(gate: gate);
  final cache = CountingCache();
  final first = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: cache,
  );
  final second = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: cache,
  );
  final day = DateTime.utc(2026, 6, 15);
  await Future.wait([
    first.fromGregorianOfficial(day),
    second.fromGregorianOfficial(day),
  ]);
  await Future<void>.delayed(const Duration(milliseconds: 30));
  print(
    'separate_instances same_day=1 instances=2 backend_requests=${backend.calls}',
  );
  gate.complete();
  await Future<void>.delayed(const Duration(seconds: 1));
}

Future<void> range(int days) async {
  final backend = Backend();
  final cache = CountingCache();
  final calendar = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: cache,
  );
  final from = DateTime.utc(2026, 1, 1);
  final sw = Stopwatch()..start();
  final result = await calendar.refreshGregorianOfficialRange(
    from: from,
    to: from.add(Duration(days: days - 1)),
  );
  sw.stop();
  print(
    'range days=$days results=${result.length} requests=${backend.calls} puts=${cache.writes} gets=${cache.reads} elapsed_ms=${sw.elapsedMilliseconds}',
  );
}

Future<void> hiveRun(int days) async {
  final dir = Directory(
    'build/hijri-cache-audit-${DateTime.now().microsecondsSinceEpoch}-$days',
  );
  if (dir.existsSync()) {
    throw StateError('Audit output already exists: ${dir.path}');
  }
  dir.createSync(recursive: true);
  Hive.init(dir.absolute.path);
  final box = await Hive.openBox<dynamic>('audit_$days');
  final backend = Backend();
  final cache = HiveHijriAnchorCache(box);
  final calendar = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: cache,
    cacheNamespace: 'audit-hive',
  );
  final from = DateTime.utc(2026, 1, 1);
  final sw = Stopwatch()..start();
  await calendar.refreshGregorianOfficialRange(
    from: from,
    to: from.add(Duration(days: days - 1)),
  );
  final refreshMs = sw.elapsedMilliseconds;
  await box.flush();
  final flushMs = sw.elapsedMilliseconds;
  final bytes = dir.listSync().whereType<File>().fold<int>(
    0,
    (n, f) => n + f.lengthSync(),
  );
  print(
    'hive days=$days keys=${box.length} bytes=$bytes returned_ms=$refreshMs flushed_ms=$flushMs path=${dir.path}',
  );
  await box.close();
}

Future<void> namespaceFreshness() async {
  final cache = CountingCache();
  final date = DateTime.utc(2026, 6, 15);
  final old = Backend();
  await cache.putRangeScoped(
    date.subtract(const Duration(days: 35)),
    date.add(const Duration(days: 35)),
    AnchorCacheEntry(
      records: old.records(),
      cachedAt: DateTime.now().toUtc().subtract(const Duration(days: 3)),
      ttl: const Duration(hours: 24),
    ),
    jsonEncode(['audit-source', 'kemenag_ri', 'national']),
  );
  final second = Backend(scope: 'region-b');
  final otherCalendar = HijriCalendar.withOfficial(
    adjustmentClient: second,
    anchorCache: cache,
    regionScope: 'region-b',
    cacheNamespace: 'audit-source',
  );
  await otherCalendar.refreshGregorianOfficial(date);
  final ownBackend = Backend();
  final ownCalendar = HijriCalendar.withOfficial(
    adjustmentClient: ownBackend,
    anchorCache: cache,
    cacheNamespace: 'audit-source',
  );
  final result = await ownCalendar.fromGregorianOfficial(date);
  await Future<void>.delayed(const Duration(milliseconds: 50));
  final entry = cache.inner.getScoped(
    date,
    jsonEncode(['audit-source', 'kemenag_ri', 'national']),
  )!;
  print(
    'scope_freshness original_cache_was_stale=${result.meta.cacheIsStale} after_own_refresh_is_fresh=${entry.isFresh} old_scope_backend_requests=${ownBackend.calls} source=${result.meta.source}',
  );
}

Future<void> repeatedScheduleFactory() async {
  final backend = Backend();
  final cache = CountingCache();
  final calendar = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: cache,
    cacheNamespace: 'audit-hive',
  );
  final date = DateTime.utc(2026, 6, 15);
  for (var i = 0; i < 3; i++) {
    await PrayerTimes.withOfficialHijri(
      date: date,
      coordinates: const Coordinates(-6.2, 106.8),
      calculationParameters: CalculationMethod.lfnu.parameters,
      officialCalendar: calendar,
    );
  }
  print(
    'schedule_factory sequential_calls=3 backend_requests=${backend.calls} cache_puts=${cache.writes}',
  );
}

Future<void> revisionMove() async {
  final backend = RevisingBackend();
  final calendar = HijriCalendar.withOfficial(
    adjustmentClient: backend,
    anchorCache: CountingCache(),
  );
  final from = DateTime.utc(2026, 3, 19), to = DateTime.utc(2026, 3, 23);
  final before = await calendar.refreshGregorianOfficialRange(
    from: from,
    to: to,
  );
  backend.revised = true;
  final after = await calendar.refreshGregorianOfficialRange(
    from: from,
    to: to,
  );
  final single = await calendar.fromGregorianOfficial(
    DateTime.utc(2026, 3, 21),
  );
  print(
    'revision_move before_21=${before[2].month}/${before[2].day} refreshed_21=${after[2].month}/${after[2].day} refreshed_source=${after[2].meta.source} single_21=${single.month}/${single.day} single_source=${single.meta.source} single_provisional=${single.meta.isProvisional} expected_21=9/2',
  );
}

Future<void> main(List<String> args) async {
  if (args.any((arg) => arg != '--hive')) {
    throw ArgumentError(
      'Usage: dart run scripts/audit_hijri_cache.dart [--hive]',
    );
  }
  await concurrency(1);
  await concurrency(31);
  await separateInstances();
  await range(1);
  await range(31);
  await range(365);
  await namespaceFreshness();
  await repeatedScheduleFactory();
  await revisionMove();
  await hiveWriteFailure();
  if (args.contains('--hive')) {
    await hiveRun(31);
    await hiveRun(365);
  }
}
