# LFNU Bangsri 2026: engine comparison

- Dataset: `test/data/reference/lfnu/bangsri-2026.json`
- Dataset SHA-256: `01f39134d98c1195173c92990971b4f453e61cd690bbaf29e25dea9fa57bc648`
- Location: Bangsri, Kabupaten Jepara, Jawa Tengah
- Coordinates: -6.522777777777778, 110.76; elevation 64 m
- Method: `CalculationMethod.lfnu`, `precision=true`; Ramadan Maghrib adjustment follows each PDF Hijri month
- Samples: 365 days per event
- Delta sign: engine minus NU Online, in minutes; negative means engine is earlier
- Legacy clock-only metrics truncate fractional seconds; source is minute-resolution and rounding is not inferred.

| Event | Mean delta | Median | MAE | P95 abs | Within ±1 min | >5 min | Max abs case |
|---|---:|---:|---:|---:|---:|---:|---|
| Imsak | -0.48 | -0.47 | 0.48 | 0.92 | 365 (100.00%) | 0 (0.00%) | 2026-01-16 (-0.98) |
| Fajr/Subuh | -0.48 | -0.47 | 0.48 | 0.92 | 365 (100.00%) | 0 (0.00%) | 2026-01-16 (-0.98) |
| Sunrise/Terbit | -0.01 | 0.00 | 0.26 | 0.48 | 365 (100.00%) | 0 (0.00%) | 2026-01-05 (-0.50) |
| Dhuha | -0.48 | -0.45 | 0.48 | 0.93 | 365 (100.00%) | 0 (0.00%) | 2026-09-13 (-0.98) |
| Dhuhr/Zuhur | -0.50 | -0.50 | 0.50 | 0.95 | 365 (100.00%) | 0 (0.00%) | 2026-02-25 (-0.98) |
| Asr/Ashar | -0.51 | -0.48 | 0.51 | 0.98 | 351 (96.16%) | 0 (0.00%) | 2026-02-08 (-1.12) |
| Maghrib | -0.50 | -0.50 | 0.50 | 0.95 | 365 (100.00%) | 0 (0.00%) | 2026-01-29 (-0.98) |
| Isha/Isya | -0.47 | -0.47 | 0.47 | 0.92 | 365 (100.00%) | 0 (0.00%) | 2026-07-13 (-1.00) |

## Date-aware comparison (source date assumed)

The source schedule date is assumed to be the local occurrence date; midnight rollover is not independently specified. The mixed policy uses nearest-minute sunrise and rounds other events up; the second policy rounds every event up. Both policies operate on the full timestamp.

| Event | Samples | Date mismatches | Date + minute matches | Mixed display matches | Round-up display matches | Bias (min) | MAE (min) | P95 (min) | P99 (min) | Max abs (min) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Imsak | 365 | 0 | 5 | 360 | 360 | -0.47 | 0.47 | 0.91 | 0.97 | 0.98 |
| Fajr/Subuh | 365 | 0 | 5 | 360 | 360 | -0.47 | 0.47 | 0.91 | 0.97 | 0.98 |
| Sunrise/Terbit | 365 | 0 | 185 | 365 | 180 | -0.00 | 0.26 | 0.47 | 0.50 | 0.50 |
| Dhuha | 365 | 0 | 9 | 356 | 356 | -0.47 | 0.47 | 0.93 | 0.97 | 0.98 |
| Dhuhr/Zuhur | 365 | 0 | 5 | 360 | 360 | -0.49 | 0.49 | 0.93 | 0.97 | 0.98 |
| Asr/Ashar | 365 | 0 | 16 | 335 | 335 | -0.50 | 0.51 | 0.97 | 1.07 | 1.11 |
| Maghrib | 365 | 0 | 5 | 360 | 360 | -0.49 | 0.49 | 0.95 | 0.98 | 0.98 |
| Isha/Isya | 365 | 0 | 5 | 360 | 360 | -0.46 | 0.46 | 0.91 | 0.97 | 0.98 |
