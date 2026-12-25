# Membuat paket wilayah

Status: skrip sudah ditulis; bagian yang butuh data unduhan **belum pernah dijalankan**.
Yang sudah diuji hanya indeks pencarian dan pengemasan (`cd tools; python -m unittest test_tools`).

## Bahan (~2,5 GB)
- `data/java-latest.osm.pbf` — https://download.geofabrik.de/asia/indonesia/java/java-latest.osm.pbf
- `data/planetiler.jar` — rilis resmi github.com/onthegomap/planetiler
- `data/fonts/Noto Sans Regular/*.pbf` — rilis github.com/openmaptiles/fonts
- Java 21 di PATH (tersedia di `C:\Program Files\Java\jdk-21\bin`)

## Langkah
```powershell
python -m venv tools\.venv
tools\.venv\Scripts\pip install -r tools\requirements.txt
tools\.venv\Scripts\python tools\build_region.py --pbf data\java-latest.osm.pbf --region-id banten --name Banten --bounds 105.0,-7.1,106.8,-5.8 --planetiler data\planetiler.jar --fonts data\fonts --out dist
```

## Mengirim ke HP (kabel USB, debugging aktif)
```powershell
python tools\serve.py dist
adb reverse tcp:8000 tcp:8000
```
Di aplikasi: Peta offline > alamat katalog `http://127.0.0.1:8000/catalog.json`.

## Yang perlu diperiksa saat pertama kali
- Valhalla pembuat graph (3.9.3) berbeda patch dengan engine di app (3.9.2). Pastikan rute bisa dihitung.
- Batas Banten di atas perkiraan; cek bahwa Cilegon sampai Tangerang tercakup.
- Lisensi: data © OpenStreetMap contributors (ODbL), skema tile © OpenMapTiles.
- Distribusi paket ke pengguna butuh hosting file statis yang mendukung HTTP Range.
