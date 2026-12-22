# Audit cache kalender Hijriah untuk integrasi Flutter

> **Catatan audit sebelum perbaikan:** temuan dan angka di bawah merekam
> baseline lama. Perubahan sesudah audit dan batasnya dijelaskan dalam
> [panduan migrasi cache](../../24-hijri-cache-migration.md).

## Hasil verifikasi setelah perbaikan

- Tes regresi mencakup revisi tanggal maju/mundur, penggantian snapshot pada
  rentang berbeda, isolasi backend/wilayah, metadata stale, request bersamaan,
  kegagalan penyimpanan, serta tutup/buka Hive.
- Pada simulasi yang sama, 31 tanggal yang mencakup dua bulan menghasilkan
  2 request (sebelumnya 31), dua instance dengan objek cache dan backend yang
  sama menghasilkan 1 request (sebelumnya 2), dan tiga pembuatan snapshot
  Ramadan berurutan menghasilkan 1 request (sebelumnya 3).
- Pada satu pengukuran desktop dengan 15 anchor sintetis, Hive menyimpan satu
  snapshot sekitar 4.475 byte untuk masing-masing rentang 31 atau 365 hari;
  hasil lama 132.485 dan 1.559.994 byte. Angka tidak mewakili semua data atau
  perangkat. Hanya rentang terakhir per namespace yang dicache; perpindahan
  rentang jauh dapat menghasilkan cache miss lebih sering.
- Integrasi Flutter pada perangkat, isolasi lintas proses, notifikasi UI dan
  dukungan browser/Flutter web masih terbuka; jangan menyatakan semua skenario
  platform sudah terverifikasi.

Status: investigasi lokal sebelum RC; belum ada perbaikan cache atau pengujian
backend nyata. Temuan menggunakan Dart 3.14.2 di Windows, Hive 2.2.3, serta
backend tiruan. Aplikasi Flutter, perangkat fisik, browser, konsumsi baterai
dan frame time belum diuji. Angka waktu/ukuran di bawah adalah satu contoh
pengukuran sintetis, bukan batas performa untuk pengguna.

## Cara kerja sekarang

- `HijriCalendar()` lokal tidak memerlukan cache atau jaringan.
- `HijriCalendar.withOfficial` menggunakan anchor-first; cache default ada di
  memori dan hanya hidup selama instance terkait. `HiveHijriAnchorCache`
  dapat menyimpan cache secara persisten jika aplikasi membuka dan memakai Box.
  `HiveHijriAdjustmentCache` hanya relevan untuk mode legacy opt-in.
- Lookup official normal mengembalikan anchor cache meski TTL habis, atau
  `local_fallback` jika tidak tersedia, dan menjadwalkan refresh di background.
  `refreshGregorianOfficial*` menunggu request. Rentang mengembalikan cache
  lengkap dan kontinu atau fallback lokal untuk seluruh rentang.
- Cache memakai key tanggal Gregorian per hari, bukan per bulan; setiap key
  menyimpan daftar anchor, ETag/range key dan satu timestamp TTL. Satu refresh
  tanggal mengisi jendela 71 hari. `PrayerTimes.withOfficialHijri` secara
  eksplisit menyegarkan snapshot ±10 hari dan menunggu backend bila disediakan.
- `RamadanCalendar` dan `PrayerTimes` menyimpan snapshot; refresh di background
  tidak otomatis membangun ulang jadwal, notifikasi atau tampilan Flutter.

## Temuan terverifikasi

### P1 — Revisi tanggal anchor dapat mempertahankan hasil lama

`_putAnchorRecords` menggabungkan data lama dan baru menggunakan tanggal
Gregorian sebagai bagian key. Jika awal bulan resmi direvisi pindah tanggal,
anchor lama dan baru untuk bulan yang sama dapat sama-sama tersimpan. Pada
reproduksi fiktif, backend mengubah 1 Ramadan dari 21 ke 20 Maret. Setelah
refresh, lookup 21 Maret masih menghasilkan 1 Ramadan (seharusnya 2 menurut
respons terbaru) dengan `source=cache_anchor` dan `isProvisional=false`.
Lookup rentang yang sama kembali ke seluruh rentang `local_fallback` karena
kontinuitas gagal. Ini bukan klaim tanggal resmi Kemenag; tanggal simulasi
hanya untuk menguji koreksi dan cache. Lihat
[provider](../../../lib/src/calendar_hijri/providers/kemenag_official_hijri_provider.dart).

### P1 — TTL dapat tercampur antarwilayah saat cache dipakai bersama

Key anchor hanya tanggal, sedangkan data beberapa authority/region digabung
dalam satu entri yang berbagi `cachedAt`/TTL. Reproduksi: cache region A sudah
berumur tiga hari; refresh region B memperbarui timestamp entri yang sama.
Hasil A kemudian diperlakukan fresh dan tidak memulai request untuk A. Filter
region tetap dipakai saat memilih anchor; masalah yang terbukti adalah status
kesegaran/refresh, bukan bukti semua nilai antarregion tertukar. Pisahkan juga
namespace lingkungan/backend ketika aplikasi berbagi penyimpanan.

### P1 — Kegagalan tulis Hive tidak dapat ditunggu oleh API cache

