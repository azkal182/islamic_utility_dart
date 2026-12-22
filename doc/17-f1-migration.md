# Migrasi perubahan F1 prayer engine

Perubahan berikut adalah kandidat pada working tree, belum merupakan rilis.
Tinjau SemVer sebelum merilis karena beberapa konfigurasi yang diterima pada
2.0.0 sekarang ditolak, dan hasil event dapat berubah pada kondisi ekstrem.

- **Tanggal sipil global:** untuk lokasi yang zona waktunya tidak dapat
  disimpulkan dari bujur, berikan `civilDayWindow`. Lihat contoh dan kontrak
  zona IANA pada [kontrak timezone](05-timezone-and-datetime-contract.md).
  Selalu sediakan `locationDate` pada lookup ketika tanggal lokal berbeda dari
  tanggal UTC. Tanpa window, interpretasi lama tidak menjamin tanggal global.
- **Isya interval:** interval tetap dengan aturan `twilightAngle` dan sudut
  Isya nol sekarang menghasilkan `ArgumentError`. Pilih aturan lain atau
  tetapkan konfigurasi yang jelas; review kebijakan malam pendek sesuai sumber
  metode. Pada kondisi polar tertentu, Isya dapat ditandai `unavailable`
  ketika waktunya jatuh sebelum estimasi terbenam. Konsumsi `eventForPrayer`
  sebelum mengakses getter pada kondisi ekstrem.
- **Parameter custom:** `CalculationMethod.other.parameters` adalah template
  dengan sudut nol. Isi sudut Fajr dan Isya positif, atau sudut Fajr positif
  dan interval Isya positif, sebelum membuat `PrayerTimes`. Sudut nonfinite,
  di luar 0–90 derajat, interval negatif, koordinat tidak valid dan elevasi
  nonfinite ditolak. Batas teknis gabungan offset dijelaskan di
  [kontrak parameter](04-calculation-parameters.md).
- **Snapshot:** map adjustment disalin saat `PrayerTimes` dibuat; buat objek
  baru untuk menerapkan perubahan. Callback Ramadan dan window sipil harus
  deterministik untuk setiap tanggal. Engine dapat meminta tanggal-tanggal
  lain dan menyimpan hasil secara terbatas.
- **Timeline:** `currentPrayer` dan `nextPrayerDetails` mempertimbangkan
  event lintas hari dalam urutan timestamp. `ownerDate` menandai tanggal
  jadwal pemilik; `isNextDay` berarti pemilik setelah `locationDate`, termasuk
  lebih dari satu hari untuk adjustment besar. Semua event yang di-skip
  menghasilkan `ArgumentError`.
- **Presisi:** perubahan F2 menggantikan kontrak pembulatan 2.0.0; lihat
  [kontrak waktu F2](18-f2-time-contract.md).

Tidak ada klaim bahwa oracle yang tersedia membuktikan akurasi untuk semua
tahun, elevasi atau lokasi. Kebijakan polar dan metodologi preset memerlukan
validasi lebih lanjut dan review ahli sebagaimana roadmap audit.
