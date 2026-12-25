# Persiapan rilis

## Belum selesai
- Tanda tangan rilis: `android/app/build.gradle.kts` masih memakai kunci debug.
  Keystore harus dibuat dan disimpan oleh pemilik proyek, jangan masuk Git.
- `applicationId` (`id.offlinenavigator.offline_navigator`) harus diputuskan sebelum unggah pertama.
- Ikon dan nama toko aplikasi.
- Hosting paket wilayah dan alamat katalog bawaan (HTTPS).
- Play Console: deklarasi foreground service lokasi.
- iOS: jembatan Valhalla di Swift dan build di Mac.

## Privasi (bahan disclosure)
- Lokasi dipakai hanya di perangkat untuk posisi, rute, dan panduan.
- Riwayat menyimpan waktu, tujuan, dan jarak; bukan jejak titik. Bisa dihapus di aplikasi.
- Backup cloud Android dimatikan (`allowBackup=false`).
- Internet dipakai hanya untuk katalog dan unduhan paket.
- Layanan suara memakai mesin Text-to-speech bawaan HP; pastikan data suara Indonesia offline terpasang.
