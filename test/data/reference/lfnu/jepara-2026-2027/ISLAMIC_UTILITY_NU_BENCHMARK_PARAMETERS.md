# Islamic Utility Dart — Parameter Uji Perbandingan NU Online

**Status:** Spesifikasi pengujian yang diusulkan; bukan hasil eksekusi benchmark  
**Sumber:** Dataset kalender Masehi NU Online Kabupaten Jepara, diambil 22 Desember 2026  
**Tujuan:** Mengidentifikasi konfigurasi yang dapat disesuaikan dan mengisolasi penyebab selisih waktu sholat tanpa melakukan penyesuaian algoritma yang tidak berdasar.

## 1. Dataset acuan

- `nu_jepara_prayer_times_2026-10_to_2027-12.json`
- `nu_jepara_prayer_times_2026-10_to_2027-12.csv`
- Sumber: https://jadwalsholat.nu.or.id/kab-jepara
- Periode: 2026-10-01 hingga 2027-12-31 (457 hari, 3.656 nilai waktu).
- Zona waktu penyajian: Asia/Jakarta (WIB).
- Resolusi sumber: menit (`HH:mm`), bukan detik.
- Flag `is_ramadan`: 30 hari menurut kalender yang tercantum pada dataset; status tanggal mendatang bersifat prediktif.
- Data acuan merupakan jadwal hasil kalkulasi yang dipublikasikan, bukan pengukuran astronomi langsung.

> Seluruh nilai acuan harus dipertahankan apa adanya. Jangan mengubah dataset untuk menyamakan hasil package.

## 2. Klasifikasi parameter

| Kategori | Cara penggunaan |
|---|---|
| Input tetap | Dikunci sesuai metadata dataset agar perbandingan adil. |
| Konfigurasi metode | Dikunci sesuai ketentuan NU pada baseline; alternatif hanya diuji secara terpisah untuk memahami sensitivitas. |
| Konfigurasi model | Dapat disesuaikan dalam eksperimen terkontrol, terutama apabila implementasi internal NU tidak diketahui. |
| Parameter turunan | Dihitung secara dinamis; tidak boleh disetel untuk mengejar nilai referensi. |
| Hasil | Dibandingkan dengan dataset setelah kebijakan penyajian diterapkan. |

Nama properti dalam dokumen ini bersifat konseptual dan **bukan kontrak API Dart yang telah diverifikasi**. AI agent harus memeriksa kode sumber terlebih dahulu, memetakan nama aktual, serta mencatat mana yang sudah didukung dan mana yang memerlukan perubahan.

## 3. Input yang wajib dikunci

| Parameter | Nilai benchmark | Dapat diubah? |
|---|---|---|
| Latitude | -6.58879° | Tidak untuk benchmark Jepara |
| Longitude | 110.674333° | Tidak untuk benchmark Jepara |
| Elevasi pengamat | 26 m | Tidak; kecuali skenario isolasi model ufuk |
| Timezone | Asia/Jakarta | Tidak |
| UTC offset pada seluruh periode | +07:00 | Diturunkan dari timezone dan tanggal |
| Tanggal Masehi lokal | Setiap tanggal dataset | Mengikuti record |
| Kalender | Gregorian | Tidak |
| Status Ramadan | `is_ramadan` dari record | Dikunci untuk baseline; kalkulasi Hijriah package diuji terpisah |
| Presisi perbandingan | HH:mm | Tidak untuk metrik utama |

Koordinat desimal berasal dari metadata HTML publik NU, bukan hasil konversi dari koordinat DMS yang telah dibulatkan.

## 4. Parameter metode yang bisa dikonfigurasi

Nilai berikut harus menjadi baseline NU-compatible. Jika parameter dapat diatur pengguna, dokumentasikan kemampuan tersebut, tetapi jangan mencari nilai alternatif terbaik dengan mengorbankan ketentuan metode.

| Parameter | Baseline | Satuan / aturan | Dampak utama |
|---|---:|---|---|
| Sudut Subuh | -20 | Elevasi pusat matahari, derajat | Subuh, Imsak |
| Sudut Isya | -18 | Elevasi pusat matahari, derajat | Isya |
| Sudut Dhuha | +4.5 | Derajat di atas ufuk sesuai metode | Dhuha |
| Ashar shadow factor | 1 | Bayangan tambahan = tinggi benda | Ashar |
| Offset Zuhur | +1 | Menit setelah transit | Zuhur |
| Offset Imsak | -10 | Menit relatif terhadap Subuh | Imsak |
| Ihtiyath Subuh | 0 | Menit | Subuh, Imsak sesuai urutan pemrosesan |
| Ihtiyath Terbit | 0 | Menit | Terbit |
| Ihtiyath Dhuha | 0 | Menit | Dhuha |
| Ihtiyath Zuhur | 0 | Menit tambahan, di luar offset +1 | Zuhur |
| Ihtiyath Ashar | 0 | Menit | Ashar |
| Ihtiyath Maghrib normal | 0 | Menit | Maghrib |
| Ihtiyath Maghrib Ramadan | +1 | Menit tambahan dari normal | Maghrib Ramadan |
| Ihtiyath Isya | 0 | Menit | Isya |

