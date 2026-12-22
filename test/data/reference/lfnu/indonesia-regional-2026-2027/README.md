# Dataset pembanding waktu sholat — NU Online Indonesia

Periode 1 Oktober 2026–31 Desember 2027. Dataset baru tidak mencakup Jepara sebelumnya. Setiap lokasi menggunakan skema JSON dan CSV yang sama seperti dataset Jepara (metadata lokasi, parameter, sumber bulanan, dan records).

Total: 8 lokasi, 3656 record lokasi-tanggal, 29248 nilai waktu.

| Lokasi | Latitude | Longitude | Elevasi (m) | Timezone | Sudut efektif (tampilan) | Hari |
|---|---:|---:|---:|---|---|---:|
| Kota Sabang, Aceh, Indonesia | 5.890283 | 95.316098 | 21 | Asia/Jakarta | -0°58′ | 457 |
| Kota Pontianak, Kalimantan Barat, Indonesia | -0.025308 | 109.329248 | 2 | Asia/Pontianak | -0°52′ | 457 |
| Kabupaten Tegal, Jawa Tengah, Indonesia | -6.982182 | 109.136754 | 42 | Asia/Jakarta | -1°1′ | 457 |
| Kabupaten Wonosobo, Jawa Tengah, Indonesia | -7.357502 | 109.910849 | 761 | Asia/Jakarta | -1°39′ | 457 |
| Kota Makassar, Sulawesi Selatan, Indonesia | -5.149777 | 119.433893 | 8 | Asia/Makassar | -0°55′ | 457 |
| Kota Kupang, Nusa Tenggara Timur, Indonesia | -10.168994 | 123.600896 | 84 | Asia/Makassar | -1°6′ | 457 |
| Kota Jayapura, Papua, Indonesia | -2.53253 | 140.72025 | 51 | Asia/Jayapura | -1°3′ | 457 |
| Kabupaten Jayawijaya, Papua Pegunungan, Indonesia | -4.10367 | 138.926811 | 1685 | Asia/Jayapura | -2°2′ | 457 |

## Cara penggunaan
- Gunakan metadata tiap file JSON sebagai konfigurasi input pengujian. Jangan gunakan parameter lokasi Jepara untuk lokasi lain.
- Semua waktu lokal HH:mm, bukan UTC. Flag Ramadan berasal dari kalender yang ditampilkan NU; jadwal sudah mencakup ihtiyath yang dipublikasikan.
- Sudut efektif Terbit/Maghrib adalah nilai tampilan yang telah dikoreksi elevasi, bukan presisi internal. Hindari koreksi dua kali.
- Gunakan mode fixed effective angle dan dynamic horizon sebagai eksperimen yang terpisah.
- File combined_prayer_times.csv menyediakan seluruh record dengan identitas lokasi dan parameter geografis; manifest.json berisi ringkasan, hash, dan kegagalan pengambilan.
- Tidak ada data yang dihitung ulang atau diinterpolasi. Resolusi menit dan hasil kalkulasi eksternal tidak membuktikan akurasi astronomis absolut.
- Dataset tidak mencakup tahun kabisat atau lokasi lintang tinggi global.
