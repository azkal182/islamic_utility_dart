import 'dart:io';
import 'package:islamic_utility/islamic_utility.dart';

void main() {
  const iterations = 10000;
  final parameters = CalculationMethod.indonesian.parameters;
  const coordinates = Coordinates(-6.2, 106.8);
  int checksum = 0;
  void calculate(int count) {
    for (var i = 0; i < count; i++) {
      final result = PrayerTimes(
        date: DateTime.utc(2026, 1, 1 + i % 365),
        coordinates: coordinates,
        calculationParameters: parameters,
        precision: true,
      );
      checksum += result.fajr.second;
    }
  }

  calculate(1000);
  for (var trial = 1; trial <= 3; trial++) {
    final stopwatch = Stopwatch()..start();
    calculate(iterations);
    stopwatch.stop();
    print(
      'trial=$trial iterations=$iterations elapsed_ms=${stopwatch.elapsedMicroseconds / 1000} current_rss_bytes=${ProcessInfo.currentRss} max_rss_bytes=${ProcessInfo.maxRss}',
    );
  }
  print('checksum=$checksum; RSS is process-wide, not per-schedule allocation');
}
