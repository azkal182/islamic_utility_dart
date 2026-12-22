import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:test/test.dart';

void main() {
  test(
    'AUD-005 high-latitude crossing availability agrees on the fixed diagnostic deck',
    () {
      final fixture =
          jsonDecode(
                File(
                  'test/data/reference/astronomy/f4-polar-oracle.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final rows = fixture['records'] as List<dynamic>;
      expect(rows, hasLength(32));
      for (final raw in rows) {
        final row = raw as Map<String, dynamic>;
        final parts = (row['date'] as String)
            .split('-')
            .map(int.parse)
            .toList();
        final solar = SolarTime(
          DateTime.utc(parts[0], parts[1], parts[2]),
          Coordinates((row['latitude'] as num).toDouble(), 0),
        );
        final events = row['events'] as Map<String, dynamic>;
        for (final entry in events.entries) {
          final before = entry.key == 'sunrise' || entry.key == 'fajr_18';
          final altitude = switch (entry.key) {
            'sunrise' || 'sunset' => -50 / 60,
            'fajr_18' => -18.0,
            'isha_17' => -17.0,
            _ => throw StateError('Unexpected event'),
          };
          final event = entry.value as Map<String, dynamic>;
          expect(
            solar.canReachAltitude(altitude, afterTransit: !before),
            event['time_utc'] != null,
            reason: '${row['latitude']} ${row['date']} ${entry.key}',
          );
        }
      }
    },
  );
}