**Konvensi sudut:** beberapa API menggunakan magnitudo depresi positif, misalnya `20`, bukan elevasi bertanda `-20`. Periksa semantik package agar tidak terjadi pembalikan tanda. Offset Zuhur +1 dan ihtiyath Zuhur 0 adalah dua konsep yang berbeda.

### 4.1 Sensitivity test (opsional, bukan baseline)

- Subuh/Isya/Dhuha: uji perubahan kecil ±0,1° untuk mengukur sensitivitas, bukan mengubah definisi metode NU.
- Ashar shadow factor: 1 sebagai baseline; 2 sebagai skenario fungsional Hanafi, **bukan** kandidat kesesuaian dengan dataset NU.
- Offset dan ihtiyath: uji 0, ±1 menit secara terisolasi untuk memastikan perubahan diterapkan tepat sekali dan hanya pada waktu terkait.
- Jangan memasukkan koreksi empiris permanen tanpa dasar otoritatif atau astronomis.

## 5. Parameter model ufuk (prioritas utama)

NU menampilkan sudut Terbit dan Maghrib sebesar **0°59′ di bawah ufuk**, ekuivalen dengan -0.983333333333°. Ini adalah nilai yang ditampilkan setelah koreksi elevasi; nilai internal sebelum pembulatan belum diketahui.

| Parameter | Baseline / alternatif eksperimen | Catatan |
|---|---|---|
| Horizon mode | Fixed effective angle / computed | Dua eksperimen terpisah dan mutually exclusive. |
| Fixed sunrise angle | -0.983333333333° | Nilai tampilan, bukan klaim presisi internal. |
| Fixed sunset angle | -0.983333333333° | Sama seperti nilai yang ditampilkan NU. |
| Base sunrise/sunset angle | Model package saat ini; -0.8333° sebagai contoh konvensi pembanding | Hanya digunakan pada mode computed, bergantung definisi model. |
| Elevasi pengamat | 26 m | Jangan mengubah elevasi untuk memaksa kecocokan. |
| Horizon dip model | Implementasi package vs model alternatif yang tervalidasi | Catat rumus dan asumsi. |
| Earth radius/model | Konstanta/model terdokumentasi | Jangan dioptimasi berdasarkan jadwal NU. |
| Atmospheric refraction | Model tetap atau model fisik yang didukung | Parameter tekanan/suhu hanya bermakna bila punya asumsi/data yang jelas. |
| Solar semidiameter | Tetap atau dinamis sesuai model | Hindari menghitung ulang jika sudah tercakup dalam sudut dasar. |
| Horizon obstruction | Ufuk bebas sebagai baseline asumsi; jika tersedia, uji terpisah | Dataset tidak menyediakan profil horizon. |

### H01 — Fixed effective horizon

- Gunakan elevasi lokasi 26 m sebagai metadata dan input yang diperlukan model lain.
- Override sudut Terbit/Maghrib menjadi -0.983333333333°.
- Nonaktifkan tambahan horizon dip, refraksi atau semidiameter **yang sudah tercakup dalam sudut efektif** pada penyelesaian event Terbit/Maghrib.
- Jangan mengubah konfigurasi Subuh, Isya, Dhuha, Ashar, atau offset.
- Bandingkan semua waktu; fokus Terbit dan Maghrib.

### H02 — Dynamic horizon

- Hapus override H01.
- Gunakan elevasi 26 m dan model ufuk bawaan package.
- Simpan base angle, horizon dip, koreksi tambahan, dan effective angle yang benar-benar digunakan.
- Bandingkan terhadap H01 dan dataset.

### H03 — Isolasi elevasi (uji sensitivitas internal)

- Bandingkan hasil model dinamis pada elevasi 0 m dan 26 m, dengan tanggal dan lokasi selain elevasi sama.
- Secara umum, pada asumsi ufuk bebas dan parameter lain sama, dip elevasi membuat Terbit lebih awal dan Maghrib lebih lambat.
- Hasil 0 m bukan benchmark NU Jepara; hanya pengujian perilaku model.

