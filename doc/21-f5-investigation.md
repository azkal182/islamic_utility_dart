# F5 — Investigasi Selisih LFNU & Validasi Kandidat VSOP87D (Terisolasi)

> Catatan fase historis. Angka di bawah merekam eksperimen F5 sebelum
> kalibrasi otomatis LFNU dan integrasi Ramadan kandidat saat ini.

Dokumen ini mencatat hasil investigasi F5 terhadap selisih antara engine F4
(`SolarObserverModel.topocentric`, `CalculationMethod.lfnu`) dan dua dataset
publikasi NU Online, serta validasi kandidat eksperimen VSOP87D yang dibekukan.

- **Status kode produksi (`lib/`):** **Engine F4 dipertahankan.** Tidak ada
  perubahan pada `lib/`. Seluruh eksperimen F5 berjalan terisolasi di `scripts/`
  dan hasilnya tersimpan di `doc/audit/f5/`.
- **Dataset LFNU:**
  - Jepara (web): `test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json`
    (457 hari / 3.656 event; 306 hari diagnostik + 151 hari holdout Jan–Apr & Sep 2027; elevasi 26 m).
  - Bangsri (PDF): `test/data/reference/lfnu/bangsri-2026.json`
    (365 hari / 2.920 event; 2026; elevasi 64 m).
- **Referensi astronomi:**
  - Existing fixtures: `f3-jpl-holdout.json` (32 kasus), `f4-topocentric-holdout.json` (24 kasus),
    `f3-jpl-elevation-diagnostic.json` (24 kasus, 0–3.000 m),
    `f1-civil-transits.json` (72 transit), `f4-polar-oracle.json` (128 event),
    `f4-near-grazing-oracle.json` (64 event), dan `jpl-de421-2026.json`.
  - **Fixture baru (*unseen*):** `f5-unseen-jpl-holdout.json` (40 kasus: 8 lokasi baru dari −54.8° s.d. +64.1°, elevasi 5–3.640 m, 5 tahun baru 1995–2040; dihasilkan via `scripts/generate_f5_unseen_holdout.py` dengan Skyfield 1.55 / JPL DE421).

Perintah reproduksi:

```sh
dart run scripts/analyze_f5_lfnu.dart
dart run scripts/validate_f5_vsop87_candidate.dart
```

---

## 1. Investigasi Selisih F4 pada LFNU (Jepara & Bangsri)

### 1.1 Distribusi residual detik (`effective − source_HH:mm:00`)

- Untuk **Terbit**, sebaran residual F4 jatuh pada `[-29.3s, +30.6s]` (Jepara:
  450/457 dalam `[-30s, +30s)`; Bangsri: 359/365 dalam `[-30s, +30s)`). Pola
  ini konsisten dengan pembulatan ke menit terdekat (`nearest`), bukan `ceil`
  dan bukan `floor`.
- Untuk **7 event lainnya**, sebaran residual jatuh di sekitar `(-60s, 0s]`,
  konsisten dengan pembulatan ke atas (`ceil`).
- Perilaku tampilan pada laman web Jepara dan PDF Bangsri (`jadwalsholat.nu.or.id`)
  berbeda dari keterangan umum FAQ aplikasi NU Online (`app.nu.or.id`) yang
  menyebut pembulatan ke atas untuk seluruh waktu. Kedua aturan pembulatan
  (`diagnostic_up` dan `diagnostic_mixed`) tetap dilaporkan terpisah di bawah.

### 1.2 Model ufuk (terisolasi dari pembulatan)

- Di Jepara (26 m): model dinamis F4 (`−0.982905°`) menghasilkan 7 Terbit
  (`nearest`) + 2 Maghrib (`ceil`) = 9 mismatch; sudut tampilan tetap `−0°59′`
  (`−0.983333°`) menghasilkan 5 + 3 = 8 mismatch (selisih sudut `0.00043°` ≈
  0,1 detik).
- Di Bangsri (64 m): model dinamis F4 (`−1.068000°`) menghasilkan 6 Terbit + 2
  Maghrib = 8 mismatch; sudut tampilan tetap `−1°04′` (`−1.066667°`)
  menghasilkan 9 + 0 = 9 mismatch.
- Alternatif lain (`0 m`, `1.92√h`, base `50.5′`) menghasilkan mismatch jauh
  lebih besar. Model ufuk dinamis F4 sudah konsisten lintas elevasi.

### 1.3 Penyelidikan Asar & perbandingan terhadap JPL DE421

