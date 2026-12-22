import 'dart:convert';
import 'dart:io';

import 'package:islamic_utility/src/core/solar_time.dart';
import 'package:islamic_utility/src/models/coordinates.dart';
import 'package:test/test.dart';

void main() {
  test(
    'AUD-005 grazing crossing availability agrees with independent oracle',
    () {
      final source =
          jsonDecode(
                File(
                  'test/data/reference/astronomy/f4-near-grazing-oracle.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final rows = source['records'] as List<dynamic>;
      expect(rows.length, 16);
      final disagreements = <String>[];
      for (final raw in rows) {
        final row = raw as Map<String, dynamic>;
        final p = (row['date'] as String).split('-').map(int.parse).toList();
        final latitude = (row['latitude'] as num).toDouble();
        final solar = SolarTime(
          DateTime.utc(p[0], p[1], p[2]),
          Coordinates(latitude, 0),
        );
        for (final entry in (row['events'] as Map<String, dynamic>).entries) {
          final before = entry.key == 'sunrise' || entry.key == 'fajr_18';
          final altitude = switch (entry.key) {
            'sunrise' || 'sunset' => -50 / 60,
            'fajr_18' => -18.0,
            'isha_17' => -17.0,
            _ => throw StateError('Unknown event'),
          };
          final expected =
              (entry.value as Map<String, dynamic>)['time_utc'] != null;
          if (solar.canReachAltitude(altitude, afterTransit: !before) !=
              expected) {
            disagreements.add('${row['date']}/$latitude/${entry.key}');
          }
        }
      }
      expect(
        disagreements,
        isEmpty,
        reason: 'Independent grazing deck: $disagreements',
      );
    },
  );
}
