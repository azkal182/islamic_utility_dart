# F3 JPL holdout comparison

- Fixture SHA-256: `ecf620af55ef965ddd8e3dfc09a39363a44f3150e8274d623861f94e58e21f27`
- 32 locations/dates; raw crossings, Shafi Asr, sea level
- User approved the audit target table for F4; no tolerance was adjusted to observed results. These samples do not establish global accuracy.

| Event | Samples | Availability mismatch | Date mismatch | Unknown date | MAE s | P95 s | Max s | Proposed targets met |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| transit | 32 | 0 | 0 | 0 | 0.933 | 1.746 | 1.754 | true |
| sunrise | 32 | 0 | 0 | 0 | 0.842 | 2.024 | 2.042 | true |
| sunset | 32 | 0 | 0 | 0 | 1.065 | 2.164 | 2.369 | true |
| asr_shafii | 32 | 0 | 0 | 0 | 0.936 | 1.872 | 1.883 | true |
| fajr_18 | 32 | 0 | 0 | 0 | 0.919 | 2.061 | 2.079 | true |
| isha_17 | 32 | 0 | 0 | 0 | 0.999 | 2.190 | 2.493 | true |
| dhuha_4_5 | 32 | 0 | 0 | 0 | 0.941 | 2.172 | 2.183 | true |
