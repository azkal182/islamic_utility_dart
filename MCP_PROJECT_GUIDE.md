# AI Agent Client Usage Guide

This file is a context guide for an AI agent that helps a client application
use the `islamic_utility` package. It is not a guide for modifying the package
and is not a running MCP server.

## Release status and scope

- The current workspace is preparing stable version 3.0.0; these changes are
  not yet published. `pubspec.yaml` identifies version 3.0.0; the currently
  published 2.0.0 does not include these workspace changes.
- The package provides prayer schedules, Hijri and Javanese calendars, Sunnah
  times and Qibla direction. The client supplies its own UI, location and
  timezone database; this package does not determine an IANA timezone from GPS.
- LFNU schedule compatibility is empirically calibrated against the supplied
  datasets. It is not a verified copy of NU's internal method, and the
  observed minute-level results do not establish accuracy at all locations or
  dates. Global validation, client integration, and optimization remain open.
- Read [CHANGELOG.md](CHANGELOG.md), [API reference](doc/11-api-reference.md),
  [timezone contract](doc/05-timezone-and-datetime-contract.md), and
  [release preparation](doc/23-rc-preparation.md). Phase reports record historical
  experiments; they do not necessarily describe the latest defaults.

## Prayer schedule: simple LFNU usage

Select the method and provide the local civil date and coordinates. Elevation
is in metres; use a known value when available. Outputs are UTC and must be
converted by the client to the observation location's timezone.

```dart
import 'package:islamic_utility/islamic_utility.dart';

final schedule = PrayerTimes(
  date: DateTime.utc(2027, 3, 15), // label for the location's civil date
  coordinates: const Coordinates(-6.58879, 110.674333, elevation: 26),
  calculationParameters: CalculationMethod.lfnu.parameters,
);

final fajrDisplayUtc = schedule.fajr;
final fajrEffectiveUtc = schedule.effectiveTimeForPrayer(Prayer.fajr);
```

LFNU automatically uses its configured Fajr/Isha angles, Dhuha, elevation-aware
horizon, empirical Asr/second adjustments and default rounding. With
`precision: false`, sunrise uses nearest minute and other events round up;
`precision: true` displays the unrounded effective time. Other presets normally
use nearest-minute display. Explicit `displayRounding` overrides presentation.
Do not apply the LFNU adjustments a second time in the client.

`eventForPrayer` distinguishes raw, effective and display times, availability
and fallback provenance. `currentPrayer`, `nextPrayerDetails` and `SunnahTimes`
use effective times rather than display-rounded times. An unavailable event can
cause a convenience getter to throw `StateError`; inspect `eventForPrayer` when
handling high-latitude or otherwise missing events. Timestamp precision alone
is not proof of astronomical accuracy.

For locations where the civil day differs from the solar-date approximation,
especially near the Date Line or DST transitions, construct `civilDayWindow`
using the client's IANA timezone data. Pass the target location's civil date as
`locationDate` when calling `nextPrayerDetails` or when needed for current/next
lookups. Use `nextPrayerDetails` rather than pairing the enum from `nextPrayer`
with today's getter when the occurrence might belong to another day.

## Ramadan, Imsak, and optional backend

The default Ramadan resolver is the package's local calculated Hijri calendar;
it makes no backend request and is a provisional approximation, not an official
NU or Kemenag determination. For LFNU, a Ramadan date adds one minute to the
effective Maghrib time. Imsak is calculated on every date and, with default
adjustments, is ten minutes before effective Fajr. It is included as the next event only in
Ramadan by default. `ImsakPolicy.always` and `ImsakPolicy.never` are available
when the client explicitly needs different next-event behavior.

For manual dates, provide `isRamadanOn` when creating `PrayerTimes`. It receives
a UTC-midnight label whose year/month/day are the location's civil date. Supply
an answer for adjacent dates too: current/next lookup may create neighbouring
schedules. The same resolver controls LFNU Maghrib and the default Imsak
selection. An override in `NextPrayerOptions` affects next-event selection only,
so use it deliberately if Maghrib and Imsak must remain consistent.

