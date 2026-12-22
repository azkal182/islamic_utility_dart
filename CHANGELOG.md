# Changelog

## 3.1.0

- Tambahkan `boundary: PrayerTimeBoundary.display` pada `PrayerTimes` untuk
  menyelaraskan `currentPrayer`, `nextPrayer` dan `nextPrayerDetails` dengan
  waktu tampilan. Default `PrayerTimeBoundary.effective` mempertahankan
  perilaku 3.0.1. Saat memilih display, batas dapat bergeser; hitung ulang
  alarm dan countdown. `SunnahTimes` tetap menggunakan waktu efektif.

## 3.0.1

- Memperbaiki keterangan status publikasi 3.0.0 pada dokumentasi. Tidak ada
  perubahan kode atau perilaku package.

## 3.0.0

Versi stabil 3.0.0 telah diterbitkan;
validasi global, CI jarak jauh, integrasi aplikasi dan optimasi lanjutan masih
terbuka. Angka perbandingan jadwal bukan jaminan kecocokan di seluruh dunia.

### Perubahan yang perlu diperhatikan saat migrasi dari 2.0.0

- `PrayerTimes` memilih model observer topocentric sebagai default. Posisi
  Matahari menggunakan model VSOP87D ringkas dengan perkiraan ΔT; hasil waktu,
  menit tampilan dan ketersediaan dekat kondisi polar dapat berubah.
  `SolarObserverModel.geocentricLegacy` menyediakan model geosentris historis,
  tetapi tidak mereproduksi model topocentric F4.
- Preset `CalculationMethod.lfnu` otomatis memakai konfigurasi yang dikalibrasi
  pada dataset NU: Asar berdasarkan deklinasi 00 UTC tanggal matahari, koreksi
  efektif detik tertentu, serta pembulatan terbit ke menit terdekat dan event
  lain ke atas. Ini bukan klaim implementasi resmi NU; jadwal, batas current/
  next, serta alarm tersimpan dapat berubah dan perlu dihitung ulang.
- `precision: true` menampilkan waktu efektif tanpa pembulatan; current/next
  dan Sunnah times memakai waktu efektif, bukan waktu tampilan.
  `precision: false` menggunakan pembulatan LFNU di atas; preset lain tetap memakai menit
  terdekat kecuali aplikasi mengatur `displayRounding`.
- Imsak tetap dihitung setiap hari, tetapi hanya menjadi kandidat `nextPrayer`
  selama Ramadan secara default. Gunakan `ImsakPolicy.always` jika aplikasi
  membutuhkan perilaku sebelumnya.
- Ramadan default diperkirakan dari kalender Hijriah lokal. Callback
  `isRamadanOn` dapat menggantinya. `PrayerTimes.withOfficialHijri` dan
  `RamadanCalendar` menyediakan snapshot backend/cache opsional dengan fallback
  lokal; jadwal harus dibangun ulang setelah data resmi diperbarui.
- Konfigurasi yang tidak valid dan beberapa hasil tidak tersedia kini dapat
  menghasilkan `ArgumentError` atau `StateError`; periksa `eventForPrayer`
  dan kebijakan `PrayerFallbackPolicy` saat mengintegrasikan kondisi ekstrem.
- Untuk tanggal sipil global atau transisi zona waktu, gunakan
  `civilDayWindow` dan `locationDate` sesuai kontrak zona lokasi.

### Validasi dan keterbatasan

- Menambahkan pengujian kalender sipil, referensi JPL, kondisi polar/grazing,
  integritas fixture, serta perbandingan dataset NU lintas sepuluh lokasi.
  Dengan input minimum, preset LFNU memiliki 328 perbedaan dari 35.824 waktu
  pada dataset tersebut; maksimum selisih tampilan satu menit pada sampel.
- Kalender lokal bersifat perkiraan; tanggal Ramadan resmi dan definisi internal
  NU tidak ditentukan oleh dataset. Validasi global menyeluruh dan hasil CI
  jarak jauh masih terbuka dan perlu dicatat sebelum publikasi.

### Cache Hijriah official

