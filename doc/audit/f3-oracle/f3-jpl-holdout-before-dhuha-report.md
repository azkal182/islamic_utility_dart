# F3 JPL holdout comparison

- Fixture SHA-256: `a5fe974a0334b2b4d56bcb3c889c43abe53de776573f1b5c72f5a161d67567cb`
- 32 locations/dates; raw crossings, Shafi Asr, sea level
- Transit P95 target 2 s was approved for F4. Other targets remain proposals; no tolerance was adjusted to observed results.

| Event | Samples | Availability mismatch | Date mismatch | Unknown date | MAE s | P95 s | Max s | Proposed targets met |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| transit | 32 | 0 | 0 | 0 | 0.933 | 1.746 | 1.754 | true |
| sunrise | 32 | 0 | 0 | 0 | 0.454 | 1.237 | 1.279 | true |
| sunset | 32 | 0 | 0 | 0 | 1.751 | 2.870 | 3.192 | true |
| asr_shafii | 32 | 0 | 0 | 0 | 1.551 | 2.389 | 2.471 | true |
| fajr_18 | 32 | 0 | 0 | 0 | 0.450 | 1.361 | 1.397 | true |
| isha_17 | 32 | 0 | 0 | 0 | 1.675 | 2.937 | 3.466 | true |