An official backend is optional. If configured, create and reuse a
`HijriCalendar.withOfficial(...)`, then await `PrayerTimes.withOfficialHijri`.
It prepares a snapshot covering ten days before and after the selected date.
The snapshot uses official/cache results where available and provisional local
fallback otherwise. Inspect `schedule.ramadanCalendar!.hijriFor(date).meta` for
the result's source and provisional status. Outside the prepared range the
snapshot uses local fallback; prepare a wider `RamadanCalendar` when needed.
Snapshots do not update existing schedules or alarms automatically: rebuild
them when refreshed data changes. A backend claiming Kemenag authority is not
automatically an NU determination, and the actual deployed backend has not been
verified in this workspace.

Official caches are scoped by backend, authority and region. A legacy daily
cache is not imported automatically; offline users may see provisional local
fallback until refresh. Use one shared `HijriCalendar` and cache per dataset,
avoid network refresh from widget `build`, and check `meta.cacheIsStale` and
`meta.cacheUpdatedAt` separately from `isProvisional`. The cache stores only
the most recent range per namespace. For backend namespaces, custom caches,
and Flutter limitations see [cache migration](doc/24-hijri-cache-migration.md).

```dart
// apiBaseUrl and apiKey are supplied securely by the client application.
final client = HttpHijriAdjustmentClient(baseUrl: apiBaseUrl, apiKey: apiKey);
final officialCalendar = HijriCalendar.withOfficial(adjustmentClient: client);
final schedule = await PrayerTimes.withOfficialHijri(
  date: DateTime.utc(2027, 3, 15),
  coordinates: const Coordinates(-6.58879, 110.674333, elevation: 26),
  calculationParameters: CalculationMethod.lfnu.parameters,
  officialCalendar: officialCalendar,
);
final hijri = schedule.ramadanCalendar!.hijriFor(DateTime.utc(2027, 3, 15));
// Inspect hijri.meta.source, hijri.meta.isProvisional and validationStatus.
```

If official dates or a fixed source are already available, the client can
instead pass a date-aware `isRamadanOn` callback. Do not pass that callback and
`ramadanCalendar` together. Keep credentials out of source, logs and examples.

## Client responsibilities

The agent should help the client application:

- choose the correct Hijri method;
- configure the official API client safely;
- use persistent anchor cache where appropriate;
- distinguish official, provisional, and local results;
- handle `StateError` for an unsafe official range;
- avoid presenting provisional data as a final authority decision.

Do not hardcode API keys. Read them from secure client configuration or an
environment variable. Never print the key in logs.

## Which method should the client use?

```dart
// Offline deterministic calculation.
final local = HijriCalendar();

// Authority-based Indonesian official dates.
final official = HijriCalendar.withOfficial(
  adjustmentClient: HttpHijriAdjustmentClient(
    baseUrl: apiBaseUrl,
    apiKey: apiKey,
  ),
);
```

Use `calculatedLocal` when the client explicitly wants an offline calculated
calendar. Use `kemenagRiOfficial`/`withOfficial` when the client needs the
authority-based Indonesian calendar.

## Official single-date usage

```dart
final result = await official.fromGregorianOfficial(
  DateTime.utc(2026, 3, 21),
);

if (result.meta.isProvisional) {
  // Show a provisional/offline status, not a final official label.
}
```

Single-date resolution may return `local_fallback` when no usable official
anchor is available. It still returns a date, but the result is provisional.
Inspect `result.meta.source` and `result.meta.isProvisional`.

Common sources:

- `cache_anchor` / `remote_anchor`: resolved from an official anchor.
- `cache_anchor_provisional` / `remote_anchor_provisional`: official anchor
  exists but the following month boundary is not known yet.
- `anchor_local_fallback`: calculated from the last official anchor using the
  local month pattern; it remains provisional until a later anchor validates
  the gap. Never present this as final official data.

`result.meta.validationStatus` has three important values:

- `official`: resolved inside a directly anchored official segment;
- `inferred_validated`: an intermediate anchor is missing, but a later official
  anchor confirms the inferred boundaries;
- `provisional`: no later anchor has validated the extrapolation yet.