### H04 — Presisi tampilan sudut

Jika tampilan 0°59′ diasumsikan hasil pembulatan ke arcminute terdekat, kandidat sudut bertanda berada sekitar -0.9916667° hingga -0.975°. Uji sensitivitas pada batas dan pusat interval bila diperlukan, tetapi catat bahwa aturan pembulatan sudut NU belum diketahui; interval ini bersyarat, bukan fakta implementasi. Jangan menjadikan kandidat error terkecil sebagai konstanta produksi.

**Larangan:** menggunakan sudut efektif -0.983333° sekaligus menambahkan koreksi elevasi, atau menggunakan sudut dasar -0.8333° sekaligus menambahkan lagi komponen refraksi/semidiameter yang sudah terkandung di dalamnya.

## 6. Parameter algoritma astronomi

Parameter berikut dapat menjadi opsi implementasi untuk eksperimen, tetapi jangan diperlakukan sebagai angka tuning bebas.

| Konfigurasi | Kandidat pengujian | Fokus |
|---|---|---|
| Solar position algorithm | Algoritma yang sekarang digunakan vs algoritma alternatif yang tervalidasi | Seluruh waktu |
| Time of evaluation | Posisi matahari pada transit vs posisi pada waktu event melalui iterasi | Subuh, Terbit, Dhuha, Ashar, Maghrib, Isya |
| Iterative refinement | Versi saat ini vs iterasi dengan toleransi terdokumentasi | Stabilitas waktu event |
| Iteration tolerance | Contoh 1 detik lalu 0,1 detik, jika model mendukung | Uji konvergensi, tidak mengubah definisi waktu |
| Maximum iterations | Batas konvergensi yang wajar dan tercatat | Gagal konvergensi harus terdeteksi |
| Solar transit solver | Versi saat ini vs solusi transit yang terverifikasi | Zuhur dan event turunannya |
| Time scale / UTC conversion | Sesuai model astronomi yang digunakan | Seluruh waktu |
| Precision | Double dan presisi internal penuh sebelum formatting | Stabilitas numerik |
| High-latitude adjustment | Tidak diaktifkan bila event normal dapat ditemukan | Tidak dapat diuji menyeluruh dari dataset Jepara |

Toleransi iterasi yang kecil tidak membuktikan model lebih akurat. Validasi algoritma alternatif menggunakan sumber efemeris astronomi independen, bukan hanya kedekatan dengan output NU.

## 7. Parameter pembulatan dan penyesuaian

Ini merupakan kelompok parameter yang paling layak diuji karena sumber hanya dipublikasikan pada resolusi menit.

| Parameter | Kandidat eksperimen | Keterangan |
|---|---|---|
| Rounding policy | floor, nearest, ceil | Uji terpisah; jangan asumsi NU menggunakan salah satunya tanpa bukti. |
| Tie-breaking | Aturan saat detik tepat 30 bila nearest | Catat dan uji boundary secara deterministik. |
| Per-event rounding | Kebijakan seragam vs kebijakan terdokumentasi per event (jika didukung) | Jangan memilih kebijakan per event semata-mata untuk menghilangkan error. |
| Adjustment order | Raw event → offset/ihtiyath → rounding vs urutan package yang tersedia | Isolasi perbedaan dan dokumentasikan. |
| Imsak derivation | Raw Subuh minus 10 menit lalu rounding vs Subuh final minus 10 menit | Dapat menghasilkan waktu sama untuk kebijakan pembulatan yang translation-invariant; periksa semantik offset. |
| Maghrib Ramadan | Raw event + ihtiyath 1 menit vs package default | Pastikan diterapkan tepat satu kali. |
| Date boundary | Pembentukan local Gregorian date, konversi UTC dan rollover | Pastikan tidak menggeser tanggal referensi. |

Raw time harus tetap tersedia hingga presisi detik/subdetik untuk diagnostics. Pengujian terhadap HH:mm NU tidak boleh mengklaim akurasi detik.

## 8. Parameter astronomis yang **wajib dihitung dinamis**

Jangan meng-hardcode nilai di bawah ini atau menyetel nilai secara manual untuk mengikuti dataset.

