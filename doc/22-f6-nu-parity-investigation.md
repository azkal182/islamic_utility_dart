# Investigasi Kesesuaian Jadwal NU pada Baseline F5 (`0133e93`)

> Catatan eksperimen historis pada baseline yang disebut di judul; bukan
> kontrak LFNU terkini atau penyelesaian seluruh validasi global F6.

Dokumen ini mencatat **investigasi khusus kesesuaian jadwal NU Online** (Jepara
457 hari & Bangsri 365 hari) menggunakan engine F5 yang sudah digabung ke
`main` (`0133e93`) sebagai baseline baru.

- **Batasan cakupan:** laporan ini merupakan investigasi khusus kesesuaian NU,
  **bukan** penyelesaian seluruh fase F6 dalam proposal audit (validasi global
  Date Line, zona waktu, semua preset, kondisi ekstrem, dan performa global
  tetap menjadi cakupan terpisah).
- **Status kode produksi (`lib/`):** tidak ada perubahan pada `lib/` yang
  direkomendasikan dari hasil ini. Seluruh eksperimen dijalankan terisolasi
  melalui `scripts/analyze_f6_nu_parity.dart`, dengan keluaran mentah di
  `doc/audit/f6/f6_nu_parity_report.json`,
  `doc/audit/f6/jepara_f5_detailed.csv`, dan
  `doc/audit/f6/bangsri_f5_detailed.csv`.
- **Catatan holdout:** periode holdout Jepara (Jan–Apr & Sep 2027) turut
  ditampilkan dalam hasil eksplorasi ini; jika hasil ini dipakai untuk memilih
  varian baru di tahap berikutnya, diperlukan data uji baru (*unseen*) untuk
  konfirmasi.
- **Konvensi pelaporan:** seluruh hasil dibandingkan pada dua aturan tampilan
  secara terpisah:
  - **`up`** (`diagnostic_up`): seluruh event dibulatkan ke atas (`upToMinute`,
    sesuai keterangan FAQ aplikasi NU Online).
  - **`mixed`** (`diagnostic_mixed`): Terbit dibulatkan ke menit terdekat
    (`nearestMinute`), 7 event lain dibulatkan ke atas (`upToMinute`).

```sh
dart run scripts/analyze_f6_nu_parity.dart
```

---

## 1. Terbit & Eksperimen Model Ufuk (Terisolasi)

### Jepara (457 hari: 306 diagnostik / 151 holdout; elevasi 26 m; tampilan NU `−0°59′`)

| Model Ufuk | Sudut Efektif | Terbit `up` (Diag / Holdout) | Terbit `mixed` (Diag / Holdout) | Maghrib `up` & `mixed` (Diag / Holdout, Ram) | Median Residual (SR / MG) |
|---|---:|---:|---:|---:|---|
| **`H02_dynamic_1.76` (F5 baseline)** | **−0.982905°** | **235** (155 / 80) | **5** (2 / 3) | **7** (7 / 0, Ram 0) | +0.64s / −32.08s |
| `H01_fixed_display` (`−0°59′`) | −0.983333° | 234 (154 / 80) | 1 (1 / 0) | 7 (7 / 0, Ram 0) | +0.53s / −31.96s |
| `H03_zero_elev` (0 m) | −0.833333° | 457 (307 / 150) | 298 (196 / 102) | 311 (218 / 93, Ram 20) | +38.57s / −70.00s |
| `H04_display_low` (−0.5′) | −0.991667° | 217 (145 / 72) | 18 (11 / 7) | 22 (16 / 6, Ram 0) | −1.61s / −29.78s |
| `H04_display_high` (+0.5′) | −0.975000° | 249 (161 / 88) | 25 (16 / 9) | 19 (14 / 5, Ram 2) | +2.60s / −34.07s |
| `H05_dip_1.92` (`1.92√h`) | −0.996502° | 206 (138 / 68) | 30 (19 / 11) | 32 (24 / 8, Ram 0) | −2.87s / −28.57s |
| `H06_base50.5_dip1.76` | −0.991238° | 217 (145 / 72) | 17 (10 / 7) | 21 (15 / 6, Ram 0) | −1.51s / −29.89s |

### Bangsri (365 hari; elevasi 64 m; tampilan NU `−1°04′`)

