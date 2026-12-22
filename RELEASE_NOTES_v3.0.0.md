# Release note 3.0.0

**Belum diterbitkan.** Commit rilis belum ditetapkan; catatan ini harus
diperbarui setelah pemeriksaan pra-rilis selesai. Lihat
[audit pra-rilis](doc/25-pre-release-audit.md) untuk status validasi.

## Yang berubah

- Preset `CalculationMethod.lfnu` menghitung jadwal secara otomatis dengan
  elevasi, pengaturan tampilan dan koreksi yang dikalibrasi terhadap dataset
  NU yang tersedia. Ini bukan implementasi resmi NU. Pada sepuluh dataset
  yang diuji dengan Ramadan lokal terdapat 328 perbedaan dari 35.824 waktu;
  selisih tampilan maksimum satu menit pada sampel.
- Model astronomi topocentric dan perilaku waktu efektif diperbarui. Tampilan
  menit, waktu current/next dan alarm yang sebelumnya disimpan dapat berubah.
  `eventForPrayer` membantu memeriksa event yang tidak tersedia atau memakai
  fallback; penggunaan global tetap memerlukan informasi zona waktu lokasi.
- Imsak tetap dihitung setiap hari, tetapi secara default hanya dipilih sebagai
  event berikutnya selama Ramadan. Gunakan `ImsakPolicy.always` jika aplikasi
  memerlukan perilaku setiap hari.
- Penentuan Ramadan memakai kalender lokal secara default dan dapat diganti
  dengan `isRamadanOn`. Backend Hijriah official dapat digunakan secara
  opsional melalui `PrayerTimes.withOfficialHijri` atau `RamadanCalendar`.
  Periksa sumber dan status provisional, lalu bangun ulang jadwal dan alarm
  jika data berubah.
- Cache Hijriah official menggunakan snapshot rentang, isolasi sumber, refresh
  latar belakang dan metadata kesegaran. Cache lama tidak dimigrasikan secara
  otomatis; setelah upgrade offline, hasil lokal provisional dapat muncul.

## Migrasi dari 2.0.0

Implementasi cache kustom perlu menyesuaikan `put` menjadi `Future<void>`;
anchor cache official juga perlu mendukung `ScopedHijriAnchorCache`. Lihat
[panduan migrasi cache](doc/24-hijri-cache-migration.md),
[referensi API](doc/11-api-reference.md), dan [CHANGELOG](CHANGELOG.md) untuk
perubahan serta batasan lainnya.

## Validasi yang masih diperlukan

Pengujian Flutter di perangkat, backend produksi, CI pada commit final,
kompatibilitas Dart minimum, dan validasi global belum diselesaikan pada audit
ini. Tidak ada klaim dukungan Flutter web yang sudah terverifikasi.