| Parameter | Bergantung pada | Pengujian |
|---|---|---|
| Julian Day / Julian Century | Tanggal, waktu, time scale | Bandingkan dengan referensi independen |
| Solar declination | Waktu astronomis | Diagnostics, efemeris |
| Equation of Time | Posisi matahari dan waktu | Diagnostics, efemeris |
| Solar right ascension | Posisi matahari | Diagnostics, efemeris |
| Solar apparent longitude | Posisi matahari | Diagnostics, efemeris |
| Solar transit | Tanggal, longitude, model posisi matahari | Bandingkan raw transit + offset |
| Solar hour angle setiap event | Latitude, declination, definisi event | Residual solusi event |
| Sudut matahari Ashar | Latitude, declination saat evaluasi, shadow factor | Validasi definisi bayangan |
| Effective horizon angle | Elevasi dan konfigurasi model ufuk; override hanya dalam mode H01 | H01–H03 |
| Horizon dip | Elevasi dan model horizon pada mode computed | H02–H03 |
| Refraksi dan semidiameter | Model yang dipilih; dapat merupakan konstanta atau nilai dinamis | Pastikan definisi konsisten |
| Status Ramadan | Kalender Hijriah sesuai otoritas | Gunakan flag dataset untuk benchmark; validasi kalender sendiri terpisah |
| UTC offset | Zona waktu dan tanggal | Konversi tanggal lokal |

Dataset NU tidak menyertakan intermediate values tersebut. Oleh karena itu, nilai astronomi internal tidak dapat dinyatakan benar hanya karena jadwal HH:mm cocok.

## 9. Matriks eksperimen yang disarankan

Satu ID harus mewakili satu konfigurasi yang dapat direproduksi. Sedapat mungkin ubah satu faktor saja dari parent scenario.

| ID | Parent | Perubahan yang diuji | Tujuan |
|---|---|---|---|
| B00 | — | Package saat ini dengan input dan metode yang paling sesuai NU; gunakan default yang tersisa | Baseline sebelum perubahan |
| H01 | B00 | Fixed effective horizon | Isolasi model ufuk |
| H02 | B00 | Dynamic horizon, elevasi 26 m | Evaluasi model elevasi |
| H03 | H02 | Elevasi 0 m | Sensitivitas elevasi, bukan nilai acuan lokasi |
| H04 | H01 | Variasi kecil dalam rentang tampilan yang bersyarat | Sensitivitas sudut |
| R01 | H01 | floor | Uji pembulatan |
| R02 | H01 | nearest | Uji pembulatan |
| R03 | H01 | ceil | Uji pembulatan |
| R04 | H01 | Urutan adjustment yang alternatif | Isolasi pembulatan/offset |
| I01 | B00 | Imsak berasal dari raw Subuh | Uji derivasi |
| I02 | B00 | Imsak berasal dari Subuh final | Uji derivasi |
| M01 | B00 | Maghrib Ramadan +1 m dan non-Ramadan 0 m sesuai flag dataset | Validasi ihtiyath |
| M02 | M01 | Ihtiyath Ramadan 0 m | Ablation test; bukan metode NU-compatible |
| A01 | B00 | Refinement event/iterasi | Evaluasi posisi matahari pada waktu event |
| A02 | B00 | Model astronomi alternatif yang tervalidasi | Evaluasi ephemeris |
| A03 | B00 | Solver transit alternatif yang tervalidasi | Evaluasi Zuhur |
| F00 | — | Kandidat final setelah perbaikan yang memiliki dasar teknis | Rekapitulasi dan regression test |

Jika B00 tidak mendukung parameter tertentu, catat sebagai unsupported, jangan diam-diam mengubah package untuk mendapatkan baseline. Skema eksperimen diperbolehkan menggunakan test adapter tanpa mengubah default produksi jika adapter menguji engine yang sama dan perbedaannya tercatat.

## 10. Contoh konfigurasi deklaratif

Contoh ini merupakan skema konseptual untuk benchmark runner, bukan API package yang telah diperiksa.

```yaml
benchmark:
  id: H01
  dataset: nu_jepara_prayer_times_2026-10_to_2027-12.json
  period:
    start: "2026-10-01"
    end: "2027-12-31"
  location:
    latitude: -6.58879
    longitude: 110.674333
    elevation_m: 26
    timezone: Asia/Jakarta
  calculation:
    fajr_angle_deg: -20.0
    isha_angle_deg: -18.0
    duha_angle_deg: 4.5
    asr_shadow_factor: 1
    dhuhr_offset_minutes: 1
    imsak_before_fajr_minutes: 10
    horizon:
      mode: fixed_effective
      sunrise_angle_deg: -0.983333333333
      sunset_angle_deg: -0.983333333333
      apply_additional_horizon_correction: false
    ihtiyath_minutes:
      fajr: 0
      sunrise: 0
      duha: 0
      dhuhr: 0
      asr: 0
      maghrib: 0
      isha: 0
    ramadan:
      flag_source: dataset
      maghrib_additional_minutes: 1
    rounding:
      policy: package_default
  diagnostics:
    raw_times: true
    astronomical_intermediates: true
    adjustment_breakdown: true
```