| Model Ufuk | Sudut Efektif | Terbit `up` | Terbit `mixed` | Maghrib `up` & `mixed` (Ram) | Median Residual (SR / MG) |
|---|---:|---:|---:|---:|---|
| **`H02_dynamic_1.76` (F5 baseline)** | **−1.068000°** | **185** | **3** | **4** (Ram 1) | +0.10s / −30.21s |
| `H01_fixed_display` (`−1°04′`) | −1.066667° | 185 | 2 | 5 (Ram 1) | +0.43s / −30.56s |
| `H03_zero_elev` (0 m) | −0.833333° | 365 | 362 | 357 (Ram 30) | +59.93s / −90.20s |
| `H04_display_low` (−0.5′) | −1.075000° | 174 | 9 | 11 (Ram 0) | −1.62s / −28.39s |
| `H04_display_high` (+0.5′) | −1.058333° | 196 | 15 | 22 (Ram 3) | +2.56s / −32.73s |
| `H05_dip_1.92` (`1.92√h`) | −1.089333° | 155 | 36 | 32 (Ram 0) | −5.27s / −24.72s |
| `H06_base50.5_dip1.76` | −1.076333° | 174 | 9 | 15 (Ram 0) | −1.95s / −28.04s |

**Temuan Terbit & Ufuk:**
- Pada baseline F5, perbedaan terbesar Terbit tetap berada pada pilihan
  pembulatan (`up`: 235 Jepara / 185 Bangsri vs `mixed`: 5 Jepara / 3 Bangsri).
- `H01_fixed_display` hanya berbeda ~0.1–0.3 detik dari `H02_dynamic_1.76`
  (di Bangsri total SR+MG sama-sama 7 pada `mixed` dan 189–190 pada `up`; di
  Jepara 8 vs 12 pada `mixed` dan 241 vs 242 pada `up`). Semua model dip
  alternatif (`1.92√h`, `base 50.5′`, `0 m`) jauh lebih buruk. Tidak ada dasar
  mengganti model ufuk dinamis F5 ke sudut tetap.

---

## 2. Asar — Pergeseran Mentah F4 vs F5 & Uji Definisi

### 2.1 Pergeseran waktu efektif mentah (`F5 − F4`) pada Asar
- **Jepara (457 hari):** `min = −1.106s`, `p50 = −0.327s`, `max = +0.742s` (mean `−0.330s`).
- **Bangsri (365 hari):** `min = −2.238s`, `p50 = −0.597s`, `max = +0.742s` (mean `−0.666s`).

### 2.2 Uji 8 varian definisi & waktu evaluasi Asar (Jepara, Bangsri, dan JPL DE421 F3 Holdout 32 kasus)

*(Catatan: untuk Asar, aturan `up` dan `mixed` identik karena keduanya memakai `upToMinute`.)*

| Varian Asar | Jepara Mismatch (Diag / Holdout) | Bangsri Mismatch | JPL F3 Holdout MAE / P95 / Max |
|---|---:|---:|---:|
| **`F5_transit_decl` (F5 baseline)** | **50** (21 / 29) `[E28/L22]` | **31** `[E15/L16]` | **0.052s / 0.078s / 0.081s** |
| `F5_topo_transit_alt` | 51 (21 / 30) `[E28/L23]` | 31 `[E15/L16]` | 0.158s / 0.388s / 0.491s |
| `F5_iter_decl` (δ saat Asar) | 82 (39 / 43) `[E36/L46]` | 45 `[E26/L19]` | 4.873s / 6.442s / 7.396s |
| `F5_refraction_bennett` | 61 (35 / 26) `[E7/L54]` | 34 `[E5/L29]` | 8.275s / 18.282s / 19.851s |
| `F5_classic_single_pass_transit` | 66 (28 / 38) `[E30/L36]` | 34 `[E17/L17]` | 5.241s / 11.991s / 12.682s |
| `F5_decl_00wib` (δ 00:00 WIB) | 52 (33 / 19) `[E28/L24]` | 57 `[E30/L27]` | 20.808s / 46.922s / 49.189s |
| `F5_decl_12utc` (δ 12:00 UTC) | 127 (64 / 63) `[E57/L70]` | 71 `[E41/L30]` | 9.386s / 22.635s / 25.486s |
| `F5_decl_00utc` (δ 00:00 UTC) | 15 (9 / 6) `[E12/L3]` | 9 `[E4/L5]` | **10.389s / 31.886s / 32.698s** |

**Temuan Asar:**
- Seluruh alternatif berbasis fisika/iterasi (`iter_decl`, `refraction_bennett`,
  `classic_single_pass_transit`, `decl_00wib`, `decl_12utc`) menghasilkan lebih
  banyak selisih pada kedua dataset NU **sekaligus** lebih jauh dari oracle
  Asar JPL F3 Holdout.
