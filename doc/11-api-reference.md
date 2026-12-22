# API Reference (Bilingual: Indonesia + English)

ID: Dokumen ini menjelaskan API publik `islamic_utility` untuk integrasi aplikasi.
EN: This document describes the public `islamic_utility` API for app integration.

## Import

```dart
import 'package:islamic_utility/islamic_utility.dart';
```

## 1) Prayer API

### Public Types

- `Coordinates`
- `CalculationMethod`
- `CalculationParameters`
- `Madhab`
- `HighLatitudeRule`
- `Shafaq`
- `Prayer`
- `PrayerTimes`
- `SunnahTimes`
- `Qibla`

### Coordinates

```dart
const Coordinates(double latitude, double longitude, {double elevation = 0})
```

- `latitude`: `-90..90`
- `longitude`: `-180..180`
- `elevation`: meters above mean sea level; defaults to `0`

### CalculationMethod

Enum:
- `muslimWorldLeague`, `egyptian`, `indonesian`, `karachi`, `ummAlQura`
- `qatar`, `dubai`, `kuwait`, `moonsightingCommittee`, `singapore`
- `turkiye`, `tehran`, `northAmerica`, `morocco`, `other`
- `lfnu`

Property:

```dart
CalculationParameters get parameters
```

### CalculationParameters

```dart
CalculationParameters(
  CalculationMethod method,
  double fajrAngle,
  double ishaAngle, {
  int dhuhaOffsetMinutes = 20,
  double? dhuhaAngle,
  int? ishaInterval,
  double? maghribAngle,
  int ramadanMaghribAdjustmentMinutes = 0,
  Madhab? madhab,
  Shafaq? shafaq,
  HighLatitudeRule? highLatitudeRule,
  Map<Prayer, int>? adjustments,
  Map<Prayer, int>? methodAdjustments,
})
```

Functions:

```dart
CalculationParameters copyWith({ ... })
Map<Prayer, double> nightPortions()
```

### Prayer enum

- `imsak`, `fajr`, `dhuha`, `sunrise`, `dhuhr`, `asr`, `maghrib`, `isha`, `ishaBefore`, `fajrAfter`

### PrayerTimes

For official Hijri cache configuration and migration, including cache source,
staleness, offline behavior and custom implementations, see
[Hijri cache migration](24-hijri-cache-migration.md).

```dart
PrayerTimes({
  required DateTime date,
  required Coordinates coordinates,
  required CalculationParameters calculationParameters,
  bool precision = false,
  bool Function(DateTime date)? isRamadanOn,
  RamadanCalendar? ramadanCalendar,
  CivilDayWindowProvider? civilDayWindow,
  PrayerTimeRoundingPolicy? displayRounding,
  PrayerTimeBoundary boundary = PrayerTimeBoundary.effective,
  PrayerFallbackPolicy fallbackPolicy = PrayerFallbackPolicy.legacyEstimate,
  SolarObserverModel observerModel = SolarObserverModel.topocentric,
})
```

`Coordinates(latitude, longitude, {elevation = 0})` accepts elevation in
meters. It adjusts sunrise/sunset horizon altitude; zero preserves the
sea-level convention. `CalculationMethod.lfnu` uses Fajr −20°, Isha −18°,
Dhuha +4.5°, Shafi Asr, Dhuhr +1 minute, Imsak 10 minutes before Fajr, and
one-minute Maghrib ihtiyath when Ramadan applies. Without a callback, LFNU
uses the package's calculated local Hijri calendar as an estimate; an explicit
`isRamadanOn` overrides it. The same default resolver also controls the
Ramadan-only next-Imsak policy for other presets.

`precision: true` displays the computed time with fractional seconds;
`precision: false` displays the nearest minute except LFNU, which uses nearest
for sunrise and round-up for other events. `displayRounding` can override
this per event with exact, nearest-minute or round-up. Raw astronomical,
effective method-adjusted, and display times are distinct. Current/next use
effective times by default; set `boundary: PrayerTimeBoundary.display` to use
display times. Sunnah calculations use effective times.
Rounding to nearest can place the displayed boundary before the effective
time; select an appropriate rounding policy for the application's needs.
Fractional resolution is not a claim of astronomical accuracy.

LFNU also applies empirically selected effective-time corrections and uses
solar-date UTC-midnight declination for Asr. These are schedule-fitting
choices, not verified NU internals; see [calculation parameters](04-calculation-parameters.md)
for their limitations and migration impact.

Outputs (UTC):
- `imsak`, `fajr`, `dhuha`, `sunrise`, `dhuhr`, `asr`, `maghrib`, `isha`, `ishaBefore`, `fajrAfter`

