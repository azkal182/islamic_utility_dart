# F3 JPL holdout comparison

- Fixture SHA-256: `4832511993347c1aa5d0b00f5314707e039ef964c5b8de6fd06a30b9bbd5d906`
- 24 locations/dates; raw crossings, Shafi Asr, sea level
- User approved the audit target table for F4; no tolerance was adjusted to observed results. These samples do not establish global accuracy.

| Event | Samples | Availability mismatch | Date mismatch | Unknown date | MAE s | P95 s | Max s | Proposed targets met |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| transit | 24 | 0 | 0 | 0 | 0.489 | 1.506 | 1.510 | true |
| sunrise | 24 | 0 | 0 | 0 | 0.455 | 1.466 | 1.589 | true |
| sunset | 24 | 0 | 0 | 0 | 0.591 | 1.627 | 1.731 | true |
| asr_shafii | 24 | 0 | 0 | 0 | 0.498 | 1.518 | 1.601 | true |
| fajr_18 | 24 | 0 | 0 | 0 | 0.534 | 1.586 | 1.796 | true |
| isha_17 | 24 | 0 | 0 | 0 | 0.500 | 1.523 | 1.600 | true |
| dhuha_4_5 | 24 | 0 | 0 | 0 | 0.514 | 1.543 | 1.683 | true |
