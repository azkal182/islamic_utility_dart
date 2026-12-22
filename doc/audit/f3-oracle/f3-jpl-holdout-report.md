# F3 JPL holdout comparison

- Fixture SHA-256: `ecf620af55ef965ddd8e3dfc09a39363a44f3150e8274d623861f94e58e21f27`
- 32 locations/dates; raw crossings, Shafi Asr, sea level
- User approved the audit target table for F4; no tolerance was adjusted to observed results. These samples do not establish global accuracy.

| Event | Samples | Availability mismatch | Date mismatch | Unknown date | MAE s | P95 s | Max s | Proposed targets met |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| transit | 32 | 0 | 0 | 0 | 0.933 | 1.746 | 1.754 | true |
| sunrise | 32 | 0 | 0 | 0 | 0.454 | 1.237 | 1.279 | true |
| sunset | 32 | 0 | 0 | 0 | 1.751 | 2.870 | 3.192 | true |
| asr_shafii | 32 | 0 | 0 | 0 | 1.551 | 2.389 | 2.471 | true |
| fajr_18 | 32 | 0 | 0 | 0 | 0.450 | 1.361 | 1.397 | true |
| isha_17 | 32 | 0 | 0 | 0 | 1.675 | 2.937 | 3.466 | true |
| dhuha_4_5 | 32 | 0 | 0 | 0 | 0.455 | 1.357 | 1.396 | true |
