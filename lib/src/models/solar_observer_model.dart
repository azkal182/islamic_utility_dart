/// Coordinate model for solar altitude crossings.
enum SolarObserverModel {
  /// Observer-corrected position using the F4 Meeus/NREL-style model.
  topocentric,

  /// Existing geocentric model retained for historical comparison.
  geocentricLegacy,
}
