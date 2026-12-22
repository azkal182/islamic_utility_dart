import 'package:islamic_utility/islamic_utility.dart';

void main() {
  var assertionsEnabled = false;
  assert(() {
    assertionsEnabled = true;
    return true;
  }());
  if (assertionsEnabled) throw StateError('Run with assertions disabled.');

  for (final coordinates in [
    Coordinates(double.nan, 0),
    Coordinates(91, 0),
    Coordinates(0, double.infinity),
    const Coordinates(0, 0, elevation: double.infinity),
  ]) {
    var rejected = false;
    try {
      PrayerTimes(
        date: DateTime.utc(2026, 5, 1),
        coordinates: coordinates,
        calculationParameters: CalculationMethod.indonesian.parameters,
      );
    } on ArgumentError {
      rejected = true;
    }
    if (!rejected) throw StateError('Invalid coordinates were accepted.');
  }
  print('AUD-008: invalid coordinates rejected with assertions disabled.');
}