- Pada F4, terdapat 50 selisih Asar di Jepara (28 lebih awal, 22 lebih lambat)
  dan 31 di Bangsri, dengan pola musiman yang berganti tanda saat Matahari
  melintasi lintang lokasi (awal Maret & awal Oktober).
- Saat diuji dengan hipotesis evaluasi deklinasi target Asar pada pukul 00:00
  UTC (`decl_00utc_topo`), selisih Asar turun dari 50→14 (Jepara) dan 31→7
  (Bangsri). **Catatan metodologis:** kecocokan pola ini merupakan hipotesis
  yang konsisten dengan data, **bukan bukti pasti** atas kode internal backend
  NU Online (kemungkinan lain yang menghasilkan pergeseran deklinasi serupa
  belum dapat disingkirkan tanpa akses ke spesifikasi/kode sumber NU).
- Terhadap efemeris independen `jpl-de421-2026.json`, `decl_00utc_topo`
  menghasilkan degradasi astronomi berat (**MAE 63.35s, P95 282.65s, Max
  1000.81s**), sedangkan model F4 saat ini (`current_topo`, deklinasi pada
  transit) mencapai **MAE 0.94s, P95 2.00s, Max 2.18s**. Karena itu, rumus
  Asar F4 **tidak diubah**.

### 1.4 Parameter, Imsak, Zuhur, dan Ramadan

- **Imsak:** pada 100% hari (`457/457` Jepara, `365/365` Bangsri),
  `source_imsak == source_fajr − 10 menit`.
- **Zuhur:** offset `+1 menit` tervalidasi penuh (`5/457` Jepara, `5/365`
  Bangsri; dibanding `452/457` pada `+0m` dan `457/457` pada `+2m`).
- **Maghrib Ramadan:** `+1 menit` menghasilkan `0/30` mismatch di Jepara dan
  `0/30` di Bangsri (vs `30/30` jika `+0m`). Tidak ada pergeseran Ramadan pada
  7 event lainnya.

---

## 2. Validasi Kandidat Terbekukan `f5-vsop87d-3pt-4term-nutation-espenak-dt-v2`

Kandidat dibekukan di `scripts/validate_f5_vsop87_candidate.dart` dan keluaran
reproducible tersimpan di `doc/audit/f5/f5_vsop87_validation.json`.

Perbaikan validator v2:
- **Pemilihan tanggal sipil mandiri:** untuk semua fixture astronomi standar
  dan `f1-civil-transits`, tanggal surya dipilih **tanpa melihat transit oracle**
  (hanya menggunakan `civil_window_utc` / `start_utc..end_utc`). Seluruh fixture
  mencatat `civilWindowMisses = 0`.
- **Skema event wajib eksplisit:** setiap fixture mendeklarasikan `requiredEvents`;
  kunci wajib yang hilang dihitung pada `missing_required_keys` (tidak dilewati
  diam-diam). Seluruh fixture mencatat `missing_required_keys = 0`.

### 2.1 Spesifikasi model (sesuai implementasi aktual)

- **Posisi Matahari:** VSOP87D ringkas untuk bujur heliosentris Bumi (29 suku:
  `L0..L5`) dan lintang heliosentris (6 suku: `B0..B1`), dihitung pada 3 titik
  harian (`jd−1`, `jd`, `jd+1`) dengan interpolasi kuadratik.
- **Nutasi:** pendekatan **4 suku Meeus** (`nutationInLongitude`,
  `nutationInObliquity`), diterapkan konsisten pada bujur Matahari, kemiringan
  ekliptika, dan waktu sideris. (Bukan deret nutasi IAU 1980 penuh.)
- **Aberasi:** `-20.4898″ / R` (bergantung jarak Bumi–Matahari).
- **Skala waktu (`UTC`, `UT1`, `TT`, `ΔT`):**
  - `UTC` didekati sebagai `UT1` (`|UT1 − UTC| ≤ 0.9s` tidak ditabulasi).
  - `TT = UT1 + ΔT` memakai polinomial piecewise Espenak & Meeus (2006) untuk
    `1800–2150+` (tetap berupa aproksimasi piecewise dengan selisih langkah
    kecil `~0.01–0.07s` di batas segmen yang diperiksa: `1859.99→1860.00`:
    `7.566s→7.620s`; `1985.99→1986.00`: `54.863s→54.878s`; `2004.99→2005.00`:
    `64.718s→64.671s`; `2049.99→2050.00`: `92.992s→93.000s`;
    `2149.99→2150.00`: `328.453s→328.480s`, bukan kontinuitas analitik penuh).
