# Kemenag SIHAT 2026 parity baseline

- Dataset: `test/data/reference/kemenag/national-2026.jsonl.gz`
- Dataset SHA-256: `3f3115e6b2fb2c819c9ca3081f9473814bca1c865fa5030b96c452fec1bfdee8`
- Location-month records: 6204
- Location-days: 188705
- Method: `CalculationMethod.indonesian`, `precision=true`
- Delta sign: package result minus Kemenag, in minutes

| Prayer | Samples | Mean | Median | MAE | P95 abs | Within ±1 min | >5 min | Max abs case |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| Imsak | 188705 | -2.45 | -2.48 | 2.49 | 2.95 | 103 (0.05%) | 89 (0.05%) | 2026-12-22, PEKAJANG KAB. LINGGA, KEPULAUAN RIAU (-6.62) |
| Fajr/Subuh | 188705 | -2.45 | -2.48 | 2.49 | 2.95 | 103 (0.05%) | 89 (0.05%) | 2026-12-22, PEKAJANG KAB. LINGGA, KEPULAUAN RIAU (-6.62) |
| Sunrise/Terbit | 188705 | 3.66 | 3.27 | 3.66 | 7.43 | 96 (0.05%) | 20559 (10.89%) | 2026-12-24, KAB. TIMOR TENGAH SELATAN, NUSA TENGGARA TIMUR (8.20) |
| Dhuha | 188705 | -4.85 | -4.83 | 4.85 | 6.08 | 0 (0.00%) | 83017 (43.99%) | 2026-12-30, PEKAJANG KAB. LINGGA, KEPULAUAN RIAU (-9.52) |
| Dhuhr/Zuhur | 188705 | -2.51 | -2.50 | 2.51 | 2.95 | 0 (0.00%) | 0 (0.00%) | 2026-03-21, KAB. PEMALANG, JAWA TENGAH (-3.30) |
| Asr/Ashar | 188705 | -2.52 | -2.52 | 2.52 | 3.00 | 53 (0.03%) | 28 (0.01%) | 2026-09-26, PEKAJANG KAB. LINGGA, KEPULAUAN RIAU (-6.57) |
| Maghrib | 188705 | -3.67 | -3.28 | 3.67 | 7.45 | 96 (0.05%) | 20556 (10.89%) | 2026-12-15, KAB. TIMOR TENGAH SELATAN, NUSA TENGGARA TIMUR (-8.17) |
| Isha/Isya | 188705 | -2.57 | -2.52 | 2.57 | 2.98 | 95 (0.05%) | 2282 (1.21%) | 2026-12-13, KAB. INTAN JAYA, PAPUA (-7.47) |

## Date-aware comparison (source date assumed)

The source date is treated as the local occurrence date; rollover is not independently specified. Offset is inferred from province. Minute matches compare the unrounded engine clock minute with the minute-only source, not a publication rounding policy.

| Prayer | Samples | Date mismatches | Date + minute matches | Bias (min) | MAE (min) | P95 (min) | P99 (min) | Max abs (min) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Imsak | 188705 | 0 | 60 | -2.44 | 2.48 | 2.94 | 2.98 | 6.61 |
| Fajr/Subuh | 188705 | 0 | 60 | -2.44 | 2.48 | 2.94 | 2.98 | 6.61 |
| Sunrise/Terbit | 188705 | 0 | 63 | 3.67 | 3.67 | 7.44 | 7.86 | 8.20 |
| Dhuha | 188705 | 0 | 0 | -4.84 | 4.84 | 6.07 | 6.31 | 9.51 |
| Dhuhr/Zuhur | 188705 | 0 | 0 | -2.50 | 2.50 | 2.95 | 2.99 | 3.29 |
| Asr/Ashar | 188705 | 0 | 27 | -2.51 | 2.51 | 3.00 | 3.10 | 6.55 |
| Maghrib | 188705 | 0 | 38 | -3.66 | 3.66 | 7.43 | 7.85 | 8.16 |
| Isha/Isya | 188705 | 0 | 67 | -2.56 | 2.56 | 2.97 | 6.34 | 7.46 |
