# F1 — Correctness implementation and validation

Status: F1 implementation and scoped validation complete; the year/elevation accuracy domain is deferred with the user's agreement to F3–F5. Baseline commit `0b1c0e0ee697190a2f09a37554928fb0ed2b148b`; candidate is the uncommitted working tree. No release or expert review is implied by these results. Audit ID tests are in `test/audit_f1_test.dart`.

## AUD-001 — Civil day and Date Line: implemented and tested

- Transit stays near mean solar noon instead of jumping by one UTC day at the Date Line. `civilDayWindow` supplies UTC boundaries for each civil date. Adjacent windows must be contiguous, valid and deterministic. A supplied `locationDate` must contain the instant in that window.
- An independent Skyfield 1.55/JPL DE421 fixture using IANA tzdata 2025.3 covers 72 transits: Date Line, Apia, Kiritimati, Chatham, Fiji, Kathmandu, New York and Jakarta, 2024 leap day and dates around DST and year end. Maximum absolute transit delta is 1.695 s; all satisfy the 5 s gate. Generator: `scripts/generate_f1_civil_transit_reference.py`; fixture: `test/data/reference/astronomy/f1-civil-transits.json`. DE421 SHA-256: `a20a7139da04cbc462454634918e9a9ca69127044e2cc9d4f9c16e238d2deedc`.
- Adjacent-day alias, offset and 23/25-hour tests are included. The fixture is not a global or multi-year astronomy certification. The legacy API without civil windows cannot determine all zones and remains explicitly limited.

## AUD-002 — Isha mode and fallback conflict: implemented and tested

- Fixed interval + zero Isha angle + twilight-angle rule is rejected with `ArgumentError`; ordinary interval presets are tested against the other two rules. Angle and interval modes are exercised across all rules, both hemispheres and polar fallback cases.
- Where a synthetic polar sunset falls after the calculated Isya, Isya is marked unavailable rather than returned as a valid ordered time. This does not choose a new polar estimation policy. Ramadan-specific institutional policy and the general fixed-interval/short-night method remain subject to source and expert review in F2/F5.

## AUD-006 — Mutable inputs: implemented and tested

- Parameter and adjustment maps are snapshotted on construction. Callback results are memoized in bounded caches, including the adjacent dates needed initially. Both date callbacks must remain deterministic for every date throughout use, including after cache eviction; no generic API can freeze an arbitrary callback's future outputs without a finite data snapshot.
- Tests cover mutation after construction and repeated adjacent-day lookups. Build a new `PrayerTimes` to apply new parameters or changed calendar data.

## AUD-007 — Event timeline: implemented and tested

- Current and next events are selected by timestamp from a bounded set of owner schedules. The radius accounts conservatively for configured offsets. Prior-day Isya, owner dates beyond one day, exact boundaries, stale lookups, ties, all-skipped options and comparison against independently enumerated candidates are tested. Unavailable events are omitted. Equal timestamps use owner date and enum order as deterministic tie breakers.
- `ownerDate` identifies the owning schedule; `isNextDay` means the owner is after `locationDate`, not necessarily exactly one day later. Adjacent schedules are cached with a 32-entry limit per schedule. A test benchmark (`f1_timeline_benchmark.dart`) measured 1,000 warmed current/next pairs in 30–131 ms on this machine versus 134–212 ms at baseline; single-machine, non-isolated measurements are indicative, not a performance guarantee.

## AUD-008 — Input validation: implemented within documented scope

- Coordinates and elevation must be finite; latitude and longitude must be in their geographic ranges. Angles must be finite and in 0–90 degrees; Fajr must be positive and Isya must have a positive angle or interval. Negative intervals, malformed windows and conservatively calculated combined offset bounds above seven days are rejected. Nullable options have explicit clear flags. The bounds are engineering constraints, not religious judgments.
- `dart run doc/audit/f1_release_validation.dart` confirms invalid coordinates are rejected with assertions disabled. Tests include incomplete custom parameters, invalid angles, conflicting modes, extremes and nullable reset.
- Official accuracy domains for year and physical elevation are not asserted: DEC-001 calls for independent evidence before setting them. Finite elevation is validated, but the horizon model's accuracy for arbitrary elevations or years is not established. This is a methodology/coverage limitation, not a claim that all finite inputs are validated against observation.

## Baseline comparisons and release limits

- F0 JPL fixture metrics and records match; this is separate from the new civil-transit fixture. Kemenag JSON matches over 188,705 location-days. Kemenag parity is clock-only until AUD-009 is addressed.
- LFNU regenerated in the isolated `f1-lfnu/` directory matches all three F0 JSON comparisons; original fixtures were not overwritten.
- Full suite: 129 passed, two live Hijri backend smoke tests skipped without credentials. Format and analyzer passed; Dart documentation had no warnings or errors. The publish dry-run found one warning because the working tree is uncommitted. Outputs are retained in this directory.
- F1 does not resolve F2's separation of effective and display time, a complete polar-fallback policy, methodology approval, broad oracle coverage or release readiness. See `doc/17-f1-migration.md` for compatibility changes.