- **Koreksi pengamat:** paralaks topocentric dan elipsoid WGS84 bergaya NREL.
- **Batas klaim:** kandidat ini **bukan** implementasi NREL SPA penuh dan hasil
  pada fixture di bawah **tidak** membuktikan akurasi subdetik global untuk
  semua tahun, lokasi, elevasi, atau kondisi atmosfer.

### 2.2 Hasil pada fixture astronomi yang tersedia (tanpa skip diam-diam)

Seluruh event dihitung eksplisit: `ok` (keduanya tersedia), `unavail` (keduanya
tidak tersedia), `miss(O,C)` (beda ketersediaan), `err` (solver gagal/ambigu),
dan `dMis` (beda tanggal).

| Fixture | Event | Total | `ok` | `unavail` | `miss(O,C)` | `err` | `dMis` | Bias (s) | MAE (s) | P95 (s) | Max (s) |
|---|---|---:|---:|---:|---|---:|---:|---:|---:|---:|---:|
| **F3 JPL Holdout** (32 kasus) | transit | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.007 | 0.049 | 0.088 | 0.088 |
| | sunrise | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.027 | 0.060 | 0.089 | 0.092 |
| | sunset | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.028 | 0.059 | 0.090 | 0.093 |
| | asr_shafii | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.015 | 0.052 | 0.078 | 0.081 |
| | fajr_18 | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.033 | 0.062 | 0.094 | 0.097 |
| | isha_17 | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.034 | 0.063 | 0.098 | 0.101 |
| | dhuha_4_5 | 32 | 32 | 0 | 0, 0 | 0 | 0 | +0.025 | 0.059 | 0.087 | 0.090 |
| **F4 Topocentric Holdout** (24 kasus) | transit | 24 | 24 | 0 | 0, 0 | 0 | 0 | +0.056 | 0.066 | 0.152 | 0.155 |
| | sunrise..dhuha (6 event) | 144 | 144 | 0 | 0, 0 | 0 | 0 | +0.065..+0.085 | 0.069..0.086 | ≤0.187 | ≤0.203 |
| **F5 Unseen JPL Holdout** (40 kasus, 1995–2040, 5–3.640 m) | transit | 40 | 40 | 0 | 0, 0 | 0 | 0 | −0.215 | 0.254 | 0.518 | 0.523 |
| | sunrise / sunset | 80 | 80 | 0 | 0, 0 | 0 | 0 | −0.196..−0.191 | 0.243..0.259 | ≤0.529 | ≤0.597 |
| | asr_shafii | 40 | 40 | 0 | 0, 0 | 0 | 0 | −0.206 | 0.248 | 0.510 | 0.537 |
| | fajr_18 / isha_17 | 80 | 70 | 10 | 0, 0 | 0 | 0 | −0.165..−0.157 | 0.226..0.233 | ≤0.498 | ≤0.537 |
| | dhuha_4_5 | 40 | 39 | 1 | 0, 0 | 0 | 0 | −0.202 | 0.264 | 0.568 | 0.583 |
| **F3 Elevation Diagnostic** (24 kasus, 0–3.000 m) | transit / sunrise / sunset | 72 | 72 | 0 | 0, 0 | 0 | 0 | +0.035..+0.058 | 0.035..0.058 | ≤0.087 | ≤0.087 |
| **F1 Civil Transits** (72 kasus) | transit | 72 | 72 | 0 | 0, 0 | 0 | 0 | +0.011 | 0.059 | 0.127 | 0.133 |
| **F4 Polar Oracle** (32 kasus) | 4 event | 128 | 92 | 36 | 0, 0 | 0 | 0 | — | 0.091 | — | 0.286 |
| **F4 Near-Grazing Oracle** (16 kasus) | 4 event | 64 | 28 | 36 | 0, 0 | 0 | 0 | — | 0.255 | — | 2.144 |

### 2.3 Perbandingan LFNU Jepara & Bangsri (seluruh 3 aturan pembulatan terpisah)

Tidak ada event hilang (`unavailable = 0`) maupun beda tanggal (`date_mismatches = 0`)
pada seluruh skenario di bawah.

#### Jepara (457 hari / 3.656 event)

