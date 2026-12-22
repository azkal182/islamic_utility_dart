import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/islamic_utility.dart';

import 'f4_topocentric_candidate.dart';

void main() {
  final solar = SolarTime(
    DateTime.utc(2026, 5, 1),
    const Coordinates(-6.2, 106.8),
    observerModel: SolarObserverModel.geocentricLegacy,
  );
  var sum = 0.0;
  double run(bool candidate, int count) {
    final watch = Stopwatch()..start();
    for (var i = 0; i < count; i++) {
      sum += candidate
          ? solveTopocentric(solar, -18, afterTransit: false).hour!
          : solar.hourAngle(-18, false);
    }
    watch.stop();
    return watch.elapsedMicroseconds / 1000;
  }

  run(false, 100);
  run(true, 100);
  for (var i = 0; i < 5; i++) {
    print(
      'trial=${i + 1} baseline_1000_ms=${run(false, 1000)} candidate_1000_ms=${run(true, 1000)}',
    );
  }
  print('checksum=$sum; microbenchmark is one crossing, not a full schedule');
  void scheduleYear(bool candidate) {
    for (var i = 0; i < 365; i++) {
      final date = DateTime.utc(2026, 1, 1 + i);
      final times = PrayerTimes(
        date: date,
        coordinates: const Coordinates(-6.2, 106.8),
        calculationParameters: CalculationMethod.indonesian.parameters,
        precision: true,
        observerModel: SolarObserverModel.geocentricLegacy,
      );
      sum += times.fajr.second;
      if (candidate) {
        final solar = SolarTime(
          date,
          const Coordinates(-6.2, 106.8),
          observerModel: SolarObserverModel.geocentricLegacy,
        );
        for (final e in <({double target, bool after})>[
          (target: -20, after: false),
          (target: solar.horizonAltitude, after: false),
          (target: solar.afternoonAltitude(1), after: true),
          (target: solar.horizonAltitude, after: true),
          (target: -18, after: true),
        ]) {
          sum +=
              solveTopocentric(solar, e.target, afterTransit: e.after).hour ??
              0;
        }
      }
    }
  }

  scheduleYear(false);
  scheduleYear(true);
  for (var i = 0; i < 5; i++) {
    var watch = Stopwatch()..start();
    scheduleYear(false);
    final baseline = watch.elapsedMicroseconds / 1000;
    watch = Stopwatch()..start();
    scheduleYear(true);
    print(
      'year_trial=${i + 1} baseline_365_ms=$baseline candidate_additive_365_ms=${watch.elapsedMicroseconds / 1000}',
    );
  }
  print(
    'Additive simulation performs baseline plus candidate and is an upper-bound proxy, not integrated candidate performance.',
  );
}
