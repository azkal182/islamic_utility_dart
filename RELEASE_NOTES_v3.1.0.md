# Release notes 3.1.0

Versi ini menambahkan pilihan agar status waktu salat mengikuti waktu yang
ditampilkan, termasuk pembulatan berdasarkan `precision` atau
`displayRounding`:

```dart
final times = PrayerTimes(
  date: DateTime.utc(2027, 3, 15),
  coordinates: const Coordinates(-6.2, 106.8),
  calculationParameters: CalculationMethod.lfnu.parameters,
  boundary: PrayerTimeBoundary.display,
);
```

Opsi ini memengaruhi `currentPrayer`, `nextPrayer`, dan `nextPrayerDetails`,
termasuk waktu yang dikembalikan. Opsi yang sama dapat digunakan pada
`PrayerTimes.withOfficialHijri` dan diterapkan pada jadwal tanggal berdekatan.

Default tetap `PrayerTimeBoundary.effective` seperti 3.0.1, sehingga pengguna
yang tidak memilih opsi baru mempertahankan perilaku sebelumnya.
`SunnahTimes` tetap menggunakan Maghrib dan Subuh efektif. Pembulatan ke
menit terdekat dapat menempatkan batas tampilan lebih awal daripada waktu
efektif; pilih kebijakan sesuai kebutuhan dan hitung ulang alarm jika diubah.

Validasi Flutter di perangkat, backend live, kompatibilitas Dart minimum dan
validasi global tetap menjadi pekerjaan lanjutan.
