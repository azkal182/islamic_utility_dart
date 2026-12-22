# Timezone and DateTime Contract

Dokumen ini wajib dipatuhi agar hasil tidak meleset karena mismatch timezone/tanggal.

## Prinsip Utama

- Engine menyimpan output sebagai `DateTime` UTC.
- Layer presentasi yang mengubah ke local timezone (`TZDateTime.from(...)`).
- Input `date` merepresentasikan tanggal lokal lokasi target perhitungan.

## Batas hari sipil untuk lokasi global

Untuk lokasi di dekat Date Line atau dengan zona waktu yang jauh dari zona
berdasarkan bujur, sediakan `civilDayWindow` kepada `PrayerTimes`. Callback
ini menerima label tanggal sipil (komponen tahun, bulan, hari; ditandai UTC)
dan harus mengembalikan awal inklusif serta akhir eksklusif hari tersebut dalam
UTC. Aplikasi sebaiknya menghitung setiap batas melalui database zona IANA;
callback juga dipanggil untuk tanggal sebelum dan sesudah tanggal awal. Hari
23 atau 25 jam pada transisi DST harus memakai dua batas yang benar, bukan
selalu menambahkan 24 jam.

Contoh sederhana khusus WIB (tidak memiliki DST):

```dart
CivilDayWindow jakartaDay(DateTime date) => CivilDayWindow(
  start: date.subtract(const Duration(hours: 7)),
  end: date.add(const Duration(hours: 17)),
);

final times = PrayerTimes(
  date: DateTime.utc(2026, 5, 1), // label tanggal lokal
  coordinates: const Coordinates(-6.2, 106.8),
  calculationParameters: CalculationMethod.indonesian.parameters,
  civilDayWindow: jakartaDay,
);
```

Window harus berisi tepat satu transit matahari; window yang tidak valid
ditolak dengan `ArgumentError`. Window hari yang bersebelahan harus menyambung;
awal window berada dalam 24 jam dari label tanggal UTC dan durasinya maksimal
48 jam. Callback harus deterministik untuk tanggal yang sama sepanjang masa
pakai jadwal; lookup dapat meminta beberapa hari sebelum atau sesudahnya.
Tanpa callback, cara lama tetap tersedia,
tetapi tidak dapat menyimpulkan tanggal sipil global dari koordinat saja.
Untuk `currentPrayer` dan `nextPrayerDetails`, tetap berikan `locationDate`
yang sesuai dengan instant yang sedang diperiksa.

`NextPrayerDetails.ownerDate` adalah tanggal pemilik jadwal dalam label UTC
midnight. `isNextDay` bernilai true jika pemilik jadwal setelah `locationDate`;
dengan adjustment besar, pemiliknya bisa lebih dari satu hari setelahnya.
Pada waktu event yang sama, kandidat next dipilih menurut tanggal pemilik lalu
urutan `Prayer`; current mengambil kandidat terakhir pada urutan tersebut.

## Aturan Operasional

- Saat menghitung jadwal harian, gunakan date yang sudah dikaitkan timezone lokasi (misalnya `tz.TZDateTime(location, yyyy, mm, dd)`).
- Jangan campur `DateTime.now()` sistem dengan jadwal untuk timezone berbeda tanpa konversi.
- `currentPrayer(date: ...)` dan `nextPrayer(date: ...)` harus menerima waktu referensi yang konsisten timezone-nya dengan konteks jadwal.

## Anti-Pattern

- Membuat `PrayerTimes` untuk lokasi A, lalu memanggil `nextPrayer()` tanpa argumen ketika device berada di timezone B.
- Memakai UTC date untuk konstruksi, tapi membandingkan current/next dengan local time mentah.

## Rounding Contract

- `precision: true` -> waktu tampilan tidak dibulatkan dan dapat memiliki pecahan detik.
- `precision: false` -> menit terdekat, kecuali LFNU menggunakan menit terdekat
  untuk terbit dan round-up untuk event lainnya; `displayRounding` dapat
  memilih kebijakan per event.
- `currentPrayer`, `nextPrayerDetails` dan `SunnahTimes` memakai waktu efektif sebelum pembulatan tampilan. Resolusi subdetik bukan klaim akurasi pengamatan subdetik.

## Checklist Integrasi Aplikasi

- Pastikan timezone lokasi diketahui.
- Bangun `PrayerTimes` untuk tanggal di timezone lokasi.
- Untuk current/next real-time, selalu kirim `date` eksplisit ke fungsi utility.
