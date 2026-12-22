import 'dart:convert';
import 'package:islamic_utility/src/calendar_hijri/adjustment/anchor_record.dart';

/// Encodes a namespace so separators in backend identifiers cannot collide.
String scopedAnchorPrefix(String namespace) =>
    base64Url.encode(utf8.encode(namespace));

/// A persistent cache operation failed.
class HijriCacheException implements Exception {
  const HijriCacheException(this.cause);
  final Object cause;
  @override
  String toString() => 'HijriCacheException: $cause';
}

class AnchorCacheEntry {
  const AnchorCacheEntry({
    required this.records,
    this.etag,
    this.etagKey,
    required this.cachedAt,
    required this.ttl,
    this.namespace,
  });

  final List<HijriAnchorRecord> records;
  final String? etag;

  /// Identifies the exact endpoint/query represented by [etag]. ETags are
  /// resource-specific and must not be reused across date ranges.
  final String? etagKey;
  final DateTime cachedAt;
  final Duration ttl;

  /// Scope marker for legacy custom caches that do not support scoped keys.
  final String? namespace;

  bool get isFresh => DateTime.now().toUtc().isBefore(cachedAt.add(ttl));
}

abstract class HijriAnchorCache {
  AnchorCacheEntry? get(DateTime date);

  Future<void> put(DateTime date, AnchorCacheEntry entry);
}

/// Optional scoped and batched cache operations used by official providers.
abstract interface class ScopedHijriAnchorCache {
  AnchorCacheEntry? getScoped(DateTime date, String namespace);
  Future<void> putRangeScoped(
    DateTime from,
    DateTime to,
    AnchorCacheEntry entry,
    String namespace,
  );
}

class InMemoryHijriAnchorCache
    implements HijriAnchorCache, ScopedHijriAnchorCache {
  final Map<String, AnchorCacheEntry> _store = {};
  final Map<String, (DateTime, DateTime, AnchorCacheEntry)> _snapshots = {};

  @override
  AnchorCacheEntry? get(DateTime date) => _store[_key(date)];

  @override
  Future<void> put(DateTime date, AnchorCacheEntry entry) async {
    _store[_key(date)] = entry;
  }

  @override
  AnchorCacheEntry? getScoped(DateTime date, String namespace) {
    final snapshot = _snapshots[namespace];
    final day = DateTime.utc(date.year, date.month, date.day);
    if (snapshot == null ||
        day.isBefore(snapshot.$1) ||
        day.isAfter(snapshot.$2)) {
      return null;
    }
    return snapshot.$3;
  }

  @override
  Future<void> putRangeScoped(
    DateTime from,
    DateTime to,
    AnchorCacheEntry entry,
    String namespace,
  ) async {
    _snapshots[namespace] = (from, to, entry);
  }

  /// The key represents the calendar date supplied by the caller.
  ///
  /// Do not call `toUtc()` before extracting the date components: a local
  /// midnight such as 2026-06-01 in WIB becomes the previous UTC date.
  String _key(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }
}
