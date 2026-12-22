# F4 — Solver, topocentric model, dan migrasi

> Catatan fase historis. Model dan metrik di bawah merekam F4, bukan seluruh
> perilaku LFNU pada kandidat terkini.

F4 menerapkan model observer topocentric untuk crossing altitude sebagai default, dengan `SolarObserverModel.geocentricLegacy` tersedia untuk reproduksi hasil historis. Ini perubahan perilaku; tinjau SemVer, jadwal tersimpan, alarm, dan migrasi aplikasi sebelum rilis. Belum ada publikasi, CI GitHub, atau persetujuan ahli falak.

## Model dan solver

Model mempertahankan fondasi koordinat Matahari Meeus, kemudian menghitung koreksi observer dengan persamaan paralaks bergaya [NREL Solar Position Algorithm](https://docs.nrel.gov/docs/fy08osti/34302.pdf), ellipsoid dan pendekatan jarak Bumi–Matahari yang berubah terhadap waktu. Ini bukan implementasi SPA lengkap: kontrak skala waktu, refraksi lokal, uncertainty dan domain tahun/elevasi masih terbatas. Nilai jadwal lembaga tidak dipakai mengoreksi rumus.

Solver memakai bracket dan bisection; saat tanda ujung sama ia memindai interval dan mencari ekstrem sebelum memutuskan ada/tidaknya crossing. Kasus status numerik gagal atau grazing ambigu menghasilkan `StateError`, tidak diam-diam dinyatakan crossing sah. Pencarian ekstrem mengasumsikan bentuk unimodal pada setengah hari; sampling dan oracle terbatas sehingga bukan bukti semua grazing global. Jika transit di bawah horizon, rumus Asar tidak digunakan: hasil fallback ditandai `invalidSolarGeometry`, atau tidak tersedia pada kebijakan ketat.

## Bukti dan keterbatasan

- Baseline geocentric: deck polar 128 event memiliki 0 beda ketersediaan; deck near-grazing 64 event memiliki 3 beda. Model F4 memiliki 0 beda pada kedua deck. Untuk ketiga kasus tersebut, ekstrem dan residual akar Skyfield diperiksa terpisah. Oracle awal memakai sampling satu menit; crossing yang lebih singkat di luar kasus tersebut masih memerlukan pengujian lanjutan.
- Target yang disetujui lulus pada holdout F3 32 lokasi/tanggal dan holdout F4 terpisah 24 lokasi/tanggal. Masing-masing mencakup tujuh event; tidak ada beda tanggal atau ketersediaan pada deck tersebut. P95 transit 1,746 dan 1,506 detik; target 2 detik. Hasil sampel bukan jaminan global.
- Tradeoff F3 holdout, MAE detik baseline → F4: terbit 0,454→0,842; terbenam 1,751→1,065; Fajr 0,450→0,919; Isya 1,675→0,999; Dhuha 0,455→0,941; Asar 3,925→0,936. Jadi hasil tidak membaik merata walaupun gate terpenuhi.
- Jepara 3.656 event: nearest-minute mismatch 1.542→1.547; mixed 102→109; round-up 334→337. Sebanyak 33 tampilan nearest berubah; pergeseran waktu efektif terbesar pada sampel sekitar 0,655451 detik. Dataset hanya menit, sehingga angka ini bukan galat observasi astronomi.
- Bangsri: mixed 64→74 dan semua round-up 249→256 mismatch dari 2.920 nilai. Sumber menit dan asumsi tanggal tetap berlaku.
- Kemenag: 188.705 hari-lokasi, tidak ada data sumber/engine hilang atau beda tanggal menurut asumsi tanggal sumber. Hasil MAE berubah sedikit untuk beberapa event; lihat laporan mentah `doc/audit/f4-production-kemenag.md`. Kesamaan dengan publikasi bukan tujuan tuning.
- Benchmark lokal 365 jadwal median 58,874 ms, di bawah batas awal yang disetujui 84,068 ms pada mesin yang sebanding. Ini bukan jaminan performa universal.

## Kontrak kompatibilitas

```dart
final historical = PrayerTimes(
  date: DateTime.utc(2026, 5, 1),
  coordinates: const Coordinates(-6.2, 106.8),
  calculationParameters: CalculationMethod.indonesian.parameters,
  observerModel: SolarObserverModel.geocentricLegacy,
);
```

Default `SolarObserverModel.topocentric` dapat menggeser detik, microsecond,
menit tampilan dan ketersediaan event dekat polar. Uji historis geocentric
menggunakan mode legacy; fixture lama tidak ditimpa. `PrayerFallbackReason`
menambah `invalidSolarGeometry`, sehingga switch exhaustive harus diperbarui.
Angka F2/F3 tetap merupakan baseline historis, bukan hasil F4. Pemisahan waktu
efektif dan display tetap berlaku. Review kebijakan fallback/Fajr/Isya dan
Sunnah tetap memerlukan ahli falak di fase berikutnya.