Untuk mode dinamis, ubah `horizon.mode` ke `computed`, hapus kedua effective angle override, dan gunakan model ufuk package; jangan menerapkan kedua mode sekaligus.

## 11. Cara pengukuran

Untuk setiap record dan waktu sholat, setelah kebijakan formatting/rounding yang sedang diuji:

```text
error_minutes = package_time_minutes - reference_time_minutes
absolute_error_minutes = abs(error_minutes)
```

Positif berarti hasil package lebih lambat; negatif berarti lebih awal. Jika waktu melintasi tengah malam, gunakan timestamp lokal dengan tanggal yang benar, bukan pengurangan string jam. Data gagal atau null harus dihitung sebagai kegagalan, bukan dihapus untuk memperbaiki metrik.

Laporkan MAE, mean signed error (bias), RMSE, P95 absolute error, maksimum, exact match rate, within 1 minute rate, within 2 minutes rate, serta early/late counts. Kelompokkan menurut setiap jenis waktu, bulan, status Ramadan, dan keseluruhan. Imsak terkait erat dengan Subuh; laporkan pula hasil lima waktu wajib serta tujuh waktu selain Imsak agar metrik gabungan tidak disalahartikan.

Target awal usulan (bukan standar NU): MAE ≤ 0,5 menit, P95 ≤ 1 menit, maksimum ≤ 2 menit, within 1 minute ≥ 99%, dan tidak ada record gagal. Jangan melonggarkan definisi event untuk memenuhi target.

## 12. Diagnostics minimum per event

Catat bila tersedia:

- Tanggal lokal, koordinat, elevasi, timezone, dan timestamp UTC.
- ID scenario, version/commit package, konfigurasi lengkap, dan hash dataset.
- Julian Day, declination, Equation of Time, dan waktu evaluasinya.
- Raw solar transit, raw event timestamp, event altitude residual, jumlah iterasi/status konvergensi.
- Base horizon angle, dip, refraction/semidiameter treatment, effective horizon angle.
- Shadow factor dan sudut Ashar yang dihitung.
- Offset, ihtiyath, Ramadan flag, kebijakan pembulatan, waktu final package, waktu NU, signed error dan absolute error.

Jangan mengisi diagnostics tidak tersedia dengan nilai perkiraan yang disajikan sebagai hasil engine; gunakan null/status unsupported.

## 13. Pedoman AI agent

1. Audit mapping parameter ke API package dan catat default, unit, dan convention yang benar.
2. Jalankan baseline B00 tanpa mengubah implementasi produksi; simpan hasil.
3. Jalankan setiap eksperimen dengan config, dataset, dan versi engine yang tercatat.
4. Evaluasi setiap faktor secara terpisah, lalu konfirmasi faktor interaksi jika terindikasi.
5. Jangan memilih parameter berdasarkan seluruh dataset dan mengklaimnya sebagai validasi independen. Jika diperlukan, sisihkan periode holdout sebelum eksplorasi (misalnya Jan–Apr dan Sep 2027 sebagai holdout), dan jangan menyetel konfigurasi menggunakan holdout. Untuk metode astronomi, gunakan juga referensi efemeris independen.
6. Gunakan data NU sebagai benchmark konsistensi regional, bukan bukti absolut bahwa package benar/salah.
7. Simpan temuan yang telah diuji, dugaan yang belum diuji, dan keputusan yang diterima secara terpisah.
8. Jangan hardcode latitude, longitude, elevasi, sudut turunan, atau offset empiris Jepara ke engine produksi.
9. Setelah perbaikan yang berdasar diterapkan, jalankan F00 terhadap seluruh dataset dan tambah fixture independen lintas lokasi, tahun kabisat, elevasi, zona waktu, dan lintang tinggi.

## 14. Artefak pengujian yang diharapkan

- `benchmark_parameters.yaml`: parameter scenario eksplisit.
- `benchmark_results.csv`: hasil per skenario, tanggal, dan waktu.
- `accuracy_report.json`: metrik keseluruhan dan kelompok.
- `astronomical_diagnostics.jsonl`: intermediate values per event.
- `BENCHMARK_REPORT.md`: baseline, hasil eksperimen, penyebab yang terbukti, keterbatasan, dan rekomendasi perbaikan.

Dokumen ini tidak mengklaim bahwa algoritma, API, atau default package maupun implementasi internal NU sudah diverifikasi. Tujuannya mendefinisikan parameter dan eksperimen agar pengujian dapat dijalankan secara objektif dan reproducible.
