# LFNU otomatis — pengujian sepuluh dataset

`CalculationMethod.lfnu` kini secara otomatis memakai varian Asar 00 UTC,
koreksi empiris efektif Subuh −1 detik (termasuk Imsak), Dhuha −2 detik dan
Zuhur −1 detik. Tampilan default adalah terbit ke menit terdekat dan event lain
ke atas. Ini pilihan kesesuaian dengan dataset, bukan klaim formula resmi NU.

| Konfigurasi | Perbedaan dari 35.824 nilai | Maksimum selisih |
|---|---:|---:|
| F5 sebelumnya, pembulatan campuran dan flag Ramadan dataset | 830 | 1 menit |
| LFNU otomatis, flag Ramadan dataset | 326 | 1 menit |
| LFNU otomatis, kalender Hijriah lokal bawaan | 328 | 1 menit |

Data mencakup delapan lokasi regional, Jepara dan Bangsri. Dua perbedaan
tambahan tanpa callback berada pada Bangsri: kalender Hijriah lokal berbeda
dengan flag dataset pada 18 Februari dan 20 Maret 2026. Kalender bawaan adalah
perkiraan, bukan kalender resmi NU. Jika aplikasi memiliki data Ramadan yang
sesuai otoritasnya, `isRamadanOn` dapat digunakan untuk menggantikannya.

Data ini sudah dipakai untuk eksplorasi dan bukan holdout buta. Akurasi dan
kecocokan di luar kasus yang diuji tidak dijamin. `precision: true` tetap
menghasilkan waktu efektif tanpa pembulatan tampilan. Current/next dan Sunnah
menggunakan waktu efektif setelah koreksi. Semua metode selain LFNU tetap
memakai kebijakan waktunya semula. Timestamp keluaran tetap UTC; aplikasi
bertanggung jawab menampilkan waktu dalam zona waktu lokasi.

Reproduksi: `dart test test/lfnu_automatic_compatibility_test.dart`. Test ini
mengevaluasi seluruh 35.824 nilai dengan dan tanpa flag Ramadan sumber, serta
menguji batas current/next pada hari bersebelahan.
