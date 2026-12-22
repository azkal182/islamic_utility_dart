# Calculation Parameters Specification

`PrayerTimes` menyalin map adjustment saat dibuat. Callback Ramadan harus
memberikan hasil yang sama untuk tanggal yang sama selama masa pakai jadwal;
engine dapat memanggilnya untuk beberapa tanggal sebelum dan sesudahnya.
Untuk membatasi rentang timeline dan mencegah overflow, batas gabungan
konservatif adjustment, interval dan offset adalah 10.080 menit (7 hari);
konfigurasi yang melampauinya ditolak. Ini batas teknis, bukan aturan fikih.

Fajr harus memiliki sudut positif. Isya membutuhkan sudut positif atau
interval tetap positif; `CalculationMethod.other.parameters` perlu dilengkapi
sebelum dipakai membuat `PrayerTimes`. Kombinasi interval tetap dengan
`HighLatitudeRule.twilightAngle` dan sudut Isya nol ditolak secara eksplisit.
Pakai `copyWith(clearIshaInterval: true)` dan flag `clear...` lain untuk
menghapus opsi nullable. Pengaturan ulang tersebut dapat mewajibkan sudut
Isya baru sebelum jadwal dapat dibuat.

Dokumen ini mendefinisikan semua parameter yang memengaruhi hasil kalkulasi.

## Parameter Inti

- `method`: preset metode perhitungan.
- `fajrAngle`: sudut matahari untuk Fajr.
- `ishaAngle`: sudut matahari untuk Isha (jika `ishaInterval == 0`).
- `ishaInterval`: menit setelah Maghrib untuk Isha (override angle).
- `maghribAngle`: sudut opsional untuk Maghrib (metode tertentu).
- `madhab`: menentukan panjang bayangan Asr.
- `highLatitudeRule`: aturan porsi malam lintang tinggi.
- `shafaq`: tipe twilight untuk moonsighting evening adjustment.
- `adjustments`: offset menit custom per prayer.
- `methodAdjustments`: offset menit bawaan metode.

## Preset `CalculationMethod`

- `muslimWorldLeague`: fajr 18, isha 17, dhuhr +1
- `egyptian`: fajr 19.5, isha 17.5, dhuhr +1
- `indonesian`: fajr 20, isha 18, dhuhr +1
- `lfnu`: fajr 20, isha 18, dhuha +4.5°, Shafi Asr, dhuhr +1,
  Maghrib Ramadan +1 dan kalibrasi empiris otomatis; lihat penjelasan di bawah.
- `karachi`: fajr 18, isha 18, dhuhr +1
- `ummAlQura`: fajr 18.5, ishaInterval 90
- `qatar`: fajr 18, ishaInterval 90
- `dubai`: fajr/isha 18.2, sunrise -3, dhuhr/asr/maghrib +3
- `kuwait`: fajr 18, isha 17.5
- `moonsightingCommittee`: fajr 18, isha 18, dhuhr +5, maghrib +3
- `singapore`: fajr 20, isha 18, dhuhr +1
- `turkiye`: fajr 18, isha 17, sunrise -7, dhuhr +5, asr +4, maghrib +7
- `tehran`: fajr 17.7, isha 14, maghribAngle 4.5
- `northAmerica`: fajr 15, isha 15, dhuhr +1
- `morocco`: fajr 19, isha 17, sunrise -3, dhuhr +5, maghrib +5
- `other`: custom (0, 0)

## `Madhab` dan Asr

- `shafi` => shadow length 1
- `hanafi` => shadow length 2

Semakin besar shadow length, Asr lebih lambat.

## Elevasi, Dhuha, dan LFNU

`Coordinates` menerima `elevation` dalam meter dan default-nya 0 m. Elevasi
mengoreksi ufuk terbit/terbenam dengan dip ufuk sekitar
`1.76 × sqrt(elevation)` menit busur, ditambahkan ke 50 menit busur untuk
semi-diameter Matahari dan refraksi. Untuk elevasi 64 m, sudutnya sekitar
1°4′ di bawah ufuk, sesuai konfigurasi LFNU yang diberikan.

Preset `lfnu` menghitung Dhuha saat pusat Matahari mencapai +4.5°, bukan
sebagai offset menit dari terbit. Tanpa callback `isRamadanOn`, Ramadan
diperkirakan otomatis dengan `HijriCalendar` metode `calculatedLocal`. Ini
perkiraan, bukan kalender resmi NU. Callback yang diberikan aplikasi tetap
dipakai sebagai sumber tanggal Ramadan dan menggantikan perkiraan. Pada
dataset Bangsri 2026, perkiraan berbeda pada 18 Februari dan 20 Maret; memakai
flag dataset menghasilkan dua selisih jadwal lebih sedikit.

Untuk kesesuaian empiris dengan dataset, Asar memakai deklinasi pada 00 UTC
tanggal matahari terpilih; koreksi efektif Subuh −1 detik (diwariskan Imsak),
Dhuha −2 detik dan Zuhur −1 detik diterapkan sebelum pembulatan.
`precision: false` menggunakan terbit ke menit terdekat dan event lain ke
atas; `precision: true` mempertahankan detik/subdetik setelah koreksi. `currentPrayer`,
`nextPrayer` dan waktu Sunnah memakai waktu efektif yang sudah dikoreksi.
Ini berbeda dari preset sebelum perubahan ini dan bukan klaim metode internal
NU. Data tidak membuktikan kecocokan atau akurasi untuk semua lokasi dan tahun.

Preset ini merekam parameter LFNU yang diberikan untuk acuan Bangsri pada
proyek ini; preset tersebut tidak menyatakan bahwa semua jadwal LFNU selalu
memakai konfigurasi identik. FAQ NU Online yang dijadikan acuan perbandingan
menjelaskan ihtiyath bawaan 0 menit dan pembulatan `round up`, sedangkan
konfigurasi Bangsri yang diberikan ke proyek menyebut Maghrib Ramadan +1
menit. Karena itu, sumber dan kebijakan tampilan harus dicatat saat parity
diukur; jangan menganggap preset ini sebagai implementasi menyeluruh dari
setiap aplikasi atau jadwal LFNU.

### Kebijakan tampilan menit di client

Pada `precision: false`, preset selain LFNU memakai menit terdekat. LFNU
otomatis memakai kebijakan campuran yang dijelaskan di atas. FAQ aplikasi NU
Online menyebut round-up pada semua event; sumber dataset situs dapat memiliki
perilaku berbeda yang belum terverifikasi. `displayRounding` tetap tersedia
sebagai override untuk pengguna yang memang membutuhkannya.

## `HighLatitudeRule`

- `middleOfTheNight`: 1/2 malam
- `seventhOfTheNight`: 1/7 malam
- `twilightAngle`: `fajrAngle/60` dan `ishaAngle/60`

## Night Portions

`nightPortions()` harus mengembalikan:

- `Prayer.fajr -> fraction`
- `Prayer.isha -> fraction`

Fraction dipakai untuk fallback waktu aman saat hour angle tidak stabil.

## Adjustments

Offset akhir tiap prayer:

`finalOffset = adjustments[prayer] + methodAdjustments[prayer]`

Offset diterapkan setelah waktu dasar dihitung, sebelum pembulatan.

## Validasi Parameter (disarankan)

- `fajrAngle >= 0`
- `ishaAngle >= 0`
- `ishaInterval >= 0`
- map adjustments memuat key prayer wajib (`fajr`, `sunrise`, `dhuhr`, `asr`, `maghrib`, `isha`).
