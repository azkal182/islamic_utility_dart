import 'package:islamic_utility/islamic_utility.dart';

void main() {
  final date = DateTime.utc(2026, 5, 1);
  final times = PrayerTimes(
    date: date,
    coordinates: const Coordinates(-6.2, 106.8),
    calculationParameters: CalculationMethod.indonesian.parameters,
    precision: true,
  );
  final at = times.dhuhr.add(const Duration(minutes: 10));
  var checksum = 0;
  void run(int count) {
    for (var i = 0; i < count; i++) {
      checksum += times.currentPrayer(date: at, locationDate: date).index;
      checksum += times
          .nextPrayerDetails(at: at, locationDate: date)
          .prayer
          .index;
    }
  }

  run(100);
  for (var i = 1; i <= 3; i++) {
    final watch = Stopwatch()..start();
    run(1000);
    watch.stop();
    print('trial=$i pairs=1000 elapsed_ms=${watch.elapsedMicroseconds / 1000}');
  }
  print('checksum=$checksum');
}
