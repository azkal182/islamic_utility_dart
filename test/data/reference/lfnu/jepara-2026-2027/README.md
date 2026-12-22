# NU Online Kabupaten Jepara, 2026-10 to 2027-12

The user supplied the three files in this directory. Their bytes are retained
unchanged; no published value is used as an input to the prayer engine.

| File | SHA-256 |
|---|---|
| `ISLAMIC_UTILITY_NU_BENCHMARK_PARAMETERS.md` | `993ce6405d5fe71542a351f1715b7bf7421a02eaff4ff7d5beceed4993c63f63` |
| `nu_jepara_prayer_times_2026-10_to_2027-12.csv` | `959d212a1481d9d670608b967ebb3bc354d0deb52da0e564aa1ae130a4fe20e8` |
| `nu_jepara_prayer_times_2026-10_to_2027-12.json` | `43979ba5636762b665747051f4587b24f50143bf4f63501e449a5f4467f15f14` |

The CSV and JSON contain 457 consecutive days and 3,656 minute-resolution
event values, of which 30 days carry the Ramadan flag. Coordinates are
latitude −6.58879°, longitude 110.674333°, elevation 26 m and UTC+07:00.
The JSON includes monthly page URLs and source HTML hashes; those hashes have
not been independently verified because the corresponding HTML was not supplied.
Future Ramadan flags are provisional, as the supplied metadata states.

The source reports a displayed horizon angle of −0°59′; its exact internal
value and rounding are not known. The current engine's elevation-aware horizon
is used for baseline B00; a fixed effective-horizon override is not exposed by
the public API. The supplied benchmark document is a proposal, not a claim
that every parameter or experiment is implemented. No tuning to this dataset
has been performed.

January–April and September 2027 are designated holdout before experiments;
other dates are diagnostic. B00 is evaluated on both groups to establish a
baseline, but the holdout must not be used to select model parameters.
Published schedules are parity references, not astronomical observations.

From the project root:

```sh
python3 scripts/validate_nu_jepara_dataset.py
dart run scripts/analyze_nu_jepara.dart
```

The benchmark writes CSV, JSON and a Markdown report under
`build/reference/lfnu/jepara/` by default; use `--output-dir` to select a
different non-fixture directory. Source schedule dates are assumed to be the
local occurrence dates because midnight rollover is not specified. B00 uses
the package's nearest-minute presentation; mixed and all-round-up are separate
diagnostics, not asserted to be NU's internal rounding algorithm.