| Varian | `B00_nearest` (Diag / Holdout) | `diagnostic_up` — FAQ App (Diag / Holdout) | `diagnostic_mixed` — Web/PDF (Diag / Holdout) |
|---|---:|---:|---:|
| `F4_baseline_topo` | 1.547 (1.035 / 512) | **337** (207 / 130) | **109** (56 / 53) |
| `F5_vsop87_3pt_topo` | 1.570 (1.048 / 522) | **339** (210 / 129) | **109** (57 / 52) |
| `F5_vsop87_3pt_geo` (diagnostik) | 1.562 (1.045 / 517) | 314 (195 / 119) | 90 (49 / 41) |

#### Bangsri (365 hari / 2.920 event)

| Varian | `B00_nearest` | `diagnostic_up` — FAQ App | `diagnostic_mixed` — Web/PDF |
|---|---:|---:|---:|
| `F4_baseline_topo` | 1.195 | 256 | 74 |
| `F5_vsop87_3pt_topo` | 1.232 | **234** (−22) | **52** (−22) |
| `F5_vsop87_3pt_geo` (diagnostik) | 1.225 | 227 | 51 |

**Catatan interpretasi:** varian `F5_vsop87_3pt_geo` hanya dicatat sebagai uji
sensitivitas paralaks, **bukan** bukti bahwa backend NU Online bersifat
geosentris. Pada Jepara, `F5_vsop87_3pt_topo` praktis setara dengan F4 pada
`diagnostic_up` (339 vs 337) dan `diagnostic_mixed` (109 vs 109); perbaikan
terlihat pada Bangsri (`256→234` pada `diagnostic_up`, `74→52` pada
`diagnostic_mixed`).

**Catatan skala waktu pada fixture unseen 1995–2040:** galat maksimum naik dari
`~0.09–0.20s` (2024–2029) menjadi `~0.52–0.60s` (1995–2040). Pola ini konsisten
dengan kemungkinan kontribusi dari pendekatan `UTC ≈ UT1` (`|UT1 − UTC| ≤ 0.9s`
tidak ditabulasi), di samping faktor lain seperti aproksimasi `ΔT`, nutasi
4-suku, dan pemotongan suku VSOP87D; verifikasi dengan data UT1 yang sesuai masih
diperlukan untuk memastikan kontribusi masing-masing. Seluruh 11 event lintang
tinggi yang tidak tersedia (`unavail`) di Reykjavik / Anchorage / Ushuaia cocok
100% (`miss(O=0, C=0)`), dengan `0` solver error dan `0` beda tanggal sipil.

### 2.4 Benchmark performa terintegrasi (`scripts/benchmark_engine.dart`)

Perbandingan `PrayerTimes` penuh pada mesin yang sama antara `main` (F4) dan
branch eksperimen `exp/f5-vsop87-candidate` (F5 terintegrasi) menunjukkan
pembuatan jadwal lebih cepat pada seluruh workload (terukur ~11–24% lebih cepat
tergantung sesi/mesin; bukan jaminan persentase tetap, karena `radiusAu` kini
diinterpolasi dari 3 titik harian alih-alih dihitung ulang di dalam loop
bisection). Contoh hasil sesi pengukuran pada Windows x64:
- `daily_1000`: F4 `164.53 ms` → F5 `125.13 ms`
- `year_365`: F4 `56.10 ms` → F5 `43.90 ms`
- `locations_1000`: F4 `156.48 ms` → F5 `121.42 ms`
- Peak RSS: setara (`~541 MB`).

### 2.5 Pemeriksaan khusus Terbit, Asar, dan Maghrib Ramadan (F4 vs F5 terintegrasi)

Perbandingan ini memisahkan dua pertanyaan yang berbeda: **kualitas model
astronomi** vs **kesesuaian menit terhadap jadwal publikasi NU**.

1. **Terbit:**
   - Pada skenario `diagnostic_up` (seluruh event dibulatkan ke atas sesuai FAQ
     aplikasi NU Online), Terbit menyumbang **235 / 339** (69.3%) selisih di
     Jepara dan **185 / 234** (79.1%) selisih di Bangsri, seluruhnya +1 menit
     lebih lambat.
   - Pada skenario `diagnostic_mixed` (Terbit ke menit terdekat, lainnya ke
     atas), selisih Terbit turun menjadi **5 / 457** (Jepara) dan **3 / 365**
     (Bangsri).
   - Angka ini menunjukkan bahwa **aturan pembulatan sangat memengaruhi
     kecocokan Terbit**, namun belum cukup bukti untuk memastikan bahwa seluruh
     selisih Terbit semata-mata disebabkan oleh perbedaan aturan web/PDF vs
     aplikasi NU.
