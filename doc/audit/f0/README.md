# F0 — Prayer engine baseline

Status: baseline reproduced for the scope below. Live backend smoke tests are
not part of the prayer-engine baseline and remain skipped without credentials.
No engine source or historical fixture was changed.

## Identity and environment

- Audit commit, local HEAD and local `v2.0.0` tag: `0b1c0e0ee697190a2f09a37554928fb0ed2b148b`.
- Pub.dev archive `islamic_utility` 2.0.0: SHA-256
  `abd5720163779a3b1ea7cc5b4c2a68571bba3b0148a00dfd5dc4a38071fd9768`,
  matching the hash returned by pub.dev. All 195 archive files match the Git
  tag byte-for-byte. Four Git files are absent from the package: `.codex`,
  `.gitignore`, `.pubignore` and `MCP_PROJECT_GUIDE.md`. See
  `published-package-comparison.json` and `compare_published_package.py`.
- Dart SDK 3.14.2 stable, Windows x64. The Flutter `dart.bat` wrapper did not
  respond in the sandbox; the SDK's `dart.exe` worked directly.
- Dependency resolution is recorded in `pubspec.lock.baseline`. The library's
  ordinary `pubspec.lock` is ignored, so future reproduction should use this
  snapshot with an isolated cache and `dart pub get --enforce-lockfile`.
- `fixture-sha256.txt` records the tracked reference fixtures at baseline.
  Git commit and this manifest pin the files; no fixture was overwritten.

## Checks

| Check | Result | Evidence |
|---|---|---|
| `dart test --reporter expanded` | 109 passed; 2 live API tests skipped | `test.log` |
| `dart analyze .` | no issues | `analyze.log` |
| `dart format --output=none --set-exit-if-changed lib test scripts` | 69 files, no changes | `format.log` |
| `dart doc --output .dart_tool/f0-doc` | 0 warnings, 0 errors | `doc.log` |
| `dart pub publish --dry-run` | 0 warnings, no publication | `publish-dry-run.log` |
| `git diff --check` | passed | run against working tree |

The dry-run initially revealed that `.pubignore` takes precedence over
`.gitignore`: the private audit proposal would have been packaged. The
proposal and this working evidence directory were added to `.pubignore` before
the successful dry-run. These packaging changes do not alter engine behavior.

## Comparisons

- JPL DE421: `jpl-baseline.json` and `jpl-baseline.md` reproduce the historical
  report's aggregate metrics. They are based on the existing 32 location/date
  fixture, not a newly generated ephemeris or a global accuracy guarantee.
  The historical `jpl-de421-updated.json` differs in two record fields:
  Tromso on 2026-06-21 sunrise and sunset were `unavailable` in that old
  report, while the current engine supplies `highLatitudeFallback` times. This
  explains the JSON difference; the reported aggregate metrics are identical.
- Kemenag: `kemenag-baseline.json` and `.md` reproduce the existing phase 5
  metrics over 188,705 location-days. This is parity with published schedules,
  not an independent astronomical accuracy measurement. The existing script
  compares clock values without full date-aware matching (AUD-009).
- LFNU Bangsri: isolated output is under `lfnu-run/`; mixed rounding produces
  35 mismatches in 2,920 events, and round-up produces 216. The script ran in
  that separate working directory so historical fixture files were not replaced.
  These are one-location, one-year publication parity figures.

## Performance reference

`benchmark.dart` warms up with 1,000 schedules, then measures three batches
of 10,000 Indonesian-preset schedules for Jakarta in 2026, with second precision.
On this run the elapsed times were 1,634.191, 1,397.704 and 1,359.016 ms;
process peak RSS was 448,729,088 bytes. See `benchmark.log`. This is a
single-machine, process-wide measurement, taken while other checks ran; it is
not a performance budget or per-schedule memory measurement.

## Reproduction notes and remaining limitations

Use the checked-in benchmark and analysis scripts with the pinned lockfile.
The LFNU analyzer writes fixed relative paths: run it in an isolated working
directory containing a copy of the LFNU input, with `--packages` pointing to
the package configuration. Run `analyze_lfnu_roundup_comparison.py` there for
both policies. The JPL analyzer accepts explicit output paths; the Kemenag
analyzer accepts `--json-output` and `--output`.

The live tests in `test/official_hijri_api_smoke_test.dart` require `IUK_API_KEY`
and optionally `IUK_API_BASE_URL`. They were not run; the backend concerns the
separate official Hijri integration. F0 does not validate audit findings or
resolve the outstanding policy and oracle questions, and the checks above must
not be interpreted as F1 completion.
