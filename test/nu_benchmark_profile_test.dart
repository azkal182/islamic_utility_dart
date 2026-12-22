import 'package:islamic_utility/islamic_utility.dart';
import 'package:test/test.dart';

import '../scripts/nu_benchmark_profile.dart';

void main() {
  test('candidate display does not change supplied effective time', () {
    final effective = DateTime.utc(2027, 1, 1, 4, 0, 0, 500);
    final result = nuBenchmarkDisplay(
      prayer: Prayer.fajr,
      effectiveUtc: effective,
      profile: NuBenchmarkProfile.midnightAsrEmpirical,
    );
    expect(result, DateTime.utc(2027, 1, 1, 4));
    expect(effective, DateTime.utc(2027, 1, 1, 4, 0, 0, 500));
  });

  test(
    'Asr alternative must exist and is not silently replaced by standard',
    () {
      final effective = DateTime.utc(2027, 1, 1, 8, 0, 10);
      expect(
        nuBenchmarkDisplay(
          prayer: Prayer.asr,
          effectiveUtc: effective,
          profile: NuBenchmarkProfile.midnightAsr,
        ),
        isNull,
      );
      expect(
        nuBenchmarkDisplay(
          prayer: Prayer.asr,
          effectiveUtc: effective,
          profile: NuBenchmarkProfile.midnightAsr,
          midnightAsrUtc: DateTime.utc(2027, 1, 1, 8, 1, 10),
        ),
        DateTime.utc(2027, 1, 1, 8, 2),
      );
    },
  );

  test('sunrise uses nearest and other events round up', () {
    final value = DateTime.utc(2027, 1, 1, 5, 0, 20);
    expect(
      nuBenchmarkDisplay(
        prayer: Prayer.sunrise,
        effectiveUtc: value,
        profile: NuBenchmarkProfile.mixed,
      ),
      DateTime.utc(2027, 1, 1, 5),
    );
    expect(
      nuBenchmarkDisplay(
        prayer: Prayer.isha,
        effectiveUtc: value,
        profile: NuBenchmarkProfile.mixed,
      ),
      DateTime.utc(2027, 1, 1, 5, 1),
    );
  });
}