- Hanya `F5_decl_00utc` yang menurunkan selisih NU pada sampel (`50→15` Jepara,
  `31→9` Bangsri), tetapi menyimpang jauh dari **definisi oracle Asar yang
  digunakan** (deklinasi tampak pada transit, faktor bayangan 1, elevasi
  topocentric tanpa refraksi: MAE `0.052s → 10.389s`, Max `0.081s → 32.698s`).
  Hasil ini menjadi alasan yang cukup untuk belum mengadopsi `F5_decl_00utc`,
  tetapi belum membuktikan rumus internal NU maupun menyelesaikan perbedaan
  definisi Asar antar-metode. `F5_transit_decl` tetap dipertahankan.

---

## 3. Sisa Selisih (Subuh, Imsak, Dhuha, Zuhur, Maghrib Ramadan, Isya)

### 3.1 Urutan offset vs pembulatan & refraksi Dhuha
- **Urutan `offset-then-round` vs `round-then-offset`** untuk Imsak (−10m),
  Zuhur (+1m), dan Maghrib Ramadan (+1m): **0 perbedaan** pada seluruh 457 hari
  Jepara dan 365 hari Bangsri.
- **Dhuha `+4.5°` dengan refraksi Bennett (~10.7′):** varian Bennett yang diuji
  menghasilkan lebih banyak selisih pada dua dataset ini (**329/457** di Jepara
  dan **247/365** di Bangsri); hal ini belum membuktikan apakah acuan NU pasti
  menggunakan sudut geometris tanpa refraksi.

### 3.2 Dampak pemotongan subdetik (`whole_sec_trunc`) vs subdetik penuh (`subsec_exact`)

#### Jepara (457 hari)

| Mode | Total (Diag / Holdout) | imsak | fajr | sunrise | duha | dhuhr | asr | maghrib | isha |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `subsec_exact` + **`up`** | **339** (210 / 129) | 11 | 11 | 235 | 14 | 4 | 50 | 7 | 7 |
| `subsec_exact` + **`mixed`** | **109** (57 / 52) | 11 | 11 | 5 | 14 | 4 | 50 | 7 | 7 |
| `whole_sec_trunc` + **`up`** | 300 (190 / 110) | 1 | 1 | 225 | 4 | 4 | 49 | 10 | 6 |
| `whole_sec_trunc` + **`mixed`** | 80 (43 / 37) | 1 | 1 | 5 | 4 | 4 | 49 | 10 | 6 |

#### Bangsri (365 hari)

| Mode | Total | imsak | fajr | sunrise | duha | dhuhr | asr | maghrib | isha |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `subsec_exact` + **`up`** | **234** | 2 | 2 | 185 | 5 | 2 | 31 | 4 | 3 |
| `subsec_exact` + **`mixed`** | **52** | 2 | 2 | 3 | 5 | 2 | 31 | 4 | 3 |
| `whole_sec_trunc` + **`up`** | 231 | 0 | 0 | 178 | 1 | 6 | 33 | 9 | 4 |
| `whole_sec_trunc` + **`mixed`** | 56 | 0 | 0 | 3 | 1 | 6 | 33 | 9 | 4 |

**Temuan sisa selisih:**
- Memotong pecahan detik sebelum `ceil` menurunkan selisih Jepara (`339→300`
  pada `up`, `109→80` pada `mixed`), tetapi pada Bangsri menaikkan selisih
  `mixed` (`52→56`) dan membalik Zuhur/Maghrib menjadi *early* (`dhuhr 2→6`,
  `maghrib 4→9`). Tidak ada dasar metodologis untuk mengubah kontrak presisi
  F2 di `lib/`.

---

## 4. Kesimpulan & Keputusan Produksi

- **Belum ada perubahan kode produksi (`lib/`) yang direkomendasikan dari hasil
  investigasi ini.** Eksperimen menunjukkan pembulatan sangat memengaruhi
  kecocokan Terbit, sementara alternatif seperti Asar `00:00 UTC`, sudut ufuk
  tetap `H01`, dan pemotongan subdetik memperburuk kecocokan terhadap definisi
  oracle yang digunakan atau tidak konsisten lintas dua lokasi.
- Pengurangan selisih Terbit tetap dapat diatur di lapisan presentasi klien
  melalui `displayRounding`, bergantung pada target tampilan yang ingin
  diikuti (`up` vs `mixed`).
- **Langkah lanjutan:** investigasi kesesuaian NU tetap berlanjut secara
  terpisah (dengan kebutuhan data uji baru jika varian lanjutan dipilih), dan
  cakupan validasi global F6 dalam proposal audit tetap belum dinyatakan
  selesai.
