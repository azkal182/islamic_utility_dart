# Eksperimen kesesuaian NU regional — baseline F5

> Laporan ini merekam eksperimen sebelum kalibrasi LFNU otomatis diterapkan.
> Hasil kandidat terkini dan dampak migrasi dicatat pada `AUTOMATIC_LFNU.md`.

Dataset delapan lokasi, 29.248 nilai (457 tanggal × 8 lokasi × 8 event). Semua hasil masih menggunakan tanggal sumber sebagai tanggal kejadian lokal, offset sesuai metadata dan presisi sumber menit. Tidak ada perubahan engine produksi.

## Pemisahan analisis

Eksplorasi: Sabang, Pontianak, Tegal, Wonosobo. Evaluasi pembanding: Makassar, Kupang, Jayapura, Jayawijaya. Pemisahan ini dibuat setelah hasil baseline per lokasi sudah dilihat; **bukan holdout buta**. Konfigurasi empiris dipilih hanya dari empat lokasi eksplorasi; empat lokasi lainnya memberi pemeriksaan tambahan yang terbatas. Data baru tetap diperlukan untuk konfirmasi akhir.

| Skenario | Berbeda 8 lokasi | Eksplorasi (14.624) | Evaluasi (14.624) | Lebih awal / lebih lambat | Maksimum |
|---|---:|---:|---:|---:|---:|
| Semua event ke atas | 2.496 | 1.273 | 1.223 | 156 / 2.340 | 1 menit |
| Semua ke atas + Asar 00 UTC | 2.246 | 1.124 | 1.122 | 53 / 2.193 | 1 menit |
| Semua ke atas + Asar 00 UTC + koreksi empiris | 2.082 | 1.027 | 1.055 | 120 / 1.962 | 1 menit |
| Campuran: terbit nearest, lainnya up | 669 | 356 | 313 | 161 / 508 | 1 menit |
| Campuran + potong subdetik sebelum pembulatan | 559 | 293 | 266 | 318 / 241 | 1 menit |
| Campuran + koreksi detik empiris | 503 | 255 | 248 | 264 / 239 | 1 menit |
| Campuran + Asar deklinasi 00 UTC | 419 | 207 | 212 | 58 / 361 | 1 menit |
| Campuran + ufuk tetap tampilan | 799 | 440 | 359 | 231 / 568 | 1 menit |
| Campuran + Asar 00 UTC + koreksi empiris lain | **255** | **110** | **145** | **125 / 130** | **1 menit** |

Lebih awal/lambat di tabel berarti relatif terhadap jadwal menit sumber, bukan bukti langsung event astronomis telah terjadi atau belum. Tiap skenario memiliki 0 event hilang dan 0 beda tanggal pada asumsi tanggal di atas.

## Konfigurasi dan implikasi

- **Pembulatan campuran** adalah perbandingan diagnostik; aturan resmi situs sumber belum diketahui. Tidak menyimpulkan bahwa FAQ aplikasi pasti memiliki aturan berbeda dari situs.
- **Ufuk tetap** menggunakan sudut tampilan masing-masing lokasi tanpa menambah koreksi elevasi kedua kali; hasilnya lebih buruk dari ufuk dinamis untuk sampel ini.
- **Asar 00 UTC** menggunakan deklinasi pada 00 UTC hari matahari, bukan deklinasi saat transit. Ini menurunkan selisih Asar 336 → 86 pada delapan lokasi. Eksperimen sebelumnya terhadap definisi Asar oracle F3 menunjukkan MAE 10,389 detik dan maksimum 32,698 detik, sehingga perubahan ini mengubah definisi perhitungan dan belum layak dianggap peningkatan astronomi.
- **Koreksi empiris** diseleksi pada empat lokasi eksplorasi dari rentang −30 sampai +30 detik, langkah satu detik. Imsak dan Subuh berbagi koreksi −1 detik, Dhuha −2 detik, Zuhur −1 detik; terbit, Maghrib, dan Isya 0. Untuk skenario tanpa varian Asar, Asar −1 detik; dalam skenario gabungan Asar 00 UTC tidak ditambah koreksi tersebut. Ini penyesuaian hasil terhadap sampel, bukan parameter resmi NU dan bukan bukti perhitungan lebih tepat. Offset negatif dan truncation dapat memajukan waktu sebelum pembulatan; penggunaan untuk jadwal riil membutuhkan kajian metode dan ahli falak.
- Skenario gabungan 255 adalah yang terkecil **di antara skenario yang diuji**, bukan minimum global dan bukan klaim kesesuaian pada data yang belum dilihat. Peristiwa per event: Imsak 18, Subuh 18, Terbit 25, Dhuha 39, Zuhur 24, Asar 86, Maghrib 14, Isya 31.
- Imsak dan Subuh saling terkait, jadi jumlah gabungan tidak menggambarkan jumlah penyebab independen.

## Reproduksi

```sh
python scripts/validate_nu_regional_dataset.py
dart run scripts/analyze_nu_regional.dart build/reference/nu-regional
dart run scripts/experiment_nu_regional_models.dart
python scripts/experiment_nu_regional_rounding.py
```

Hasil terperinci tersedia dalam `model_experiments.json` dan `rounding_experiments.json`. Skenario ini tidak mengubah default maupun waktu efektif engine. Pengujian pada data baru, definisi metode, validasi falak dan evaluasi perubahan tanggal tetap diperlukan sebelum penggunaan produksi.
