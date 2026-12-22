# Public API Specification

Ikhtisar API publik; rincian lengkap dan perilaku terkini ada pada
[referensi API](11-api-reference.md). Tidak ada klaim hasil identik dengan
package lain.

## Exports Publik

- `SunnahTimes`
- `Coordinates`
- `CalculationMethod`
- `CalculationParameters`
- `Madhab`
- `Prayer`
- `PrayerTimes`
- `PrayerEventResult`, `PrayerFallbackPolicy`, `PrayerTimeRounding`
- `NextPrayerOptions`, `NextPrayerDetails`, `ImsakPolicy`
- `CivilDayWindow`, `CivilDayWindowProvider`, `SolarObserverModel`
- `RamadanCalendar`
- `Qibla`
- `HighLatitudeRule`
- `Shafaq`
- `HijriCalendar`
- `HijriMethod`
- `HijriDate`
- `HijriResultMeta`
- `HijriAdjustmentClient`
- `AdjustmentFetchResult`
- `AnchorFetchResult`
- `AdjustmentRecord`
- `HijriAnchorRecord`
- `HttpHijriAdjustmentClient`
- `RetryPolicy`
- `HijriAdjustmentCache`
- `InMemoryHijriAdjustmentCache`
- `HiveHijriAdjustmentCache`
- `HijriAnchorCache`
- `ScopedHijriAnchorCache`, `ScopedHijriAdjustmentCache`, `HijriCacheException`
- `InMemoryHijriAnchorCache`
- `HiveHijriAnchorCache`
- `JavaneseCalendar`
- `JavaneseDate`
- `Pasaran`
- `UnifiedCalendar`, `UnifiedCalendarDate`, `CalendarResolveOptions`

## Tipe Data

## `Coordinates`

- Konstruktor: `Coordinates(double latitude, double longitude, {double elevation = 0})`
- Sifat: immutable.
- Domain umum:
  - latitude `[-90, 90]`
  - longitude `[-180, 180]`

## `Prayer` enum

- Urutan nilai:
  - `imsak`
  - `fajr`
  - `dhuha`
  - `sunrise`
  - `dhuhr`
  - `asr`
  - `maghrib`
  - `isha`
  - `ishaBefore`
  - `fajrAfter`

`ishaBefore` dan `fajrAfter` adalah nilai tambahan untuk boundary lintas hari.

## `CalculationParameters`

Bidang utama:

- `method: CalculationMethod`
- `fajrAngle: double`
- `ishaAngle: double`
- `dhuhaOffsetMinutes: int` (default 20)
- `dhuhaAngle: double?`
- `ishaInterval: int?`
- `maghribAngle: double?`
- `ramadanMaghribAdjustmentMinutes: int` (default 0)
- `madhab: Madhab?`
- `shafaq: Shafaq?`
- `highLatitudeRule: HighLatitudeRule?`
- `adjustments: Map<Prayer, int>`
- `methodAdjustments: Map<Prayer, int>`

Fungsi:

- `copyWith(...)`
- `nightPortions() -> Map<Prayer, double>`

## `PrayerTimes`

Konstruktor:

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

Properti hasil:

- `fajr`, `sunrise`, `dhuhr`, `asr`, `maghrib`, `isha`
- `imsak`, `dhuha`
- `ishaBefore`, `fajrAfter`

Fungsi:

- `Prayer currentPrayer({required DateTime date, DateTime? locationDate})`
- `Prayer nextPrayer({DateTime? date, DateTime? locationDate, NextPrayerOptions options})`
- `NextPrayerDetails nextPrayerDetails({required DateTime at, required DateTime locationDate, NextPrayerOptions options})`
- `DateTime timeForPrayer(Prayer prayer)`
- `DateTime effectiveTimeForPrayer(Prayer prayer)`
- `PrayerEventResult eventForPrayer(Prayer prayer)`

`PrayerEventResult` carries a nullable time and `PrayerEventSource`:
`astronomical`, `calculationInterval`, `derivedOffset`, `highLatitudeFallback`, or
`unavailable`. A non-null convenience getter or `timeForPrayer` throws
`StateError` when that event is unavailable. `nextPrayerDetails` omits
unavailable solar events. Use `eventForPrayer` when a caller must distinguish
a geometric solar event from a high-latitude fallback.
`fajrAfter` uses the next day's Fajr calculation and adjustments; `ishaBefore`
uses the previous day's Isha calculation and adjustments. Imsak and Dhuha
apply their own adjustments after their base event and offset.

