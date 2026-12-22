# F3 JPL holdout comparison

- Fixture SHA-256: `85940b316dd4c174bba4eeda3f5d4c02f5c9263c170c7cb765be2fc5fb7db051`
- 32 locations/dates; raw crossings, Shafi Asr, sea level
- Transit P95 target 2 s was approved for F4. Other targets remain proposals; no tolerance was adjusted to observed results.

| Event | Samples | Availability mismatch | Date mismatch | Unknown date | MAE s | P95 s | Max s | Proposed targets met |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| transit | 32 | 0 | 0 | 0 | 0.934 | 2.068 | 2.090 | false |
| sunrise | 32 | 0 | 0 | 0 | 0.517 | 1.228 | 1.669 | true |
| sunset | 32 | 0 | 0 | 0 | 1.738 | 2.962 | 3.146 | true |
| asr_shafii | 32 | 0 | 0 | 0 | 1.481 | 2.742 | 2.759 | true |
| fajr_18 | 32 | 0 | 0 | 0 | 0.553 | 1.414 | 1.421 | true |
| isha_17 | 32 | 0 | 0 | 0 | 1.622 | 3.157 | 3.206 | true |
