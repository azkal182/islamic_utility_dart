# NU Online Jepara baseline B00

- Dataset SHA-256: `43979ba5636762b665747051f4587b24f50143bf4f63501e449a5f4467f15f14`
- Engine source SHA-256: `ce0030dd844ab10ac8fd4cac541a44ea8b9dd83fed883aefbbd998dcd109a1fb`
- 457 days; eight source events per day; UTC+07:00; method LFNU, dynamic horizon.
- Source date is assumed to be the local occurrence date; rollover and source rounding are not independently specified.
- Source values are published computed schedules, not independent astronomical observations.
- Holdout: January–April and September 2027, defined before experiments. Results below are baseline only; no tuning was performed.

| Scenario | Samples | Unavailable | Date mismatch | Exact | MAE (min) | P95 (min) | Max (min) |
|---|---:|---:|---:|---:|---:|---:|---:|
| B00_nearest | 3656 | 0 | 0 | 2109 | 0.423 | 1.000 | 1.000 |
| diagnostic_mixed | 3656 | 0 | 0 | 3547 | 0.030 | 0.000 | 1.000 |
| diagnostic_up | 3656 | 0 | 0 | 3319 | 0.092 | 1.000 | 1.000 |
