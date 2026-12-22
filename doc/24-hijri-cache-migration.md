# Cache Hijriah: penggunaan dan migrasi 3.0.0

Perubahan ini disertakan dalam versi 3.0.0. Kalender lokal tetap bekerja offline
tanpa cache atau backend. Backend Hijriah hanya digunakan saat aplikasi
mengonfigurasinya; implementasi anchor untuk klien bawaan adalah cache-first.

## Perubahan untuk pengguna Flutter

1. Inisialisasi dan buka Hive box sekali di awal aplikasi, lalu gunakan kembali
   satu instance `HijriCalendar` dan `HiveHijriAnchorCache` pada beberapa layar.
   Jangan membuat client atau memanggil refresh secara berulang dari `build()`.
2. Cache official kini memisahkan sumber backend, authority dan region.
   Namespace otomatis untuk `HttpHijriAdjustmentClient` memakai alamat backend
   dan kode negara, tanpa API key. Jika satu URL memiliki dataset berbeda per
   akun/token, berikan `cacheNamespace` berbeda dan stabil untuk tiap dataset;
   jangan memasukkan token atau informasi rahasia ke namespace.
3. Cache kunci harian dari versi lama tidak dibaca sebagai snapshot baru karena
   asal dan kesegarannya tidak dapat diverifikasi. Data lama tidak dihapus
   otomatis. Saat upgrade offline, hasil bisa menjadi `local_fallback` dan
   provisional sampai koneksi memungkinkan refresh. Jangan hapus box yang
   mungkin dipakai aplikasi untuk data lain.
4. Snapshot anchor hanya menyimpan **rentang terakhir per namespace**. Rentang
   di luar snapshot dianggap tidak tersedia dalam cache dan mungkin memicu
   refresh atau fallback. Ini mencegah anchor lama muncul setelah revisi, dengan
   trade-off lebih banyak cache miss saat berpindah ke rentang yang jauh.
5. `HijriResultMeta.cacheIsStale` dan `cacheUpdatedAt` menginformasikan
   kesegaran jika hasil berasal dari cache; `isProvisional` adalah status
   validasi Hijriah dan berbeda dari TTL. Nilai freshness dapat `null` pada
   hasil yang bukan dari anchor cache.
6. Setelah update resmi, aplikasi perlu membaca ulang hasil dan membangun ulang
   `PrayerTimes` serta alarm. `RamadanCalendar` adalah snapshot immutable;
   belum ada stream notifikasi perubahan bawaan.

```dart
// Inisialisasi Hive dan buka box di layer aplikasi terlebih dahulu.
final anchorCache = HiveHijriAnchorCache(anchorBox);
final client = HttpHijriAdjustmentClient(baseUrl: apiBaseUrl, apiKey: apiKey);
final calendar = HijriCalendar.withOfficial(
  adjustmentClient: client,
  anchorCache: anchorCache,
  // Hanya jika satu endpoint melayani dataset berbeda per akun:
  cacheNamespace: 'produksi-dataset-nasional',
);

final result = await calendar.fromGregorianOfficial(DateTime.utc(2027, 3, 15));
final stale = result.meta.cacheIsStale; // null jika bukan dari anchor cache
final provisional = result.meta.isProvisional;
```

`fromGregorianOfficial` dan `fromGregorianOfficialRange` mengembalikan cache
atau fallback segera dan dapat menjadwalkan refresh latar belakang. Gunakan
`refreshGregorianOfficial`/`refreshGregorianOfficialRange` bila perlu menunggu
refresh. `PrayerTimes.withOfficialHijri` sekarang memakai cache lengkap yang
masih fresh terlebih dahulu, lalu refresh bila diperlukan. Ia menyiapkan
tanggal ±10 hari; untuk rentang lain buat `RamadanCalendar.prepare` sendiri.

## Migrasi implementasi cache kustom

- `HijriAnchorCache.put` dan `HijriAdjustmentCache.put` kini mengembalikan
  `Future<void>`; caller harus `await` agar kegagalan terlihat.
- Implementasi anchor untuk `HijriCalendar.withOfficial` harus juga memenuhi
  `ScopedHijriAnchorCache`, termasuk menyimpan snapshot secara atomik untuk
  namespace dan rentang yang diberikan. Operasi `putRangeScoped` harus
  menggantikan snapshot sebelumnya, bukan menggabungkan tanggal lama yang
  direvisi. Kegagalan tulis pada refresh anchor eksplisit dibungkus sebagai
  `HijriCacheException`.
- `ScopedHijriAdjustmentCache` tersedia untuk isolasi mode legacy. Namespace
  stabil disarankan untuk semua penyimpanan persisten dengan client kustom;
  cache Hive + client non-HTTP mewajibkan `cacheNamespace` eksplisit.
- Cache yang dipakai bersama oleh beberapa instance sebaiknya memakai **objek
  cache yang sama** untuk menyatukan refresh tanggal dalam bulan yang sama.
  Penggabungan request antar-isolate atau proses belum disediakan.

## Batas dan uji

Revisi tanggal anchor, 304, cache stale, kegagalan tulis, isolasi sumber,
request serentak, serta tutup/buka Hive telah diuji dengan backend tiruan di
Dart desktop. Ini belum membuktikan perilaku pada Flutter Android/iOS/web,
background isolate, penghentian paksa, disk penuh sesungguhnya, atau backend
produksi. Client HTTP bawaan menggunakan `dart:io`; dukungan Flutter web
belum diverifikasi dan memerlukan implementasi client yang sesuai platform.