Functions:

```dart
Prayer currentPrayer({required DateTime date, DateTime? locationDate})
Prayer nextPrayer({DateTime? date, DateTime? locationDate, NextPrayerOptions options})
NextPrayerDetails nextPrayerDetails({
  required DateTime at,
  required DateTime locationDate,
  NextPrayerOptions options,
})
DateTime timeForPrayer(Prayer prayer)
DateTime effectiveTimeForPrayer(Prayer prayer)
PrayerEventResult eventForPrayer(Prayer prayer)
```

By default, Imsak is included as a next event only in Ramadan. Fajr, sunrise,
Dhuha, Dhuhr, Asr, Maghrib and Isha remain candidates. `ImsakPolicy.always`
restores the former every-day behavior; `ImsakPolicy.never` omits it. Use
`NextPrayerOptions.skip` to omit other events. The Imsak getter itself is
available every day and remains ten minutes before effective Fajr.

`eventForPrayer` reports the event time and its `PrayerEventSource`:
`astronomical`, `calculationInterval`, `derivedOffset`,
`highLatitudeFallback`, or `unavailable`. The result also exposes raw,
effective and display times, fallback reason and event/solar dependencies.
In the legacy fallback policy, missing horizon crossings
normally use marked high-latitude estimates: sunrise/sunset use six hours
around transit, and unavailable
Asr uses the midpoint between transit and sunset. These estimates are labeled
`highLatitudeFallback` and are included by `nextPrayerDetails`. Fajr and Isha
whose twilight angles cannot be reached use the configured high-latitude rule
and are labeled `highLatitudeFallback`. The `unavailable` fallback policy
suppresses fallback-dependent events; an incoherent polar fallback may also
be unavailable under the legacy policy. A raw crossing can still exist when
a strict policy suppresses its effective time.
`fajrAfter` uses the next day's Fajr calculation and Fajr adjustments;
`ishaBefore` uses the previous day's Isha calculation and Isha adjustments.
Imsak and Dhuha apply their own adjustment entries after their base event and
offset.

The schedule's Ramadan resolver is used by default, including for adjacent
owner dates. An optional `NextPrayerOptions.isRamadanOn` overrides it for
next-event selection. Prefer the same `PrayerTimes.isRamadanOn` resolver for
both Imsak and Maghrib so their Ramadan decisions stay consistent.

By default `PrayerTimes` uses the local calculated Hijri calendar, with no
backend request. `isRamadanOn: (date) => ...` overrides it manually. For an
optional official backend, pass a reusable `HijriCalendar.withOfficial(...)`
to `await PrayerTimes.withOfficialHijri(...)`. The resulting immutable
`ramadanCalendar` holds official/cache results or provisional local fallback;
inspect `times.ramadanCalendar!.hijriFor(date).meta` for the source and
provisional status. This factory prepares dates ±10 days around the schedule;
outside that range it uses local fallback. For a wider range, prepare
`RamadanCalendar.prepare(from: ..., to: ..., officialCalendar: ...)` and pass
it as `ramadanCalendar` to `PrayerTimes`. Do not supply that and `isRamadanOn`
at the same time. Rebuild schedules and alarms after refreshing official data;
existing snapshots do not update themselves. Backend results are Kemenag data
under the configured authority, not automatically an NU determination.

`PrayerTimes.withOfficialHijri` accepts the same schedule parameters as the
constructor except `isRamadanOn` and `ramadanCalendar`, plus the optional
`HijriCalendar? officialCalendar`. Omitting it uses local fallback. Explicit
anchor-cache write failures are propagated as `HijriCacheException`.

```dart
// Supply every relevant local civil date, including adjacent days.
final ramadanDates = <DateTime>{/* dates supplied by the application */};
final manual = PrayerTimes(
  date: DateTime.utc(2027, 3, 15),
  coordinates: const Coordinates(-6.58879, 110.674333, elevation: 26),
  calculationParameters: CalculationMethod.lfnu.parameters,
  isRamadanOn: (date) => ramadanDates.contains(date),
);

// Optional: configure this client once with application-provided values.
final client = HttpHijriAdjustmentClient(baseUrl: backendUrl, apiKey: apiKey);
final hijri = HijriCalendar.withOfficial(adjustmentClient: client);
final withBackend = await PrayerTimes.withOfficialHijri(
  date: DateTime.utc(2027, 3, 15),
  coordinates: const Coordinates(-6.58879, 110.674333, elevation: 26),
  calculationParameters: CalculationMethod.lfnu.parameters,
  officialCalendar: hijri,
);
final source = withBackend.ramadanCalendar!
    .hijriFor(DateTime.utc(2027, 3, 15)).meta.source;
```