## Official range usage

```dart
try {
  final results = await official.refreshGregorianOfficialRange(
    from: DateTime.utc(2026, 2, 1),
    to: DateTime.utc(2026, 9, 7),
  );
} on StateError {
  // The anchor sequence is invalid or contains a duplicate/skip.
  // Do not use a partial result.
}
```

Range behavior:

- `fromGregorianOfficialRange` is cache-first: it returns a coherent cached
  range or a whole-range provisional local fallback while refreshing in the
  background when needed. Use `refreshGregorianOfficialRange` to await refresh.
- A range refresh looks back up to 35 days before `from` for the preceding
  month boundary; it does not issue a remote request per day.
- The API may also return a `predecessor` outside the requested range; the
  Dart HTTP client merges it into the resolver dataset.
- Future anchors are never used for earlier Gregorian dates.
- Every adjacent Gregorian day is checked for continuous Hijri progression.
- Only `Hijri day + 1` or a valid `29/30 -> 1` month boundary is accepted.
- Missing future anchors continue from the last anchor as provisional.
- Invalid anchor sequences can cause an awaited refresh to throw `StateError`;
  no unsafe partial range is returned. `RamadanCalendar.prepare` handles a
  failed refresh by trying the coherent cache or provisional local fallback;
  it propagates `HijriCacheException` on cache write failure.

## API configuration

For local client development:

```text
http://localhost:3000/api
```

For production, use the production API URL only after the application owner
explicitly approves the environment. Recommended configuration names:

```text
IUK_API_BASE_URL
IUK_API_KEY
```

The client should send and honor ETags. A `304 Not Modified` response means
the cached anchor dataset remains valid and its TTL may be refreshed.

## Anchor concepts the client must understand

- `official_gregorian_date` is the Gregorian date of Hijri day `1`.
- `hijri_day` for an anchor is always `1`.
- `published_at` is metadata about official publication/correction; it is not
  used to calculate the Hijri date.
- `generated_at` describes when the API response dataset was generated.
- `revision` identifies the active official revision.
- A month can have 29 or 30 days; clients must not assume 30.
- The client must not apply an anchor as a `+1`/`-1` adjustment.

## Version migration context

### Client behavior before v1.5.0

- Official range resolution used anchor records and cache/ETag support.
- API responses were primarily consumed through `records`.
- An incomplete range could mix local fallback and an official anchor at a
  month boundary, producing a duplicate or skipped Hijri date.
- Client guidance for provisional single-date results and range errors was
  less explicit.

### Client behavior in v1.5.0

- The HTTP client consumes the API `predecessor` field and deduplicates it with
  `records`.
- Range prefetch looks back up to 35 days for a preceding anchor.
- Range continuity is validated before results are returned.
- Missing future anchors use anchored local fallback and remain provisional.
- An explicit refresh of duplicate, skipped, or conflicting official ranges
  can throw `StateError`; ordinary range lookup is cache-first.
- Single-date `local_fallback` remains available but is explicitly
  provisional.
- Existing API responses containing only `records` remain compatible.

## Client troubleshooting

If a range throws `StateError`:

1. Check for duplicate, conflicting, or out-of-order active anchors.
2. Check the transition around the reported Gregorian date.
3. Check `meta.source`, `meta.isProvisional`, and `meta.anchorDate` in any
   single-date result.
4. Do not silently convert the failed official range to final local dates.
5. Show an invalid-data state or explicitly let the user choose offline local
   calculation.

## Client-facing references

- `README.md`: quick start and official range examples.
- `doc/11-api-reference.md`: public methods and response semantics.
- `doc/12-faq-troubleshooting.md`: fallback and error handling.
- `doc/13-hijri-integration-guide.md`: cache and client integration.
- `doc/04-calculation-parameters.md`: LFNU configuration and limitations.
- `doc/23-rc-preparation.md`: release status and outstanding verification.
- `CHANGELOG.md`: unreleased behavior changes and migration notes.
- `doc/backend/19-anchor-api-contract.md`: API response contract.
- `RELEASE_NOTES_v1.5.0.md`: client migration notes.
