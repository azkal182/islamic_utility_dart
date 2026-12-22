import 'dart:convert';
import 'package:islamic_utility/src/calendar_hijri/adjustment/adjustment_record.dart';

class AdjustmentCacheEntry {
  const AdjustmentCacheEntry({
    required this.records,
    this.etag,
    required this.cachedAt,
    required this.ttl,
    this.namespace,
  });

  final List<AdjustmentRecord> records;
  final String? etag;
  final DateTime cachedAt;
  final Duration ttl;
  final String? namespace;

  bool get isFresh => DateTime.now().toUtc().isBefore(cachedAt.add(ttl));
}

abstract class HijriAdjustmentCache {
  AdjustmentCacheEntry? get(DateTime date);

  Future<void> put(DateTime date, AdjustmentCacheEntry entry);
}

abstract interface class ScopedHijriAdjustmentCache {
  AdjustmentCacheEntry? getScoped(DateTime date, String namespace);
  Future<void> putScoped(
    DateTime date,
    AdjustmentCacheEntry entry,
    String namespace,
  );
}

class InMemoryHijriAdjustmentCache
    implements HijriAdjustmentCache, ScopedHijriAdjustmentCache {
  final Map<String, AdjustmentCacheEntry> _store = {};

  @override
  AdjustmentCacheEntry? get(DateTime date) => _store[_key(date)];

  @override
  Future<void> put(DateTime date, AdjustmentCacheEntry entry) async {
    _store[_key(date)] = entry;
  }

  String _scopedKey(DateTime date, String namespace) =>
      'v2:${base64Url.encode(utf8.encode(namespace))}:d:${_key(date)}';

  @override
  AdjustmentCacheEntry? getScoped(DateTime date, String namespace) =>
      _store[_scopedKey(date, namespace)];

  @override
  Future<void> putScoped(
    DateTime date,
    AdjustmentCacheEntry entry,
    String namespace,
  ) async {
    _store[_scopedKey(date, namespace)] = entry;
  }

  /// Use the supplied calendar date components. Converting a local midnight
  /// to UTC first can move it to the previous calendar date.
  String _key(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }
}
