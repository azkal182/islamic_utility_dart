# F3 — Validation infrastructure and baseline

Status: F3 local infrastructure and baseline complete; remote CI will be run by the user at the end. Expert review and extended coverage belong to later gates and remain open. Baseline audited commit `0b1c0e0ee697190a2f09a37554928fb0ed2b148b`; candidate is the uncommitted working tree. F3 does not change production prayer formulas.

## AUD-009 — Date-aware comparison

- `scripts/reference_time_comparison.dart` compares full local date/time and retains subsecond signed deltas; it separately exposes historical clock-only values. Tests cover same clock on different days, offset, rollover and invalid input.
- Both official-schedule analyzers report date mismatch, exact minute, signed bias, MAE, P50/P95/P99 and maximum, with input fixture hashes. Date is assumed to be the local occurrence date because the minute-only sources do not specify rollover; Kemenag timezone offsets are inferred from province. This cannot prove the source's actual rollover semantics.
- Kemenag: 188,705 location-days, zero missing source values, zero unavailable engine values, and zero date mismatches under the stated assumptions. The historical clock-only baseline remains preserved. Bangsri: mixed 64 and round-up 249 mismatches out of 2,920; zero date mismatches under the same date assumption.
- Outputs: `f3-kemenag.json`, `f3-kemenag.md`, and `f3-lfnu/`. New LFNU outputs go to build/ by default, avoiding overwriting historical reference files.

## Supplied Jepara dataset

- Three supplied files copied unchanged into `test/data/reference/lfnu/jepara-2026-2027/`; their hashes and assumptions are recorded there. CSV and JSON agree across 457 consecutive days, 3,656 event values, 30 Ramadan days. Page HTML hashes cannot be checked without the original HTML.
- B00 with package-default nearest-minute and LFNU dynamic horizon: 2,114/3,656 exact, MAE 0.422 min, P95 1 min, max 1 min, no unavailable events or assumed-date mismatch. Diagnostic mixed: 3,554 exact; all-up: 3,322 exact. These rounding scenarios are diagnostic, not proof of NU's internal rounding.
- Holdout January–April and September 2027 was designated before experiments; B00 is reported separately and no parameter tuning was performed. The existing dynamic horizon at 26 m is -0.9829045724 degrees; a fixed-horizon override is not available in the public API. Source parameters and uncertain future Ramadan flags are documented in the dataset README. Outputs `f3-jepara/` include per-event CSV and grouped JSON metrics.

## AUD-010 — Independent fixtures and frozen F4 targets

- Independent JPL DE421/Skyfield holdout: 32 location-date records, 7 raw events, zero availability/date mismatches. User-approved normal-condition targets: transit P95 2 seconds/max 5 seconds; other six events P95 10/max 30 seconds. `scripts/check_f4_targets.dart` evaluates this particular fixture; all seven currently pass. Transit P95 1.746 seconds; Dhuha 1.357 seconds.
- The initial whole-second oracle gave transit P95 2.068 seconds; the same cases were regenerated with subsecond oracle timestamps, yielding 1.746 seconds. Both source fixtures and original reports are archived; `test/f3_oracle_fixture_provenance_test.py` checks model/case equivalence and original timestamp rounding. Adding Dhuha did not alter previously generated event timestamps.
- 24 additional DE421 elevation diagnostic records at 0–3,000 m give max absolute error 1.700 seconds for transit/sunrise/sunset using the engine horizon threshold. This checks solver/solar position under matched definitions, not independent horizon-model correctness.
- `scripts/analyze_f3_angular_residual.py` evaluates Skyfield topocentric altitude at engine timestamps for all six altitude crossings (192 samples). Residual maxima are recorded in `f3-oracle/f3-angular-residual.json`; sunset maximum 35.538 arcseconds. These are diagnostics, not a signed-off angular gate, and transit is not treated as an altitude root.
- Remaining gaps: dense grazing cases, all presets, polar availability and long-term/year/elevation domain remain for F4–F6. P95 at 32 samples has limited statistical power. Do not infer F4 research complete from this pass.

## AUD-014 — Engineering

- `.github/workflows/dart.yml` pins Dart 3.14.2 and lock snapshot, checks fixtures, validates Jepara data, runs format/analyze/tests, local benchmark reports and documentation. A manual job runs the target gate. It has been exercised locally but not on GitHub; actual remote status is unknown.
- `scripts/check_reference_manifest.py` verifies 57 reference files with Git checkout line-ending conventions. Three supplied files are protected byte-for-byte by `.gitattributes`.
- `scripts/benchmark_engine.dart` and `check_performance_budget.dart` cover daily/month/year/many-location/cached-lookup workloads. On this machine the measured median for 365 schedules was 42.034 ms and 1,000 cached lookup pairs 15.192 ms. User approved soft warning budgets max(2×median, median+5ms) on comparable machines; a repeated run stayed within all budgets. Process-wide RSS is recorded, not per-schedule allocations.
- Local validation: 146 Dart tests passed, 2 live Hijri API smoke tests skipped; 3 Python tests passed; analyzer and formatter passed; Dart docs generated with zero warnings/errors. Release/publish and Flutter notification integration remain outside F3 and have not been verified.