- Anchor terbaru menggantikan snapshot rentang sebelumnya sehingga revisi awal
  bulan tidak menyisakan anchor lama yang dapat terbaca sebagai resmi.
- Cache, TTL dan ETag diisolasi menurut sumber backend, authority dan wilayah.
  Format anchor lama tidak dibaca otomatis; saat offline setelah upgrade,
  fallback lokal provisional dapat digunakan sampai data baru diambil.
- Penyimpanan cache kini memakai `Future<void>` dan dapat ditunggu. Implementasi
  cache kustom harus diperbarui dan cache anchor kustom harus mendukung
  `ScopedHijriAnchorCache`. Kegagalan penulisan pada refresh anchor eksplisit
  dilaporkan melalui `HijriCacheException`.
- Lookup tanggal dalam bulan yang sama menggunakan satu refresh bersama untuk
  instance yang berbagi objek cache dan namespace. Snapshot Ramadan memakai
  cache lengkap yang masih fresh sebelum menghubungi backend. Metadata
  `cacheIsStale` dan `cacheUpdatedAt` membantu UI membedakan usia cache dari
  status provisional Hijriah.
- Setiap namespace menyimpan satu snapshot rentang terkini; permintaan di luar
  rentang memerlukan refresh atau fallback. Tampilan dan alarm tetap perlu
  dibangun ulang setelah data berubah. Flutter web dan backend produksi masih
  perlu pengujian terpisah.
- Referensi API, FAQ, panduan MCP dan integrasi Flutter diselaraskan dengan
  cache-first, refresh eksplisit dan metadata kesegaran; panduan kalender juga
  menjelaskan rentang Gregorian yang melintasi bulan Hijriah.
- Arsip pub.dev tidak lagi menyertakan tes, skrip audit atau dataset referensi;
  file tersebut tetap tersedia di repositori untuk reproduksi dan validasi.

## 2.0.0

Catatan historis di bawah merekam versi 2.0.0; beberapa perilakunya telah
digantikan oleh bagian 3.0.0 di atas.

This release includes the changes accumulated since the `v1.6.0` tag. It has
source compatibility changes; see `RELEASE_NOTES_v2.0.0.md` before upgrading.

- Added a NOAA-derived, separate astronomical reference dataset and recorded
  the current engine baseline, coverage, assumptions, and event tolerances.
- Added `PrayerTimes.eventForPrayer(...)` and `PrayerEventResult` so callers can
  distinguish astronomical events, method intervals, high-latitude fallbacks,
  and unavailable events. Unavailable events are excluded from
  `nextPrayerDetails`; reading their non-null convenience getter throws
  `StateError`.
- Added a midpoint transit-to-sunset fallback when Asr's solar altitude is
  unreachable but sunset is available.
- Aligned `fajrAfter`/`ishaBefore` with the adjacent day's Fajr/Isha values and
  applied configured Imsak and Dhuha adjustments.
- Replaced the single-step solar-altitude correction with a bracketed solver;
  transit declination now drives event-availability and Asr-altitude checks.
- Official Hijri lookups now return cached anchors immediately, including stale
  entries, and refresh them in the background. When no usable cache exists,
  lookups return a local provisional result while refresh proceeds.
- Added explicit refresh APIs for a Gregorian date and date range so clients can
  request refreshed official data and update their UI with the returned value.
- Official range lookups use a complete cached range when available. When the
  range is incomplete, they return one consistent local provisional range
  instead of mixing cached official and local dates.
- Batched single-date refreshes now cache a window of neighboring anchors for
  reuse by nearby lookups. Anchor records merge by authority and region, keeping
  the newest revision and publication timestamp.
- ETags are scoped to the authority, region, and exact query range. HTTP timeout
  handling now aborts the timed-out request before retrying.
- Added `PrayerTimes.nextPrayerDetails(...)`, which returns the upcoming event,
  UTC time, and whether it falls on the next local calendar day. Existing
  `currentPrayer` and `nextPrayer` calls advance after the following Fajr.
