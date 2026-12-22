# F3 — Validasi, referensi, dan gate

> Catatan fase historis: hasil, status persetujuan dan konfigurasi di bawah
> adalah pada saat F3. Lihat [changelog](../CHANGELOG.md) dan
> [API terkini](11-api-reference.md) untuk perilaku kandidat saat ini.

F3 menambahkan pembanding dengan tanggal lengkap, fixture holdout independen,
benchmark Jepara, pemeriksaan integritas, CI, serta baseline performa. Semua
hasil adalah perbandingan pada sampel yang tercantum, bukan sertifikasi
akurasi global. Hasil lengkap dan perintah regenerasi tersimpan di
`doc/audit/f3-progress.md` dan direktori `doc/audit/f3-*`.

## Perbandingan tanggal

Pembanding Kemenag dan LFNU kini melaporkan selisih bertanggal penuh, P50,
P95, P99, maksimum, jumlah beda tanggal, kecocokan menit dan ketersediaan.
Metrik jam historis tetap ada untuk kompatibilitas. Tanggal pada sumber yang
hanya memuat `HH:mm` diasumsikan tanggal kejadian lokal; rollover sumber belum
ditentukan secara independen. Hasil tidak boleh disebut bukti tanggal sumber
yang sudah diverifikasi. Lihat `scripts/reference_time_comparison.dart`.

```sh
dart run scripts/analyze_lfnu_parity.dart
python3 scripts/analyze_lfnu_roundup_comparison.py --sunrise-nearest
dart run scripts/analyze_kemenag_parity.dart --json-output build/reference/kemenag.json --output build/reference/kemenag.md
```

Output LFNU baru ditulis ke `build/reference/lfnu/`, bukan menimpa fixture
historis. Script round-up memakai waktu penuh termasuk pecahan detik.

## Oracle dan target F4

Holdout JPL DE421/Skyfield mencakup 32 kombinasi lokasi/tanggal, tujuh event,
dan dua tahun di luar sampel lama. Fixture elevasi terpisah mencakup 24
kombinasi pada 0–3.000 m dengan ambang ufuk yang disamakan dengan engine;
fixture itu tidak memvalidasi rumus ufuk secara independen. Seluruh fixture,
termasuk arsip oracle resolusi detik, memiliki manifest hash.

Target yang disetujui untuk kondisi normal adalah P95 transit 2 detik dan
maksimum 5 detik; event lain P95 10 detik dan maksimum 30 detik. Gate juga
memeriksa ketersediaan dan tanggal pada fixture yang sama. Ini adalah target
rekayasa pada definisi yang cocok, bukan toleransi fikih atau jaminan
observasional. `dart run scripts/check_f4_targets.dart` menjalankan gate.

Hasil awal P95 transit 2,068 detik memakai referensi yang dibulatkan ke detik.
Fixture resolusi lebih tinggi, dengan kasus dan model yang sama, memberikan
1,746 detik; kedua versi dipertahankan, dan tes memeriksa kesetaraan kasus.

## Dataset Jepara dan performa

Dataset baru disimpan utuh di `test/data/reference/lfnu/jepara-2026-2027/`.
Jalankan `python3 scripts/validate_nu_jepara_dataset.py` dan
`dart run scripts/analyze_nu_jepara.dart`. Bulan Januari–April dan September
2027 ditetapkan sebagai holdout sebelum eksperimen; laporan B00 mengukur
baseline keduanya tanpa tuning. Jadwal NU merupakan pembanding publikasi,
bukan pengamatan langsung atau koreksi runtime.

`dart run scripts/benchmark_engine.dart` menghasilkan lima sampel per beban.
Anggaran awal yang disetujui adalah maksimum dari dua kali median atau median
ditambah 5 ms, hanya untuk lingkungan yang sebanding. Gunakan
`scripts/check_performance_budget.dart` dengan konfirmasi lingkungan yang
sebanding. RSS adalah ukuran proses, bukan alokasi per jadwal.

## Batas tersisa

Residual sudut pada waktu hasil engine dapat dihitung terpisah menggunakan
`scripts/analyze_f3_angular_residual.py` dan Skyfield/JPL versi terkunci.
Nilainya diagnostik, bukan gate: batas sudut memerlukan analisis sensitivitas
dan belum disetujui. Pada 32 sampel normal, residual absolut terbesar untuk
terbenam sekitar 35,54 detik busur. Transit dinilai dengan waktu, bukan sebagai
akar ketinggian matahari.

Fixture belum mencakup semua tahun, preset, kondisi grazing, profil refraksi,
dan domain lintang/elevasi. Validasi seluruh metodologi masih perlu dibangun.
Review ahli falak F2 dan integrasi Flutter
untuk notifikasi juga belum selesai. CI baru tersedia sebagai workflow dan
belum dinyatakan berhasil sampai dijalankan di GitHub.
