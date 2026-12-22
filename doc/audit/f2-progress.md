# F2 — Effective time, fallback and provenance

Status: engineering implementation and local validation complete. F2 does not have
expert-falak approval; the selection of effective Maghrib and Fajr as the
Sunnah interval is an agreed software convention awaiting that review. The
candidate is the uncommitted working tree; baseline is F0 commit
`0b1c0e0ee697190a2f09a37554928fb0ed2b148b`.

## AUD-003 — Raw, effective and display times

- `PrayerEventResult` exposes raw astronomical, method-effective and display
  times. `currentPrayer`, `nextPrayerDetails` and Sunnah calculations use
  effective time; legacy getters and `timeForPrayer` expose display time.
- `PrayerTimeRounding` selects exact, nearest-minute or round-up per event;
  minute rollover and subsecond handling are tested. Solar calculations and
  night fractions retain fractional seconds. Internal resolution is not an
  observational accuracy claim; seasonal methods may still round internally.
- The former F1 tie test used times tied only after display rounding. It now
  uses an actual effective-time Imsak/Fajr tie. Historical whole-second golden
  fixtures are still checked after explicit truncation to their source precision;
  their reference values were not changed.

## AUD-004 — Explicit fallback and provenance

- Default `legacyEstimate` preserves existing fallback behavior. The
  `unavailable` policy suppresses fallback-dependent effective events while
  retaining any independently calculated raw crossing. Fallback reason and
  prayer/solar dependencies are exposed. A missing crossing is deliberately
  reported as unavailable-or-solver-failure where the solver cannot distinguish
  physical absence from its own limitation.
- Tests cover north/south polar day/night, normal locations, short nights,
  method-limited real crossings, event selection and unavailable dependencies.
  Nearest-day/latitude and custom policies are not invented. The existing
  northern-only Moonsighting Committee condition remains pending authoritative
  method and expert review; grazing solver validation belongs to AUD-005.

## AUD-013 — Sunnah dependencies

- Night fractions use effective Maghrib and next Fajr and round once at output.
  `usesFallback` and the two dependency results expose provenance. Missing or
  nonpositive intervals throw `StateError`. This is not a universal fiqh claim.

## Indonesia and astronomical comparisons

- Against the existing 32-record JPL fixture, F0 versus F2 MAE in seconds is:
  transit 0.688→0.953, sunrise 1.968→1.814, sunset 2.194→2.690, Asr
  3.562→3.925, Fajr 1.357→1.240, Isya 1.571→1.930. Availability mismatch
  remains zero. These mixed results do not justify a general accuracy claim.
- The separate 72-record F1 civil-transit oracle still passes its 5-second
  gate, with a maximum absolute delta of 1.768 seconds on F2.
- Kemenag aggregate output over 188,705 location-days is identical to F0;
  the existing script truncates fractions and compares clock-only values, so it
  cannot establish fractional-second or date correctness (AUD-009).
- LFNU Bangsri direct rounding of actual timestamps changes mixed-rounding
  mismatches from 35 to 64, and all-round-up from 216 to 249, out of 2,920.
  Whole-second exports hide the effect: when a crossing occurs just after an
  exact minute, rounding up the untruncated instant goes to the next minute.
  `f2_lfnu_actual_rounding.dart`, `f2-lfnu-actual-baseline.json` and
  `f2-lfnu-actual-current.json` reproduce both. No PDF-derived offset is used.

## Remaining gates

- Local verification: 139 tests passed, two live Hijri smoke tests skipped;
  analyzer and formatter passed, and Dart documentation generated with zero
  warnings/errors. Full output is in `f2-tests.log`, `f2-analyze.log` and
  `f2-doc.log`.
- Review the fallback policies and Sunnah interval with an expert in falak.
- Extended independent oracle, date-aware parity, method provenance, global
  and year/elevation validation remain in F3–F6. The LFNU change should be
  reviewed for client display policy; it is not itself proof of worse astronomy.
- This changes boundary semantics, precision, provenance enum values, and
  error behavior. Review SemVer and migrate clients before release; see
  `doc/18-f2-time-contract.md`.