- Added an optional `locationDate` to `currentPrayer` and `nextPrayer` so an
  instant can be classified against the target location's civil date when it
  differs from its UTC date. Added exact-boundary and local-midnight regression
  tests.
- High-latitude schedules now use the configured fallback when the selected
  Fajr or Isha twilight angle is unreachable, instead of generating a false
  event near solar transit. Added a 15-method × 7-location × 4-season
  regression matrix and documented its reference-data limits.
- Next-event candidates now include Imsak by default and Dhuha. Added skip
  options plus `ImsakPolicy` (`always`, `ramadanOnly`, `never`) with a
  caller-supplied Ramadan-date callback. Existing integrations that relied on
  the former candidate sequence can configure skipped events.
- Corrected high-latitude fallback durations so Fajr and Isha boundary values
  use the night interval they belong to.
- Use `nextPrayerDetails` for the actual occurrence time and local-day marker;
  the legacy enum plus `timeForPrayer` cannot represent a next-day occurrence.
- Added regression coverage and updated API, integration, and example
  documentation for cache-first and offline behavior.
- Completed the official Kemenag comparison-only validation and documented
  that its schedules never feed prayer-time calculations or corrections.
- Added the 365-day LFNU Bangsri 2026 reference test, including the documented
  Terbit-nearest/other-events-round-up comparison, with dataset source and
  rounding limitations documented.
- Completed the prayer-engine accuracy plan's regression and documentation
  gate for method presets, high-latitude fallbacks, adjacent-day boundaries,
  adjustments, elevation, and output precision.

## 1.5.1

- Official Hijri ranges now continue several future months from the last
  available anchor using an anchored local fallback instead of failing only
  because a future anchor is missing.
- Added `HijriResultMeta.validationStatus` with `official`,
  `inferred_validated`, and `provisional` states.
- Reconciled provisional results when a later anchor moves by `+1` or `-1`
  day, preventing duplicate or skipped Hijri day 1 values.
- Range prefetch now uses conditional ETag requests to detect new anchor
  revisions before the previous cache TTL expires.

## 1.5.0

- Added support for the official anchor API `predecessor` field. The HTTP
  client now includes the preceding active anchor in the resolver dataset while
  preserving compatibility with responses that only contain `records`.
- Improved official range safety: ranges are validated for daily continuity and
  reject duplicate or skipped Hijri dates instead of returning an unsafe
  result.
- Official range prefetch now looks back up to 35 days for the preceding
  month-boundary anchor.
- Documented provisional local fallback, `StateError` handling, anchor
  requirements, cache behavior, and UTC timestamp expectations.

## 1.4.1

- Fixed anchor cache key strategy: switched from per-day to per Gregorian
  year-month (`YYYY-MM`), since anchor records represent month-boundary data
  valid for the entire month. The old per-day key caused a cache miss on
  every new day even when the anchor for that month had already been fetched.
- Fixed `fetchLatestAnchors` result not being saved to `anchorCache` in
  `_resolveFromAnchor`: subsequent single-date queries for other days in the
  same month now hit the cache instead of triggering a double HTTP call cycle.
- Fixed stale ETag passed to `fetchLatestAnchors` in `_resolveFromAnchor`:
  now uses `remote.etag` (from `fetchAnchorsByDate`) instead of the outdated
  `cachedAnchor?.etag`, enabling correct `304 Not Modified` handling.
- Fixed `fetchAnchorsByDate` response with empty records being stored in cache:
  empty records are no longer cached, preventing a stale cache entry that would
  block the `fetchLatestAnchors` fallback from persisting its result.
- Fixed cache key UTC normalization across all four cache implementations
  (`InMemoryHijriAdjustmentCache`, `HiveHijriAdjustmentCache`,
  `InMemoryHijriAnchorCache`, `HiveHijriAnchorCache`): keys are now derived
  from `date.toUtc()` to prevent cache misses for WIB (UTC+7) callers who
  pass a local `DateTime` near midnight.
