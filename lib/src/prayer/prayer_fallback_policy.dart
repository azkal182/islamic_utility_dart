/// Handling of estimates when a solar event or method boundary needs fallback.
enum PrayerFallbackPolicy {
  /// Preserve the engine's existing estimation and method-limit behavior.
  legacyEstimate,

  /// Expose fallback-dependent events as unavailable instead of estimates.
  unavailable,
}

/// Why an event uses a fallback or has no usable time.
enum PrayerFallbackReason {
  /// A horizon crossing was not available to the solver.
  horizonCrossingUnavailable,

  /// The target crossing was not found; a solver limitation is also possible.
  altitudeCrossingUnavailableOrSolverFailure,

  /// An event's solar geometry is outside the formula's valid domain.
  invalidSolarGeometry,

  /// A configured method imposed a seasonal or night-portion limit.
  methodLimit,

  /// An event depended on an estimated or unavailable event.
  dependencyFallback,

  /// A calculated event conflicted with an estimated sunset.
  incoherentFallback,
}
