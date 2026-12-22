# Kemenag SIHAT 2026 parity comparison

- Dataset: `test/data/reference/kemenag/national-2026.jsonl.gz`
- Dataset SHA-256: `3f3115e6b2fb2c819c9ca3081f9473814bca1c865fa5030b96c452fec1bfdee8`
- Location-month records: 6204
- Location-days: 188705
- Method: `CalculationMethod.indonesian`, `precision=true`
- Delta sign: package result minus Kemenag, in minutes

Negative MAE/P95 change means the updated engine is closer to Kemenag.
Historical baseline has no dataset hash; verify it separately against the F0 fixture manifest.

| Prayer | Baseline MAE | Updated MAE | MAE change | Baseline P95 | Updated P95 | P95 change |
|---|---:|---:|---:|---:|---:|---:|
| Imsak | 2.49 | 2.48 | -0.01 | 2.95 | 2.93 | -0.02 |
| Fajr/Subuh | 2.49 | 2.48 | -0.01 | 2.95 | 2.93 | -0.02 |
| Sunrise/Terbit | 3.66 | 3.67 | 0.01 | 7.43 | 7.45 | 0.02 |
| Dhuha | 4.85 | 4.84 | -0.01 | 6.08 | 6.07 | -0.02 |
| Dhuhr/Zuhur | 2.50 | 2.50 | 0.00 | 2.95 | 2.95 | 0.00 |
| Asr/Ashar | 2.50 | 2.51 | 0.01 | 2.98 | 3.00 | 0.02 |
| Maghrib | 3.65 | 3.66 | 0.01 | 7.42 | 7.43 | 0.02 |
| Isha/Isya | 2.55 | 2.56 | 0.01 | 2.95 | 2.97 | 0.02 |

## Date-aware comparison (source date assumed)

The source date is treated as the local occurrence date; rollover is not independently specified. Offset is inferred from province. Minute matches compare the unrounded engine clock minute with the minute-only source, not a publication rounding policy.

| Prayer | Samples | Date mismatches | Date + minute matches | Bias (min) | MAE (min) | P95 (min) | P99 (min) | Max abs (min) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Imsak | 188705 | 0 | 59 | -2.43 | 2.47 | 2.93 | 2.97 | 6.61 |
| Fajr/Subuh | 188705 | 0 | 59 | -2.43 | 2.47 | 2.93 | 2.97 | 6.61 |
| Sunrise/Terbit | 188705 | 0 | 64 | 3.68 | 3.68 | 7.45 | 7.87 | 8.21 |
| Dhuha | 188705 | 0 | 0 | -4.83 | 4.83 | 6.06 | 6.30 | 9.50 |
| Dhuhr/Zuhur | 188705 | 0 | 0 | -2.49 | 2.49 | 2.94 | 2.98 | 3.27 |
| Asr/Ashar | 188705 | 0 | 26 | -2.50 | 2.50 | 2.99 | 3.09 | 6.56 |
| Maghrib | 188705 | 0 | 38 | -3.65 | 3.65 | 7.42 | 7.84 | 8.17 |
| Isha/Isya | 188705 | 0 | 67 | -2.55 | 2.55 | 2.96 | 6.33 | 7.46 |