- Fixed `_prefetchRange` always re-fetching regardless of cache state:
  added `_anyDayMissingAnchor` and `_anyDayMissingAdjustment` guards so the
  method skips HTTP calls entirely when all days in the requested range are
  already covered by a fresh cache entry. Also threads ETag through the range
  fetch for proper 304 conditional-request support.

## 1.4.0


- Improved official Hijri range resolution consistency:
  - range prefetch now falls back to `fetchLatestAnchors(...)` once when
    `fetchAnchorsRange(...)` returns empty records near boundary windows
  - prevents unexpected local fallback mismatch for range mode
- Kept range flow optimized (no per-day remote loop) while preserving
  anchor-based official result parity.
- Added/updated tests to lock boundary behavior:
  - range empty-anchor + latest-anchor fallback case
  - batch-only official range assertions remain enforced
- Added transition-ready unified calendar facade usage updates and examples
  alignment with official mode expectations.
- Cleaned examples and docs for release safety:
  - replaced hardcoded API keys with placeholders
  - synchronized README/API docs with current public surface.

## 1.3.0

- Added official Hijri range conversion API:
  - `HijriCalendar.fromGregorianOfficialRange({from, to})`
- Added range fetch contracts in `HijriAdjustmentClient`:
  - `fetchRange(...)`
  - `fetchAnchorsRange(...)`
- Added HTTP range fetch implementation in `HttpHijriAdjustmentClient`:
  - adjustments range endpoint
  - anchors range endpoint
- Optimized official range flow to avoid per-day remote fetch loops after range prefetch.
- Added persistent cache implementations using Hive:
  - `HiveHijriAdjustmentCache`
  - `HiveHijriAnchorCache`
- Added support for injecting `anchorCache` in `HijriCalendar.withOfficial(...)`.
- Added Javanese calendar module:
  - `JavaneseCalendar`
  - `Pasaran` (`Legi`, `Pahing`, `Pon`, `Wage`, `Kliwon`)
  - `JavaneseDate` (`pasaran`, `weton`)
- Added transition-friendly unified facade:
  - `UnifiedCalendar`
  - `CalendarResolveOptions`
  - `UnifiedCalendarDate`
- Added examples:
  - `example/hijri_official_range_hive_example.dart`
  - `example/hijri_official_range_hive_flutter_example.dart`
  - `example/javanese_pasaran_example.dart`
  - `example/unified_calendar_example.dart`
- Expanded and synchronized documentation:
  - `README.md`
  - `doc/01-public-api-spec.md`
  - `doc/11-api-reference.md`
  - `doc/13-hijri-integration-guide.md`
- Added and updated tests for:
  - HTTP range request behavior
  - official provider range prefetch behavior
  - no per-day anchor remote calls in range mode

## 1.2.0

- Added Hijri calendar foundation module (`calendar_hijri`) with modular structure.
- Added `HijriCalendar` public facade API.
- Added `HijriMethod` options:
  - `calculatedLocal`
  - `ummAlQura`
  - `kemenagRiOfficial` (via official adjustment flow)
- Added Umm al-Qura provider implementation and dataset organization.
- Added local civil Hijri provider implementation.
- Added mock-first official adjustment flow:
  - adjustment client contract
  - in-memory cache contract
  - fallback chain: remote -> cache -> local
- Added Hijri examples:
  - `example/hijri_methods_example.dart`
  - `example/hijri_official_mock_example.dart`
- Added Hijri docs:
  - `doc/13-hijri-integration-guide.md`
  - FAQ updates in `doc/12-faq-troubleshooting.md`

## 1.1.0

- Refactored astronomical engine to a Meeus-based pipeline with higher precision and 3-day interpolation.
- Added `imsak` and `dhuha` prayer outputs.
- Added configurable `dhuhaOffsetMinutes` in `CalculationParameters`.
- Expanded runnable examples, including Bangsri Jepara coordinates.
- Added bilingual documentation:
  - Updated `README.md` (Indonesia + English)
  - Added `docs/11-api-reference.md` (bilingual API reference)
  - Added `docs/12-faq-troubleshooting.md` (bilingual FAQ/troubleshooting)

## 1.0.0

- Initial version.