2. **Asar (perbandingan per tanggal F4 vs F5):**
   - **Jepara (457 hari):** F4 = 50, F5 = 50, **irisan = 50/50** tanggal yang
     sama (`F4_only = 0`, `F5_only = 0`).
   - **Bangsri (365 hari):** F4 = 31, F5 = 31, **irisan = 30/31** tanggal yang
     sama (`F4_only = 1`: `2026-09-21`; `F5_only = 1`: `2026-12-29`).
   - Upgrade efemeris dari Meeus Ch. 25 ke VSOP87D tidak menurunkan total
     selisih Asar. Hipotesis evaluasi deklinasi pada 00:00 UTC konsisten dengan
     pola musiman, namun tanpa spesifikasi internal NU penyebab pastinya belum
     dapat dipastikan; yang pasti, mengembalikan Asar ke deklinasi 00:00 UTC
     menurunkan akurasi terhadap JPL DE421 secara berat (`<0.1s` → `>63s` MAE).
3. **Maghrib Ramadan Bangsri (dampak yang perlu dicatat):**
   - Pada Jepara (30 hari Ramadan), selisih Maghrib Ramadan tetap **0 / 30**.
   - Pada Bangsri (30 hari Ramadan), selisih Maghrib Ramadan berubah dari
     **0 / 30 (F4)** menjadi **1 / 30 (F5)**: tanggal `2026-03-13` bergeser di
     ambang menit (`17:52:59.587 WIB` → tampil `17:53` vs sumber `17:54`,
     selisih 1 menit). Dampak ini dicatat secara terbuka untuk bahan keputusan.

---

## 3. Status Branch & Pemisahan Dasar Keputusan Adopsi ke `main`

- **Status saat ini:** kandidat F5 tersimpan dalam commit pada branch eksperimen
  `exp/f5-vsop87-candidate`; branch `main` **tetap bertahan di commit F4
  `1a8615f`** sampai peninjauan migrasi dan keputusan penggabungan dilakukan.
- **Perbaikan validator v3 (`scripts/validate_f5_vsop87_candidate.dart`):**
  label engine aktif menggunakan `active_PrayerTimes_topo` beserta
  `active_git_branch`, `active_git_head`, dan `active_engine_source_sha256`.
  Pembanding `F4_meeus_topo_reference` membantu reproduksi dalam satu skrip,
  tetapi karena masih berbagi fungsi pembantu dari codebase aktif, **commit F4
  `1a8615f` pada `main` tetap menjadi baseline historis terpisah yang lebih
  kuat**.
- **Dua dimensi keputusan yang dipisahkan:**
  1. **Model astronomi, regresi & performa:** F5 lebih dekat ke referensi JPL
     DE421 pada seluruh fixture yang diuji (termasuk 40 kasus *unseen*
     1995–2040, elevasi 0–3.640 m, polar, near-grazing), seluruh 158 tes lulus
     (2 live API smoke test dilewati), perbandingan penuh Kemenag SIHAT 2026
     (188.705 jadwal) mencatat **0 date mismatch** dan perubahan MAE/P95 sekitar
     `±0.01` menit dibanding F4 (selisih bawaan terhadap publikasi Kemenag tetap
     ada), serta benchmark `PrayerTimes` lebih cepat ~11–24% tergantung
     sesi/mesin.
  2. **Kesesuaian jadwal NU (masih terbuka):** berdampak campuran (Bangsri
     membaik 256→234 / 74→52, tetapi Maghrib Ramadan Bangsri berubah 0→1/30;
     Jepara 337→339 / 109→109). F5 **tidak** dipresentasikan sebagai solusi yang
     sudah meminimalkan selisih NU; investigasi kecocokan NU tetap dilanjutkan
     terpisah.
  3. **Kompatibilitas & migrasi:** perubahan model astronomi pada mode default
     `SolarObserverModel.topocentric` dapat menggeser jadwal efektif dan
     tampilan menit (termasuk contoh Maghrib Ramadan Bangsri `0→1/30`), sehingga
     tidak ada jaminan kesamaan perilaku 100% terhadap F4 di seluruh cakupan.
     `SolarObserverModel.geocentricLegacy` mempertahankan perilaku geosentris
     lama, **bukan** cara untuk mereproduksi hasil F4 yang memakai topocentric
     (baseline F4 topocentric tersimpan di commit `1a8615f`).
