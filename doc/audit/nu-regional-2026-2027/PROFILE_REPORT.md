# Profil pembanding NU — 10 dataset

> Hasil eksperimen historis sebelum integrasi LFNU otomatis. Profil di skrip
> ini tetap hanya untuk pembanding; perilaku produk dijelaskan pada
> `AUTOMATIC_LFNU.md`.

Profil ini hanya untuk pengujian dan perbandingan; bukan API produksi, bukan klaim metode resmi NU, dan tidak mengubah PrayerTimes atau waktu efektif F5.

| Dataset | Jumlah waktu | Campuran | Campuran + Asar 00 UTC | Gabungan empiris |
|---|---:|---:|---:|---:|
| kota-sabang | 3656 | 95 | 49 | 27 |
| kota-pontianak | 3656 | 83 | 53 | 29 |
| kab-tegal | 3656 | 83 | 50 | 26 |
| kab-wonosobo | 3656 | 95 | 55 | 28 |
| kota-makassar | 3656 | 87 | 50 | 38 |
| kota-kupang | 3656 | 76 | 49 | 33 |
| kota-jayapura | 3656 | 89 | 63 | 37 |
| kab-jayawijaya | 3656 | 61 | 50 | 37 |
| jepara | 3656 | 109 | 74 | 43 |
| bangsri | 2920 | 52 | 30 | 28 |
| **Total** | **35.824** | **830** | **523** | **326** |

| Event | Campuran | Asar 00 UTC | Gabungan empiris |
|---|---:|---:|---:|
| imsak | 87 | 87 | 19 |
| fajr | 87 | 87 | 19 |
| sunrise | 33 | 33 | 33 |
| duha | 96 | 96 | 45 |
| dhuhr | 44 | 44 | 34 |
| asr | 417 | 110 | 110 |
| maghrib | 25 | 25 | 25 |
| isha | 41 | 41 | 41 |

Setiap selisih maksimum 1 menit dan tidak ada event hilang atau beda tanggal menurut asumsi sumber. Gabungan empiris memiliki 171 lebih awal dan 155 lebih lambat dibanding jadwal sumber. Untuk Maghrib Ramadan terdapat 1 dari 300 selisih (Bangsri), lebih awal satu menit menurut jadwal sumber.

Campuran = terbit ke menit terdekat dan event lainnya ke atas. Asar 00 UTC adalah varian deklinasi saat 00 UTC hari matahari; hasil ini merupakan kandidat perbandingan, bukan pengganti waktu efektif F5. Gabungan empiris menambah koreksi −1 detik pada Imsak/Subuh dan Zuhur serta −2 detik pada Dhuha sebelum pembulatan. Nilai koreksi diseleksi berdasarkan empat lokasi dan dapat memajukan hasil tampilan; akurasi astronomi dan aturan internal NU belum terbukti dari data menit.

Seluruh dataset sudah dianalisis; data ini bukan holdout buta. Jepara dan Bangsri juga telah dipakai sebelumnya untuk melihat berbagai varian. Hasil lebih cocok pada data terbitan tidak dengan sendirinya membuktikan ketepatan awal waktu astronomi. Tanggal sumber diasumsikan tanggal lokal dan offset sesuai metadata; flag Ramadan mengikuti dataset. Untuk baseline oracle Asar terdahulu, varian 00 UTC menunjukkan MAE 10,389 s dan maksimum 32,698 s terhadap definisi oracle tersebut.

## Reproduksi

```sh
python scripts/validate_nu_regional_dataset.py
dart run scripts/evaluate_nu_profile_regional.dart
dart run scripts/evaluate_nu_profile_jepara_bangsri.dart
dart test test/nu_benchmark_profile_test.dart
```

Hasil lengkap per lokasi/event dan hash skrip serta data terdapat pada profile_regional.json dan profile_jepara_bangsri.json. File CSV rinci Jepara/Bangsri dihasilkan dalam build/reference/nu-profile/ oleh evaluator. Rincian 8 lokasi dan eksperimen sebelumnya tersedia di EXPERIMENT_REPORT.md.