`backendUrl` and `apiKey` in the example come from the application; they are
not built into this package. For global dates, provide the correct
`civilDayWindow` from the application's IANA timezone data.

`nextPrayerDetails` returns the next event's `prayer`, UTC `time`, and
`isNextDay`, and `ownerDate`. Its time follows the configured boundary policy.
Pass `locationDate` with the target location's calendar date for
the instant in `at` (for example, a date from the app's timezone package). Use
this API when the actual next occurrence time matters; `nextPrayer` returns
only the prayer enum. Pairing that enum with `timeForPrayer` cannot distinguish
a next-day occurrence from the same event on the schedule object's date (for
example, tomorrow's Imsak); use `nextPrayerDetails` to display its actual time.
For `currentPrayer` and the enum-only `nextPrayer`, pass `locationDate` when
the instant's UTC date differs from the target location's calendar date.

### SunnahTimes

```dart
SunnahTimes(PrayerTimes prayerTimes, {bool precision = true})
```

Outputs:
- `middleOfTheNight`
- `lastThirdOfTheNight`
- `usesFallback`
- `maghribDependency`, `fajrAfterDependency` (event provenance)

The night interval uses effective Maghrib and the following effective Fajr.
Unavailable or nonpositive dependencies cause `StateError`. This is a software
convention pending expert review, not a universal fiqh determination.

### Qibla

```dart
static double qibla(Coordinates coordinates)
```

Output:
- Degree from north (`0..360`).

## 2) Hijri API

### Public Types

- `HijriCalendar`
- `HijriMethod`
- `HijriDate`
- `HijriResultMeta`
- `HijriAdjustmentClient`
- `AdjustmentFetchResult`
- `AnchorFetchResult`
- `AdjustmentRecord`
- `HijriAnchorRecord`
- `HijriAdjustmentCache`, `InMemoryHijriAdjustmentCache`, `HiveHijriAdjustmentCache`
- `HijriAnchorCache`, `InMemoryHijriAnchorCache`, `HiveHijriAnchorCache`
- `HttpHijriAdjustmentClient`
- `RetryPolicy`
- `JavaneseCalendar`
- `JavaneseDate`
- `Pasaran`
- `UnifiedCalendar`
- `UnifiedCalendarDate`
- `CalendarResolveOptions`

### HijriMethod

Enum:
- `calculatedLocal`
- `ummAlQura`
- `kemenagRiOfficial`

### HijriDate and HijriResultMeta

```dart
class HijriDate {
  final int year;
  final int month;
  final int day;
  final HijriResultMeta meta;
}
```

```dart
class HijriResultMeta {
  final String source;
  final bool isAdjusted;
  final int adjustmentDays;
  final bool isProvisional;
  final DateTime? anchorDate;
  final DateTime? nextAnchorDate;
  final String? authority;
  final int? revision;
  final String validationStatus;
  final bool? cacheIsStale;
  final DateTime? cacheUpdatedAt;
}
```

### HijriCalendar

Constructors:

```dart
HijriCalendar()
```

```dart
HijriCalendar.withOfficial({
  required HijriAdjustmentClient adjustmentClient,
  HijriAdjustmentCache? cache,
  HijriAnchorCache? anchorCache,
  String authority = 'kemenag_ri',
  String regionScope = 'national',
  Duration cacheTtl = const Duration(hours: 24),
  bool allowLegacyAdjustments = false,
  String? cacheNamespace,
})
```

Functions:

```dart
HijriDate fromGregorian(
  DateTime date, {
  HijriMethod method = HijriMethod.calculatedLocal,
})
```

```dart
Future<HijriDate> fromGregorianOfficial(DateTime date)
```

```dart
Future<List<HijriDate>> fromGregorianOfficialRange({
  required DateTime from,
  required DateTime to,
})
```

```dart
Future<HijriDate> refreshGregorianOfficial(DateTime date)
List<HijriDate>? freshCachedOfficialRange({
  required DateTime from,
  required DateTime to,
})
Future<List<HijriDate>> refreshGregorianOfficialRange({
  required DateTime from,
  required DateTime to,
})
```

Notes:
- `fromGregorianOfficial` is cache-first and returns a stored anchor even after
  its refresh TTL expires. It refreshes stale or missing data in the background.
- If no usable anchor exists, `fromGregorianOfficial` immediately returns
  `local_fallback` with `meta.isProvisional == true` and starts a background fetch.
- `refreshGregorianOfficial` and `refreshGregorianOfficialRange` let callers
  await the refresh and replace the currently displayed value.
- An explicit anchor refresh reports cache write failures as
  `HijriCacheException`; check connectivity and storage separately.
- `freshCachedOfficialRange` returns a complete fresh cached range or `null`,
  without making a network request.
- `fromGregorianOfficialRange` returns a complete continuous cached range
  immediately. If cache coverage is incomplete or inconsistent, it returns
  one whole-range local provisional result rather than mixing sources.
- Range refresh uses a batch anchor request; per-day remote loops are avoided.
- Anchor masa depan tidak pernah digunakan untuk tanggal target.
- Jika anchor berikutnya belum tersedia, sistem tetap menghitung beberapa bulan
  ke depan dari anchor terakhir menggunakan fallback lokal yang di-anchor dan
  memberi `meta.isProvisional == true`.
- Jika hasil fallback di antara dua anchor cocok dengan anchor berikutnya,
  `meta.validationStatus` bernilai `inferred_validated`. Ini tervalidasi secara
  kontinuitas, tetapi bukan pengganti anchor resmi langsung.
- Refresh range mencari anchor pendahulu hingga 35 hari sebelum tanggal `from`.
- Refresh eksplisit melempar `StateError` bila respons official tidak mencakup
  seluruh rentang atau memiliki kontinuitas tanggal yang invalid.
- Ketiadaan anchor masa depan saja bukan `StateError`; client harus memeriksa
  `meta.isProvisional` dan `meta.validationStatus`.
- Mode adjustment lama hanya aktif jika `allowLegacyAdjustments: true`.

The anchor HTTP response may include a `predecessor` record outside the
requested `from`/`to` dates. The Dart HTTP client merges this record into the
anchor dataset used by the resolver, while older responses containing only
`records` remain supported:

```json
{
  "schema_version": "1.1.0",
  "generated_at": "2026-09-06T19:33:33.029Z",
  "predecessor": {
    "official_gregorian_date": "2026-01-20",
    "hijri_year": 1447,
    "hijri_month": 8,
    "hijri_day": 1,
    "revision": 1,
    "published_at": "2026-01-19T00:00:00Z",
    "status": "final"
  },
  "records": []
}
```

`published_at` describes the official publication/correction time and is not
used as the Gregorian-to-Hijri calculation anchor. `generated_at` describes
when the response dataset was generated. Timestamps must be timezone-aware;
the production contract uses UTC RFC3339 (`Z`).

### HijriAdjustmentClient

```dart
abstract class HijriAdjustmentClient {
  Future<AdjustmentFetchResult> fetchByDate({required DateTime date, String? etag});
  Future<AdjustmentFetchResult> fetchLatest({String? etag});
  Future<AdjustmentFetchResult> fetchRange({
    required DateTime from,
    required DateTime to,
    String? etag,
  });

  Future<AnchorFetchResult> fetchAnchorsByDate({required DateTime date, String? etag});
  Future<AnchorFetchResult> fetchLatestAnchors({String? etag});
  Future<AnchorFetchResult> fetchAnchorsRange({
    required DateTime from,
    required DateTime to,
    String? etag,
  });
}
```

Default behavior:
- `fetchLatest` default ke `fetchByDate(nowUtc)`.
- `fetchRange` default ke `fetchByDate(from)` (override untuk implementasi range aktual).
- `fetchLatestAnchors` default ke `fetchAnchorsByDate(nowUtc)`.
- `fetchAnchorsRange` default ke `fetchAnchorsByDate(from)` (override untuk implementasi range aktual).

### HttpHijriAdjustmentClient

```dart
HttpHijriAdjustmentClient({
  required String baseUrl,
  required String apiKey,
  String country = 'ID',
  String authority = 'kemenag_ri',
  String regionScope = 'national',
  RetryPolicy retryPolicy = const RetryPolicy(),
  RetryAttemptLogger? onRetryAttempt,
  HttpClient? httpClient,
})
```

Supports:
- `fetchByDate`, `fetchLatest`, `fetchRange`
- `fetchAnchorsByDate`, `fetchLatestAnchors`, `fetchAnchorsRange`
- ETag (`If-None-Match`)
- retry for `429` and `5xx`
- `Retry-After` parsing and clamp

### Cache Interfaces

```dart
abstract class HijriAdjustmentCache {
  AdjustmentCacheEntry? get(DateTime date);
  Future<void> put(DateTime date, AdjustmentCacheEntry entry);
}
```

```dart
abstract class HijriAnchorCache {
  AnchorCacheEntry? get(DateTime date);
  Future<void> put(DateTime date, AnchorCacheEntry entry);
}
```

Implementations:
- In-memory: `InMemoryHijriAdjustmentCache`, `InMemoryHijriAnchorCache`
- Persistent (Hive): `HiveHijriAdjustmentCache`, `HiveHijriAnchorCache`

Cache inputs use the supplied Gregorian calendar date components, not
`DateTime.toUtc()`. The official provider uses `ScopedHijriAnchorCache` and
stores one bounded snapshot per backend/authority/region namespace; it does
not import legacy unscoped entries automatically. Custom anchor cache implementations
must support the scoped anchor interface and await writes. The resolver still filters
out future anchors. See [cache migration](24-hijri-cache-migration.md).

Official anchor contract:

1. `official_gregorian_date` is the first day of the Hijri month.
2. For one authority and region, only one active/final anchor may exist for a
   given Hijri year and month.
3. A revision replaces the previous record; the old record is retained only
   as audit history.
4. The distance between consecutive anchors must be 29 or 30 days.
5. The API does not need a new endpoint, but a range must include the nearest
   preceding anchor when the requested range starts after a month boundary.

## 3) Integration Contract

- Prayer outputs (`PrayerTimes`) are UTC.
- Gunakan `date` eksplisit pada `currentPrayer` / `nextPrayer`.
- Timezone conversion dilakukan di presentation/UI layer.
- Untuk Hijri official production:
  1. gunakan `withOfficial(...)`
  2. gunakan persistent cache
  3. log `meta.source`, `meta.revision`, dan `meta.isProvisional`

## 4) Javanese Calendar API

### Pasaran

Enum:
- `legi`
- `pahing`
- `pon`
- `wage`
- `kliwon`

Property:
- `label` (`String`): `Legi`, `Pahing`, `Pon`, `Wage`, `Kliwon`

### JavaneseDate

```dart
class JavaneseDate {
  final Pasaran pasaran;
  final String weton;
}
```

### JavaneseCalendar

```dart
const JavaneseCalendar()
```

Functions:

```dart
JavaneseDate fromGregorian(DateTime date)
```

```dart
List<JavaneseDate> fromGregorianRange({
  required DateTime from,
  required DateTime to,
})
```

Notes:
- `fromGregorianRange` returns inclusive range.
- Existing APIs remain unchanged; Javanese calendar is additive.

## 5) Quick Checklist

1. Pilih `CalculationMethod` dan buat `PrayerTimes`.
2. Jika butuh Hijri offline, gunakan `HijriCalendar()` + `HijriMethod.calculatedLocal` / `ummAlQura`.
3. Jika butuh Hijri official, gunakan `HijriCalendar.withOfficial(...)`.
4. Untuk range conversion gunakan `fromGregorianOfficialRange(...)`.
5. Untuk Flutter production, pakai cache persistent (Hive) di app layer.

## 6) Unified Calendar API (Transition Mode)

### CalendarResolveOptions

```dart
const CalendarResolveOptions({
  bool includeHijri = false,
  bool includeJavanese = false,
  HijriMethod hijriMethod = HijriMethod.calculatedLocal,
})
```

### UnifiedCalendarDate

```dart
class UnifiedCalendarDate {
  final DateTime gregorian;
  final HijriDate? hijri;
  final JavaneseDate? javanese;
}
```

### UnifiedCalendar

Constructors:

```dart
UnifiedCalendar()
```

```dart
UnifiedCalendar.withOfficialHijri({
  required HijriAdjustmentClient adjustmentClient,
  HijriAdjustmentCache? cache,
  HijriAnchorCache? anchorCache,
  String authority = 'kemenag_ri',
  String regionScope = 'national',
  Duration cacheTtl = const Duration(hours: 24),
  String? cacheNamespace,
})
```

Functions:

```dart
Future<UnifiedCalendarDate> resolve(
  DateTime date, {
  CalendarResolveOptions options = const CalendarResolveOptions(),
})
```

```dart
Future<List<UnifiedCalendarDate>> resolveRange({
  required DateTime from,
  required DateTime to,
  CalendarResolveOptions options = const CalendarResolveOptions(),
})
```

```dart
Future<UnifiedCalendarDate> refreshOfficial(
  DateTime date, {
  bool includeJavanese = false,
})

Future<List<UnifiedCalendarDate>> refreshOfficialRange({
  required DateTime from,
  required DateTime to,
  bool includeJavanese = false,
})
```

Notes:
- Existing method signatures remain valid; official lookup is now cache-first.
- Use `refreshOfficial` / `refreshOfficialRange` when the caller must await a
  network refresh and repaint the current view with the updated values.
- Unified facade is additive for transition.
- Range + official Hijri uses a coherent cache/local result and batched
  background refresh flow.