Kandidat next event mencakup Fajr, sunrise, Dhuha, Dhuhr, Asr, Maghrib dan
Isha; Imsak disertakan selama Ramadan secara default. Ramadan memakai kalender
lokal atau resolver yang diberikan saat membangun jadwal.
`NextPrayerOptions.skip` melewati event pilihan dan `ImsakPolicy.always`
mengembalikan perilaku Imsak setiap hari. Gunakan `nextPrayerDetails` untuk waktu occurrence
yang tepat dan metadata `isNextDay`; enum hasil `nextPrayer` saja tidak membawa
tanggal occurrence.
Untuk `currentPrayer` atau enum-only `nextPrayer`, isi `locationDate` ketika
tanggal kalender lokasi berbeda dari tanggal pada instant yang diberikan.
Karena itu, pasangan `nextPrayer()` dan `timeForPrayer()` tidak dapat
menentukan waktu occurrence hari berikutnya (misalnya Imsak besok); gunakan
`nextPrayerDetails()` untuk menampilkan waktu event tersebut.

## `SunnahTimes`

Konstruktor:

```dart
SunnahTimes(PrayerTimes prayerTimes, {bool precision = true})
```

Properti:

- `middleOfTheNight`
- `lastThirdOfTheNight`

## `Qibla`

Fungsi:

```dart
static double qibla(Coordinates coordinates)
```

Output derajat dari utara (0-360).

## Kontrak Behavior

- Semua waktu pada `PrayerTimes` disimpan sebagai `DateTime` UTC.
- `timeForPrayer` harus selalu mengembalikan field yang sesuai enum.
- `currentPrayer` untuk waktu sebelum `fajr` harus mengembalikan `ishaBefore`.
- Setelah `isha`, `nextPrayer` memilih Imsak pada Ramadan atau Fajr berikutnya
  di luar Ramadan, kecuali kebijakan/skip mengubah kandidat.

## Kontrak API Hijri

- `HijriCalendar()` wajib tersedia untuk mode offline (`calculatedLocal`/`ummAlQura`).
- `HijriCalendar.withOfficial(...)` wajib menerima:
  - `adjustmentClient`
  - optional `cache`
  - optional `anchorCache`
  - `authority`, `regionScope`, `cacheTtl`, `allowLegacyAdjustments`, dan `cacheNamespace`
- `fromGregorianOfficial(DateTime)` wajib tersedia untuk konversi tanggal tunggal official.
- `fromGregorianOfficialRange({from, to})` wajib tersedia untuk konversi rentang tanggal official.
- Refresh eksplisit tersedia melalui `refreshGregorianOfficial` dan
  `refreshGregorianOfficialRange`; `freshCachedOfficialRange` hanya membaca cache fresh.
- `fromGregorianOfficialRange` harus mendukung alur prefetch range lalu resolusi harian tanpa loop remote per tanggal (selama cache range valid).

## Kontrak Client & Cache Hijri

- `HijriAdjustmentClient` wajib memiliki:
  - `fetchByDate`, `fetchLatest`, `fetchRange`
  - `fetchAnchorsByDate`, `fetchLatestAnchors`, `fetchAnchorsRange`
- Implementasi default `fetchRange` dan `fetchAnchorsRange` boleh fallback ke versi per-date, tetapi implementasi HTTP production sebaiknya override dengan query range sebenarnya.
- `HijriAdjustmentCache` dan `HijriAnchorCache` menyediakan `get(DateTime)` dan
  `Future<void> put(DateTime, Entry)`. Anchor cache untuk provider official
  juga harus mengimplementasikan `ScopedHijriAnchorCache`.
- Implementasi in-memory dan persistent (Hive) harus menjaga format data kompatibel terhadap:
  - `etag`
  - `cachedAt`
  - `ttl`
  - daftar record yang dibutuhkan resolver/provider

## Kontrak API Pasaran Jawa

- `JavaneseCalendar` wajib tersedia sebagai API tambahan (additive).
- `fromGregorian(DateTime)` mengembalikan `JavaneseDate` berisi:
  - `pasaran`
  - `weton`
- `fromGregorianRange({from, to})` mengembalikan rentang inklusif.
- Penambahan API Pasaran Jawa tidak boleh mengubah behavior API existing (prayer/hijri).

## Kontrak Backward Compatibility

Kandidat belum dirilis dan memiliki perubahan perilaku serta kontrak cache
dibanding versi sebelumnya. Lihat [CHANGELOG](../CHANGELOG.md) dan
[panduan migrasi cache](24-hijri-cache-migration.md) sebelum melakukan upgrade.
