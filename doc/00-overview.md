# Gambaran proyek

`islamic_utility` menyediakan perhitungan jadwal salat, waktu Sunnah, arah
kiblat, kalender Hijriah dan kalender Jawa. UI, penyelesaian zona waktu IANA,
serta layanan backend merupakan tanggung jawab aplikasi atau layanan terpisah.

Kondisi saat ini adalah **persiapan release candidate**, belum rilis baru.
Beberapa metode, terutama LFNU, memiliki pilihan empiris untuk mendekati dataset
publik. Kecocokan dataset menit tidak menjamin aturan internal sumber atau
akurasi universal. Validasi global, integrasi dan optimasi masih terbuka.

## Kontrak utama

- Input tanggal adalah tanggal sipil lokasi; output jadwal berupa `DateTime`
  UTC. Lihat [kontrak tanggal dan zona waktu](05-timezone-and-datetime-contract.md).
- `eventForPrayer` membedakan waktu mentah, waktu efektif, tampilan, serta
  fallback dan ketersediaan. Current/next memakai waktu efektif secara default
  atau waktu tampilan jika dipilih; Sunnah memakai waktu efektif.
- `CalculationMethod.lfnu` otomatis menggunakan kalibrasi yang dijelaskan di
  [parameter perhitungan](04-calculation-parameters.md). Imsak menjadi event
  berikutnya hanya pada Ramadan secara default.
- Ramadan dihitung lokal secara default; aplikasi dapat memasok status manual
  atau menyiapkan snapshot Hijriah official/cache opsional.
- Model topocentric default dan mode geosentris historis tidak menjamin hasil
  identik dengan package lain. Rujuk laporan validasi dan keterbatasannya.

Mulai dari [indeks dokumentasi](README.md) dan [referensi API](11-api-reference.md).
