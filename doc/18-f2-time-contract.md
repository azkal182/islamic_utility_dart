# Kontrak waktu dan fallback F2

Dokumen ini mencatat kontrak perangkat lunak F2 dan pembaruan setelahnya.
Kandidat terkini belum dirilis; hasilnya bukan penetapan metodologi atau fikih.

Angka perbandingan F2 merupakan baseline historis. Model observer default
berubah pada F4; lihat [eksperimen dan migrasi F4](20-f4-experiments.md).

## Tiga nilai waktu

`PrayerTimes.eventForPrayer(prayer)` menyediakan:

- `rawAstronomicalTime`: crossing matahari atau transit yang dihitung sebelum
  aturan metode dan adjustment, jika memang ada. Event turunan seperti Imsak
  dan Isya interval tidak memiliki crossing tersendiri dan bernilai null.
- `effectiveTime`: waktu jadwal setelah aturan metode dan adjustment, sebelum
  pembulatan tampilan. Nilai ini bisa berasal dari estimasi dan dapat null jika
  event tidak tersedia atau kebijakan menolak fallback.
- `displayTime` (alias kompatibilitas `time`): waktu efektif yang dibulatkan
  menurut kebijakan tampilan. Getter seperti `fajr` dan `timeForPrayer` juga
  mengembalikan nilai tampilan.

`currentPrayer`, `nextPrayer`, dan `nextPrayerDetails.time` memakai waktu
efektif. Gunakan waktu efektif untuk countdown atau notifikasi, bukan waktu
yang sudah dibulatkan. `precision: true` menghasilkan tampilan tanpa pembulatan;
`precision: false` menggunakan nearest minute, kecuali LFNU yang memakai
nearest untuk terbit dan round-up untuk event lain. Keduanya tidak mengubah batas.

`displayRounding` dapat memilih `PrayerTimeRounding.exact`, `nearestMinute`,
atau `upToMinute` untuk tiap event. Callback harus deterministik untuk event
yang sama. Misalnya, untuk kebijakan diagnostik LFNU Bangsri:

```dart
final times = PrayerTimes(
  date: DateTime.utc(2026, 1, 1),
  coordinates: const Coordinates(-6.5227777778, 110.76, elevation: 64),
  calculationParameters: CalculationMethod.lfnu.parameters,
  displayRounding: (prayer) => prayer == Prayer.sunrise
      ? PrayerTimeRounding.nearestMinute
      : PrayerTimeRounding.upToMinute,
);
final effective = times.effectiveTimeForPrayer(Prayer.maghrib);
final display = times.maghrib;
```

Pecahan detik kini dipertahankan dalam kalkulasi crossing dan porsi malam.
Ini meningkatkan resolusi representasi, **bukan** bukti bahwa model atau
pengamatan akurat hingga subdetik. Beberapa aturan musiman masih memiliki
pembulatan internal sesuai implementasi metode saat ini.

## Fallback dan provenance

`PrayerFallbackPolicy.legacyEstimate` adalah default kompatibilitas: estimasi
lama tetap tersedia dan diberi label `highLatitudeFallback` beserta alasan.
`PrayerFallbackPolicy.unavailable` menolak event yang bergantung pada fallback
atau batas metode lintang tinggi dan mengembalikan status `unavailable` serta
`effectiveTime == null`. Crossing mentah yang ada tetap dapat diperiksa.
Getter yang memerlukan event tidak tersedia melempar `StateError`.

`fallbackReason` membedakan horizon yang tidak tersedia, crossing yang tidak
didapat solver, batas metode, dependency fallback, dan fallback yang tidak
koheren. Solver saat ini belum dapat memastikan apakah crossing yang tidak
ditemukan benar-benar tidak ada atau terlewat karena keterbatasan numerik;
keduanya sengaja tidak dipisahkan sebelum AUD-005. `dependencies` dan
`solarDependencies` menjelaskan event dan anchor yang digunakan. Provenance
`derivedOffset` membedakan Imsak dan Dhuha berbasis offset dari crossing.

Kebijakan nearest-day, nearest-latitude, dan kebijakan custom belum ditambahkan:
definisinya memerlukan rujukan dan persetujuan ahli. Aturan Moonsighting
Committee untuk belahan selatan juga belum diubah tanpa spesifikasi sumber.

## Sunnah times

`SunnahTimes` membagi interval antara Maghrib efektif dan Fajr efektif hari
berikutnya. Interval harus positif dan kedua dependency harus tersedia;
sebaliknya constructor melempar `StateError`. `usesFallback` memberi tahu
apakah dependency menggunakan fallback. Pembulatan opsional dilakukan sekali
pada hasil, bukan pada dependency. Basis ini masih memerlukan validasi
metodologis lebih lanjut; review ahli dapat digunakan bila tersedia.

## Dampak kompatibilitas

Boundary current/next kini dapat berbeda dari versi 2.0.0 hingga pembulatan
tampilan sebelumnya. Nilai `precision: true` dapat memiliki pecahan detik;
`PrayerEventSource` menambah nilai `derivedOffset`, sehingga switch yang
exhaustive perlu diperbarui. `SunnahTimes` dapat melempar untuk interval tidak
valid atau dependency tidak tersedia. Aplikasi harus memperbarui alarm dan
countdown untuk memakai waktu efektif serta meninjau SemVer sebelum rilis.