`HijriAnchorCache.put` dan `HijriAdjustmentCache.put` bertipe `void`, sementara
implementasi Hive memanggil `box.put` yang menghasilkan `Future` tanpa
menunggu atau menangani hasilnya. Dengan Box tiruan yang mengembalikan error
asynchronous, `put` kembali sukses dan error muncul sebagai unhandled async
error. Risiko hilangnya penyimpanan saat proses berhenti atau disk gagal perlu
diuji pada perangkat; belum dibuktikan terjadi kehilangan data nyata.

### P2 — Request dan penulisan berulang pada banyak layar/tanggal

Pada cache kosong dan backend tertahan secara sengaja:

| Skenario sintetis | Request | Penulisan cache |
|---|---:|---:|
| 31 lookup tanggal yang sama, instance calendar sama | 1 | 71 |
| 31 lookup tanggal berbeda, instance sama | 31 | 2.201 |
| Tanggal sama, dua instance calendar berbagi cache | 2 | — |
| 1 range 31 tanggal | 1 | 31 |
| 3 `PrayerTimes.withOfficialHijri` berurutan dengan cache fresh | 3 | 63 |

Single-flight saat ini berlaku per key dalam satu instance, bukan untuk rentang
yang tumpang tindih atau beberapa instance. `withOfficialHijri` memanggil refresh
eksplisit setiap kali. Di Flutter, panggilan dari `build` atau pembuatan client
per layar dapat memperburuk hal ini. Contoh helper Flutter saat ini membuat
client dan calendar baru per pemanggilan.

### P2 — Biaya duplikasi penyimpanan dan pembacaan

Dalam satu uji Hive desktop dengan **15 anchor sintetis yang sama pada setiap
key**, 31 hari menulis sekitar 132.485 byte dan 365 hari 1.559.994 byte.
Refresh 365 hari kembali sekitar 67 ms, sedangkan `box.flush` selesai sekitar
248 ms sejak awal. Ini satu run dan tidak mengukur Flutter/perangkat; jumlah
anchor dan ukuran respons nyata dapat berbeda. Cache per hari menduplikasi
record dan tidak memiliki kebijakan pembersihan; TTL mengatur refresh, bukan
penghapusan. Lookup rentang juga melakukan banyak `get` dan dekode.

### P2 — UI tidak otomatis mengetahui update/freshness

Hasil cached stale tetap dapat muncul dengan `source=cache_anchor` dan
`isProvisional=false`; metadata tidak menyertakan usia atau status kedaluwarsa.
`isProvisional` menggambarkan validasi tanggal anchor, bukan TTL. Refresh
background tidak menyediakan stream notifikasi dari provider. Widget perlu
memicu pembacaan ulang saat data berubah dan menampilkan status berdasarkan
metadata. Snapshot Ramadan yang sudah dibuat tetap tidak berubah sampai
aplikasi membangun ulang jadwal/alarm.

### P2 — Integrasi lintas platform dan lifecycle perlu diverifikasi

`HttpHijriAdjustmentClient` memakai `dart:io` `HttpClient`, dan tidak
menyediakan metode dispose publik untuk client yang dibuat sendiri. Pengujian
desktop `dart compile js` berhasil, tetapi probe client HTTP yang dijalankan
dengan Node gagal pada operasi platform; itu **bukan** uji Flutter web di
browser. Hive restart diuji dengan menutup box lalu membuka data yang sudah
di-flush pada proses Dart baru: 31 key terbaca offline dengan `cache_anchor`
dan 0 request. Ini belum mencakup penghentian paksa, disk penuh, migrasi,
background isolate, proses ganda, Android/iOS atau web.

## Prioritas tindak lanjut

1. Perbaiki penggantian anchor yang direvisi secara transaksional dan tambah
   tes perubahan tanggal maju/mundur, rollback, serta konsistensi single/range.
2. Isolasi key, TTL dan ETag per backend/authority/region; rancang migrasi
   cache lama dan uji dua lingkungan/wilayah secara bersamaan.
3. Ubah kontrak penyimpanan agar penulisan dapat ditunggu dan error teramati;
   uji flush, restart, write failure dan partial write tanpa merusak data.
4. Coalesce request rentang bertumpang tindih, gunakan cache fresh sebelum
   refresh eksplisit pada jalur UI, dan pakai satu service calendar bersama.
   Tetapkan strategi update UI dan pembaruan snapshot/alarm.
5. Ukur Flutter profile mode pada perangkat dengan cold/warm/offline, 31/365
   hari, beberapa layar, perubahan wilayah, restart/background, data revisi,
   jaringan lambat dan kegagalan disk. Ukur request, ukuran data, frame time,
   memori dan latensi sebelum memilih struktur dan target anggaran performa.

## Reproduksi

```sh
dart run scripts/audit_hijri_cache.dart
dart run scripts/audit_hijri_cache.dart --hive
```

Backend dalam skrip sepenuhnya tiruan. `--hive` membuat direktori unik di
`build/` dan melakukan flush; tidak menghubungi layanan jaringan. Hasil dapat
bervariasi menurut mesin. User akan menjalankan CI GitHub pada tahap akhir.
