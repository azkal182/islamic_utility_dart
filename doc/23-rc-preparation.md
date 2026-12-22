# Persiapan rilis 3.0.0

Dokumen ini adalah daftar kerja menuju rilis stabil 3.0.0, bukan pengumuman
publikasi atau bukti bahwa semua pemeriksaan sudah lulus. Commit rilis belum
dibekukan.

## Perilaku yang perlu diuji dalam aplikasi

- Tanggal masukan adalah tanggal sipil lokasi. Output adalah UTC; untuk zona
  global/DST aplikasi menyediakan `civilDayWindow` berbasis IANA dan memakai
  `locationDate` saat lookup. [Kontrak tanggal](05-timezone-and-datetime-contract.md).
- Current/next memakai waktu efektif secara default; opsi `boundary` dapat
  memilih waktu tampilan. Sunnah memakai waktu efektif. Fallback
  dan event yang tidak tersedia dapat diperiksa dengan `eventForPrayer`.
- LFNU memakai aturan yang dikalibrasi terhadap dataset NU, bukan rumus resmi
  yang telah diverifikasi. `precision: false` memakai nearest untuk terbit
  dan round-up untuk event lain. Penyesuaian detik memengaruhi waktu efektif.
- Ramadan dihitung lokal secara default. `isRamadanOn` dapat memberi status
  manual berdasarkan tanggal; backend official dan cache bersifat opsional dan
  tidak dipanggil secara otomatis. Imsak dihitung setiap hari, tetapi default
  `nextPrayer` hanya memasukkannya selama Ramadan.
- `PrayerTimes.withOfficialHijri` menyiapkan snapshot 21 tanggal dan memakai
  cache yang lengkap dan fresh sebelum refresh. Saat backend gagal, cache/local fallback digunakan; tanggal di luar snapshot memakai
  fallback lokal. Periksa `HijriDate.meta` dan bangun ulang jadwal/alarm saat
  data backend diperbarui. Backend Kemenag yang sebenarnya belum diuji tanpa
  konfigurasi layanan.

## Pemeriksaan sebelum publikasi

1. Periksa [CHANGELOG](../CHANGELOG.md), perubahan perilaku dari 2.0.0,
   kompatibilitas aplikasi dan pilihan versi SemVer. Jangan mengubah tag atau
   memublikasikan paket sebagai bagian dari pemeriksaan lokal.
2. Jalankan format, analyzer, suite Dart, tes Python, pemeriksaan manifest,
   `dart doc`, serta `dart pub publish --dry-run` pada **commit yang dibekukan**.
   Catat tes live yang dilewati dan konfigurasi backend yang belum tersedia.
3. Jalankan CI GitHub sesuai rencana pengguna setelah commit. Periksa uji
   aplikasi nyata dan migrasi jadwal/alarm; snapshot official tidak memperbarui
   alarm secara otomatis.
4. Catat validasi F6 global yang belum selesai, termasuk timezone/Date Line,
   semua preset, lintang tinggi dan domain tahun/elevasi. Sampel yang telah
   dilihat saat tuning bukan holdout buta.
5. Profil NU cocok 35.496 dari 35.824 nilai pada sepuluh dataset dengan
   Ramadan lokal (maksimum selisih tampilan satu menit pada sampel). Ini bukan
   bukti kesamaan metode NU atau jaminan untuk seluruh lokasi dan tanggal.

## Peluang optimasi setelah rilis

Ukur ulang konsumsi waktu dan memori pada perangkat target sebelum mengubah
algoritma atau cache. Evaluasi pembaruan timezone, aturan lintang tinggi,
reproduksi sumber NU dan tahun/elevasi tambahan dengan fixture terpisah.
Pertahankan regresi dan validasi independen; jangan mengubah toleransi atau
parameter hanya demi memperbaiki angka satu dataset.
