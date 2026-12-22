# Audit pra-rilis kandidat

Status: **belum dinyatakan siap rilis**. Dokumen ini mencatat pemeriksaan
pada working tree, bukan pada commit rilis yang dibekukan. Tidak ada
publikasi atau tag yang dibuat.

## Hasil pemeriksaan

- SDK pemeriksaan: Dart 3.14.2 pada Windows.
- `dart analyze .`: tidak ada isu.
- `dart format --output=none --set-exit-if-changed lib test scripts`: lulus,
  117 file diperiksa.
- `python scripts/check_reference_manifest.py`: 80 file referensi terverifikasi.
- `dart pub publish --dry-run`: validasi menghasilkan satu peringatan karena
  file terlacak masih dimodifikasi; perintah berakhir dengan kode 1. Tidak
  ada publikasi. Arsip yang diusulkan sekitar 9 MB dan memuat fixture, dataset,
  PDF referensi, serta dokumentasi historis. Pastikan isi dan hak distribusi
  dataset memang sesuai sebelum mempublikasikan; jangan menghapus fixture
  tanpa mempertimbangkan reproduksi pengujian dan tautan dokumentasi.
  Dry-run setelah mengecualikan `test/` dan `scripts/` menghasilkan arsip
  sekitar 149 KB. Dataset dan PDF pengujian tidak lagi disertakan dalam arsip
  pub, tetapi tetap tersedia di repositori; file yang tersisa tetap perlu
  ditinjau sebelum publikasi. Perubahan saat itu belum di-commit, sehingga
  dry-run masih melaporkan working tree termodifikasi.
- Suite dan pengujian Flutter tidak dijalankan pada audit ini sesuai permintaan
  pengguna untuk melewati pengujian dan menguji sendiri. Hasil tes dari sesi
  sebelumnya tidak menggantikan validasi pada commit kandidat akhir.

## Hal yang masih terbuka sebelum publikasi

1. `pubspec.yaml` telah disiapkan untuk versi stabil `3.0.0`; versi `2.0.0`
   sudah dipublikasikan. Perubahan belum diterbitkan dan commit rilis belum
   dibekukan.
2. Bekukan commit, lalu jalankan kembali dry-run dan CI. Workflow menggunakan
   lockfile audit dan Dart 3.14.2; pastikan resolusi dan pemeriksaannya lulus
   pada commit tersebut. CI jarak jauh sengaja dijalankan terakhir oleh pengguna.
3. Buktikan resolusi dependency dan kompatibilitas pada Dart minimum 3.11.5;
   lockfile lokal memiliki dependency yang membutuhkan Dart >=3.13.0.
4. Uji integrasi pada aplikasi Flutter target, termasuk migrasi cache lama,
   offline/stale, revisi anchor, kalender yang melintasi bulan Hijriah dan
   pembaruan jadwal/alarm. Client HTTP bawaan memakai `dart:io`; dukungan web
   belum diverifikasi. Backend produksi dan API live juga belum diuji.
5. Validasi global, timezone/Date Line, lintang tinggi, seluruh preset, serta
   batas tahun dan elevasi masih terbuka. Kecocokan dataset NU yang sudah
   dilihat bukan jaminan di luar sampel atau bukti aturan internal NU.

Draf catatan rilis tersedia di [release note 3.0.0](../RELEASE_NOTES_v3.0.0.md).
Perbarui versi, hasil pemeriksaan dan keterbatasan berdasarkan commit final
sebelum menjadikannya pengumuman rilis.
