# Progress

## Keputusan (26 Des 2026)
- Kendaraan: **motor** (costing Valhalla `motor_scooter`, tidak masuk tol).
- Wilayah: **paket siap pakai**; polygon bebas (roadmap Phase 2) ditunda.
- Data uji: **Banten** (bounds 105.0,-7.1,106.8,-5.8, perkiraan; verifikasi).
- Unduhan data OSM/planetiler/font (~2,5 GB): **ditunda oleh pemilik proyek**.

## Verifikasi terakhir (di PC, 26 Des 2026)
- `flutter test`: 16/16 lulus. `python -m unittest test_tools` (di `tools/`): 2/2 lulus.
- `dart analyze lib test`: 0 error, 0 warning, 7 info (deprecation `package:flutter/material.dart`).
- `flutter build apk --debug`: berhasil; `libvalhalla-wrapper.so` ikut untuk arm64-v8a, armeabi-v7a, x86_64.
- `flutter build apk --release --split-per-abi`: berhasil (arm64 ~39 MB), dengan aturan R8 untuk Valhalla. Perilaku versi rilis belum diuji.
- Aplikasi **belum pernah dijalankan** di HP atau emulator.

"Lulus (PC)" = lulus unit test di PC, bukan bukti berfungsi di HP.

## Status per fase

| Fase | Acceptance criteria | Status |
|---|---|---|
| 1 | App berjalan di iPhone dan Android | Android: APK terbangun, belum diuji. iOS: belum dibangun (perlu Mac) |
| 1 | GPS tanpa data seluler; posisi update | belum diuji |
| 1 | Peta mengikuti heading | belum diuji |
| 2 | Unduh wilayah, pause/resume | lulus (PC) untuk resume dan checksum; belum diuji di HP |
| 2 | Peta tampil di Airplane Mode | belum diuji (belum ada data peta) |
| 2 | Validasi; paket hilang/rusak dilaporkan | lulus (PC) |
| 3 | Rute tanpa internet/API remote | belum diuji (APK terbangun; belum ada graph) |
| 3 | Cakupan hilang dilaporkan jelas | lulus (PC) untuk logika batas wilayah |
| 4 | Suara Indonesia offline | belum diuji; kalimat dan waktunya lulus (PC) |
| 4 | Reroute offline | deteksi keluar jalur lulus (PC); reroute belum diuji |
| 4 | Speedometer; background | belum diuji |
| 5 | Pencarian offline | lulus (PC) dengan data buatan; belum diuji di HP |
| 5 | Favorit dan riwayat lokal | lulus (PC) untuk penyimpanan; layar belum diuji |
| 6 | Semua butir uji perangkat, baterai, storage | belum diuji, lihat `TESTING.md` |
| 6 | Build rilis / toko | belum dikerjakan, lihat `RELEASE.md` |

## Batasan yang diketahui
- Pipeline data (`DATA.md`): pemotongan wilayah, planetiler, dan graph Valhalla belum pernah dijalankan.
- iOS belum punya jembatan mesin rute.
- Rute tidak bisa melintasi dua paket wilayah; peta menampilkan satu wilayah sekaligus.
- "Mulai" hanya aktif bila asal = posisi sekarang; asal manual hanya untuk pratinjau.
- Unduhan berhenti bila app ditutup sistem; file parsial disimpan dan bisa dilanjutkan.
- Map matching berupa penempelan ke garis rute, bukan map matching jaringan jalan.
- Ditunda: polygon bebas, elevasi, pilihan bahasa (hanya Indonesia).

## Catatan lingkungan PC ini
- Flutter 3.50.4 di `C:\Users\USER\develop\flutter` (belum ada di PATH).
- Drive E: tidak merespons dan membuat Gradle macet; diatasi dengan `org.gradle.vfs.watch=false`.
- Build pertama memakan ~40 menit (unduhan dependensi dan NDK).
- Proyek berada di OneDrive; bila build gagal karena file terkunci, jeda sinkronisasi.
