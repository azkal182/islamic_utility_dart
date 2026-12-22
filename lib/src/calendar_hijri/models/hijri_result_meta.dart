class HijriResultMeta {
  const HijriResultMeta({
    required this.source,
    this.isAdjusted = false,
    this.adjustmentDays = 0,
    this.isProvisional = false,
    this.anchorDate,
    this.nextAnchorDate,
    this.authority,
    this.revision,
    this.validationStatus = 'official',
    this.cacheIsStale,
    this.cacheUpdatedAt,
  });

  final String source;
  final bool isAdjusted;
  final int adjustmentDays;
  final bool isProvisional;
  final DateTime? anchorDate;
  final DateTime? nextAnchorDate;
  final String? authority;
  final int? revision;

  /// Describes how strongly the result is supported by official anchors.
  ///
  /// Values currently used by the official provider are `official`,
  /// `inferred_validated`, and `provisional`.
  final String validationStatus;

  /// Cache freshness is independent of whether an anchor is provisional.
  /// Null when the value did not originate from an anchor cache.
  final bool? cacheIsStale;
  final DateTime? cacheUpdatedAt;
}
