# Benchmark NU regional — baseline F5

> Hasil historis sebelum kalibrasi LFNU otomatis. Untuk hasil terkini lihat
> `AUTOMATIC_LFNU.md`; skrip baseline mempertahankan sudut dan offset lama.

Delapan lokasi, 457 tanggal per lokasi, delapan nilai per hari (29.248 nilai). Hasil hanya membandingkan jadwal terbitan beresolusi menit; bukan pengukuran astronomi.

Preset LFNU, ufuk dinamis, koordinat/elevasi dan offset masing-masing lokasi, flag Ramadan dari dataset. Nilai sumber dan parameter tidak disetel menggunakan dataset ini. Tanggal sumber diasumsikan tanggal kejadian lokal. Aturan up adalah semua event dibulatkan ke atas; mixed adalah terbit ke menit terdekat, lainnya ke atas, hanya diagnostik. FAQ aplikasi NU menyebut round up tetapi aturan situs asal dataset belum dikonfirmasi identik.

| Lokasi | Elevasi m | Offset | Berbeda up | Berbeda mixed | Berbeda nearest |
|---|---:|---|---:|---:|---:|
| Kota Sabang, Aceh, Indonesia | 21 | +07:00 | 332 | 95 | 1565 |
| Kota Pontianak, Kalimantan Barat, Indonesia | 2 | +07:00 | 312 | 83 | 1528 |
| Kabupaten Tegal, Jawa Tengah, Indonesia | 42 | +07:00 | 310 | 83 | 1519 |
| Kabupaten Wonosobo, Jawa Tengah, Indonesia | 761 | +07:00 | 319 | 95 | 1595 |
| Kota Makassar, Sulawesi Selatan, Indonesia | 8 | +08:00 | 334 | 87 | 1528 |
| Kota Kupang, Nusa Tenggara Timur, Indonesia | 84 | +08:00 | 300 | 76 | 1629 |
| Kota Jayapura, Papua, Indonesia | 51 | +09:00 | 304 | 89 | 1593 |
| Kabupaten Jayawijaya, Papua Pegunungan, Indonesia | 1685 | +09:00 | 285 | 61 | 1557 |

| Event | Nilai | Berbeda up | Berbeda mixed |
|---|---:|---:|---:|
| imsak | 3656 | 74 | 74 |
| fajr | 3656 | 74 | 74 |
| sunrise | 3656 | 1852 | 25 |
| duha | 3656 | 77 | 77 |
| dhuhr | 3656 | 38 | 38 |
| asr | 3656 | 336 | 336 |
| maghrib | 3656 | 14 | 14 |
| isha | 3656 | 31 | 31 |

## Batasan dan reproduksi

- Seluruh tanggal dan semua lokasi dilaporkan sebagai baseline. Karena hasilnya sudah dilihat, dataset ini belum boleh dianggap holdout tersembunyi untuk eksperimen lanjutan.
- Maksimum selisih tampilan adalah satu menit; selisih nol/tidak nol tidak mengukur ketepatan detik. Imsak dan Subuh berkaitan dan tidak independen.
- Tidak ada event hilang atau beda tanggal menurut asumsi tanggal sumber. Offset diperiksa terhadap timezone IANA untuk tanggal dalam dataset.
- Hash JSON/CSV pada manifest pemasok, konsistensi JSON/CSV/gabungan, dan salinan 19 berkas diverifikasi. Hash HTML sumber yang tercatat belum diverifikasi karena HTML asli tidak disediakan.
- Skenario mixed mendekatkan terbit pada seluruh lokasi, tetapi belum membuktikan kebijakan situs NU maupun kausalitas tunggal.

```sh
python scripts/validate_nu_regional_dataset.py
python scripts/check_reference_manifest.py
dart run scripts/analyze_nu_regional.dart build/reference/nu-regional
```

Hasil per event disimpan di accuracy_report.json; details.csv dengan waktu efektif dan selisih tiap skenario dibuat di direktori output saat skrip dijalankan. Hash sumber engine dan skrip tersimpan pada laporan JSON.
