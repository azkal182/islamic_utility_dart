import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:islamic_utility/islamic_utility.dart';

void main(List<String> args) {
  final output = args.isEmpty
      ? 'build/reference/performance-baseline.json'
      : args.single;
  final params = CalculationMethod.indonesian.parameters;
  const jakarta = Coordinates(-6.2, 106.8);
  var checksum = 0;
  void schedules(int days, {bool manyLocations = false}) {
    for (var i = 0; i < days; i++) {
      final coords = manyLocations
          ? Coordinates(-10 + (i % 20).toDouble(), 95 + (i % 40).toDouble())
          : jakarta;
      final result = PrayerTimes(
        date: DateTime.utc(2026, 1, 1 + i % 365),
        coordinates: coords,
        calculationParameters: params,
        precision: true,
      );
      checksum += result.fajr.second;
    }
  }

  final schedule = PrayerTimes(
    date: DateTime.utc(2026, 5, 1),
    coordinates: jakarta,
    calculationParameters: params,
    precision: true,
  );
  final instant = schedule.dhuhr.add(const Duration(minutes: 10));
  void lookups() {
    for (var i = 0; i < 1000; i++) {
      checksum += schedule
          .currentPrayer(date: instant, locationDate: DateTime.utc(2026, 5, 1))
          .index;
      checksum += schedule
          .nextPrayerDetails(
            at: instant,
            locationDate: DateTime.utc(2026, 5, 1),
          )
          .prayer
          .index;
    }
  }

  final cases = <String, void Function()>{
    'daily_1000': () => schedules(1000),
    'month_30': () => schedules(30),
    'year_365': () => schedules(365),
    'locations_1000': () => schedules(1000, manyLocations: true),
    'cached_lookup_pairs_1000': lookups,
  };
  schedules(100);
  lookups();
  final results = <String, dynamic>{};
  for (final entry in cases.entries) {
    final samples = <double>[];
    for (var i = 0; i < 5; i++) {
      final watch = Stopwatch()..start();
      entry.value();
      watch.stop();
      samples.add(watch.elapsedMicroseconds / 1000);
    }
    final sorted = [...samples]..sort();
    final median = sorted[2];
    results[entry.key] = {
      'samples_ms': samples,
      'median_ms': median,
      'proposed_budget_ms': math.max(median * 2, median + 5),
    };
  }
  final files =
      Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final bytes = BytesBuilder();
  for (final file in files) {
    bytes.add(utf8.encode('${file.path.replaceAll('\\', '/')}\n'));
    bytes.add(file.readAsBytesSync());
  }
  final report = {
    'dart_version': Platform.version,
    'operating_system': Platform.operatingSystem,
    'processors': Platform.numberOfProcessors,
    'engine_source_sha256': sha256.convert(bytes.takeBytes()).toString(),
    'policy':
        'proposed soft budget: max(2 * measured median, median + 5 ms), same machine; not yet approved',
    'rss_current_bytes': ProcessInfo.currentRss,
    'rss_peak_process_bytes': ProcessInfo.maxRss,
    'checksum': checksum,
    'workloads': results,
  };
  final target = File(output);
  target.parent.createSync(recursive: true);
  target.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(report)}\n',
  );
  print(const JsonEncoder.withIndent('  ').convert(report));
}
