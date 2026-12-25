# OFFLINE NAVIGATOR
## Project Roadmap & Production Development Plan

**Project:** Offline GPS Navigation Application  
**Platform:** iOS & Android  
**Target Device:** iPhone and Android smartphones  
**Primary Mode:** Fully Offline Navigation  
**Map Data:** OpenStreetMap (OSM)  
**Development Framework:** Flutter / Dart  
**Project Status:** Planning

---

# 1. PROJECT VISION

Membangun aplikasi navigasi kendaraan yang dapat digunakan tanpa koneksi internet maupun sinyal seluler.

Aplikasi harus mampu:
- Menampilkan posisi kendaraan secara real-time menggunakan GPS.
- Menampilkan peta offline.
- Mencari alamat dan lokasi tanpa internet.
- Menghitung rute perjalanan secara offline.
- Memberikan instruksi navigasi suara.
- Menghitung ulang rute secara otomatis ketika kendaraan keluar jalur.
- Menyediakan alternatif rute.
- Menyimpan lokasi favorit dan riwayat perjalanan.
- Menampilkan kecepatan kendaraan berdasarkan GPS.
- Menghindari jalan kecil sesuai preferensi pengguna.

## Main Objective

**100% Core Navigation Functionality Without Internet Connection.**

Internet hanya diperlukan untuk mengunduh dan memperbarui data peta.

---

# 2. PRODUCT FEATURES

## 2.1 Core Features

| Feature | Description | Priority |
|---|---|---|
| Offline Map | Menampilkan peta tanpa internet | Critical |
| GPS Tracking | Menampilkan posisi real-time | Critical |
| Offline Search | Pencarian alamat dan POI lokal | Critical |
| Offline Routing | Menghitung rute tanpa internet | Critical |
| Voice Navigation | Instruksi arah melalui suara | Critical |
| Auto Rerouting | Menghitung ulang rute otomatis | Critical |
| Alternative Routes | Menyediakan pilihan rute | High |
| Speedometer | Menampilkan kecepatan GPS | High |
| Saved Places | Menyimpan lokasi favorit | High |
| Trip History | Menyimpan riwayat perjalanan | Medium |
| Road Preference | Menghindari jalan kecil | High |
| Elevation Profile | Informasi elevasi perjalanan | Medium |

## 2.2 Additional Features

- Pilihan mode Fastest Route.
- Pilihan mode Main Road.
- Pilihan mode Easy Driving.
- Informasi jarak dan estimasi waktu.
- Kompas dan orientasi peta.
- Mode siang dan malam.
- Pengaturan satuan km/jam.
- Manajemen penyimpanan peta offline.
- Penghapusan dan pembaruan wilayah peta.

---

# 3. TECHNOLOGY STACK

| Component | Technology | Function |
|---|---|---|
| Mobile Framework | Flutter | Cross-platform development |
| Programming | Dart | Application logic |
| Map Renderer | MapLibre Native | Map visualization |
| Map Database | OSM | Geographic information |
| Offline Map | MBTiles / PMTiles or compatible offline region storage | Map storage |
| Routing Engine | Valhalla | Offline route calculation |
| Local Database | SQLite | Local application data |
| Search Engine | SQLite FTS5 | Offline address search |
| GPS | Core Location / Android Location APIs | Device positioning |
| Voice | Native TTS | Voice navigation |
| State Management | Riverpod | Application state |
| Background Service | Native iOS / Android integration | Background GPS tracking |

**Important Architecture Requirement:**

Offline navigation requires three separate datasets:

1. Map tiles for visual map rendering.
2. Routing graph data for route calculation.
3. Local search database for addresses and POIs.

Downloading map tiles alone does not provide offline routing or offline search.

Map data must come from sources or providers that permit offline use. OSM attribution and applicable ODbL licensing obligations must be respected.

---

# 4. SYSTEM ARCHITECTURE

```text
                 OFFLINE NAVIGATOR
                         |
             +-----------+-----------+
             |                       |
         FLUTTER UI              GPS MODULE
             |                       |
       MAPLIBRE ENGINE          DEVICE GNSS
             |                       |
       OFFLINE MAP DATA         LOCATION DATA
             |                       |
             +-----------+-----------+
                         |
                  NAVIGATION ENGINE
                         |
                     VALHALLA
                         |
              +----------+----------+
              |          |          |
           ROUTING    REROUTING   MANEUVERS
              |          |          |
              +----------+----------+
                         |
                   VOICE GUIDANCE
                         |
                  LOCAL TTS ENGINE

             LOCAL DATA STORAGE
             |
       +-----+------+------+
       |            |      |
     SQLite       FTS5   Favorites
       |            |      |
   Trip History  Search  Saved Places
```

## Main Application Modules

1. Map Module
2. GPS and Location Module
3. Offline Download Manager
4. Offline Search Module
5. Routing Engine Module
6. Navigation Guidance Module
7. Voice Guidance Module
8. Speedometer Module
9. Favorites and History Module
10. Settings and Preferences Module

---

# 5. DEVELOPMENT ROADMAP

Estimated development duration: 14 weeks for the initial MVP.

The timeline is a planning estimate and depends on routing-engine integration, data preparation, and testing.

## PHASE 1 — Foundation

**Objective:** Build the basic application.

Tasks:
- Create Flutter project.
- Configure iOS and Android builds.
- Integrate MapLibre.
- Display map interface.
- Implement GPS positioning.
- Display current coordinates.
- Implement compass.
- Create basic navigation UI.

Deliverables:
- Application launches on iPhone and Android.
- GPS position displayed on map.
- Map interaction and zoom working.

Acceptance Criteria:
- GPS can obtain location without mobile internet.
- Current position updates while moving.
- Map orientation responds to device heading.

## PHASE 2 — Offline Map Management

**Objective:** Allow users to download map regions.

Tasks:
- Create map region selection interface.
- Support polygon-based region selection.
- Estimate download size.
- Download offline map data.
- Implement progress indicator.
- Implement pause and resume.
- Implement map package validation.
- Implement delete and update functions.

Deliverables:
- Offline map package manager.
- Region selection interface.
- Local map storage.

Acceptance Criteria:
- User can download a selected region.
- Map remains visible in Airplane Mode.
- Downloaded data can be validated.
- Missing or corrupted packages are reported.

## PHASE 3 — Offline Routing

**Objective:** Implement local route calculation.

Tasks:
- Integrate Valhalla.
- Prepare routing graph data.
- Integrate native routing engine with Flutter.
- Implement start and destination selection.
- Implement route calculation.
- Implement alternative routes.
- Implement road preference profiles.
- Implement distance and ETA calculations.

Deliverables:
- Fully local routing engine.
- Route visualization.
- Alternative route selection.

Acceptance Criteria:
- Routes can be calculated without internet.
- Routing works within downloaded coverage.
- Route calculation does not depend on remote APIs.
- Missing routing coverage is clearly reported.

## PHASE 4 — Navigation Engine

**Objective:** Implement turn-by-turn navigation.

Tasks:
- Implement GPS tracking during navigation.
- Implement map matching and GPS filtering.
- Implement turn-by-turn instructions.
- Integrate Indonesian voice guidance.
- Implement automatic rerouting.
- Implement distance-to-turn calculation.
- Implement GPS speedometer.
- Implement background navigation testing.

Deliverables:
- Working offline navigation.
- Voice instruction system.
- Automatic rerouting.

Acceptance Criteria:
- Voice guidance works without internet.
- Rerouting works without internet.
- GPS speed updates while driving.
- Navigation remains stable during background operation where supported.

## PHASE 5 — Search and User Data

**Objective:** Complete the user-facing navigation features.

Tasks:
- Build offline address search.
- Build POI search.
- Implement search indexing.
- Implement saved locations.
- Implement trip history.
- Implement favorites management.
- Implement navigation preferences.

Deliverables:
- Offline search system.
- Favorites manager.
- Trip history manager.

Acceptance Criteria:
- Address search works without internet.
- Favorites remain available offline.
- Trip history is stored locally.

## PHASE 6 — Testing and Release Preparation

**Objective:** Prepare production-ready application.

Tasks:
- Test iPhone devices.
- Test Android devices.
- Test Airplane Mode.
- Test GPS accuracy.
- Test rural and remote areas.
- Test long-distance navigation.
- Test background GPS.
- Test battery consumption.
- Test map storage.
- Test routing performance.
- Fix critical bugs.
- Prepare App Store and Google Play builds.

Deliverables:
- Release Candidate.
- Testing report.
- Production build.

Acceptance Criteria:
- Core navigation works without internet.
- No critical navigation failures.
- Offline packages can be managed reliably.
- Battery and storage consumption are measured.
- Privacy permissions and disclosures are complete.

---

# 6. PRODUCTION DATA PIPELINE

Map data must be processed separately from the mobile application.

## Data Preparation Workflow

```text
OpenStreetMap Data
        |
        v
Geographic Region Extraction
        |
        +---------------------+
        |                     |
        v                     v
   Map Tile Pipeline     Routing Pipeline
        |                     |
        v                     v
   Offline Map Data      Valhalla Graph
        |                     |
        +----------+----------+
                   |
                   v
             Search Pipeline
                   |
                   v
             SQLite / FTS5
                   |
                   v
           Offline Data Package
                   |
                   v
             Mobile Application
```

## Offline Package Structure

```text
offline_data/
|
+-- indonesia/
|   |
|   +-- banten/
|   |   |
|   |   +-- map/
|   |   |   +-- map.mbtiles
|   |   |
|   |   +-- routing/
|   |   |   +-- valhalla_tiles/
|   |   |
|   |   +-- search/
|   |       +-- search.sqlite
|   |
|   +-- jakarta/
|   |
|   +-- west_java/
|
+-- manifest/
    +-- package_metadata.json
    +-- version.json
```

Each region package must contain:
- Region identifier.
- Geographic boundaries.
- Map data version.
- Routing data version.
- Search database version.
- Storage size.
- Checksum.
- Download status.

**Important:** This is a logical package structure. Actual Valhalla tile layout and MapLibre storage implementation must follow the selected engine and format.

---

# 7. USER INTERFACE PRODUCTION PLAN

## Main Screen

Elements:
- Full-screen map.
- Current location marker.
- Search destination.
- GPS speed display.
- Compass.
- Zoom controls.
- Navigation button.
- Downloaded map status.

## Navigation Screen

Elements:
- Next turn instruction.
- Distance to next turn.
- Remaining distance.
- Estimated arrival time.
- Current speed.
- Route overview.
- Voice guidance control.
- Exit navigation.

## Offline Map Manager

Elements:
- Select region.
- Draw download boundary.
- Estimated storage.
- Download progress.
- Pause / Resume.
- Update map.
- Delete map.

## Settings

Elements:
- Navigation language.
- Voice guidance volume.
- Route preference.
- Avoid small roads.
- Speed units.
- Map appearance.
- GPS settings.
- Storage management.

---

# 8. ROUTING PROFILE DESIGN

| Profile | Routing Preference |
|---|---|
| Fastest | Minimize estimated travel time |
| Main Road | Prefer primary and secondary roads |
| Easy Driving | Penalize difficult and narrow roads |
| Custom | User-defined road preferences |

Avoid-small-road functionality should use road classification and routing penalties rather than blindly excluding all minor roads. Otherwise, some destinations may become unreachable.

---

# 9. QUALITY ASSURANCE / TEST PLAN

## GPS Testing

- Test with mobile data OFF.
- Test with Wi-Fi OFF.
- Test in Airplane Mode.
- Test in open areas.
- Test in urban areas.
- Test in tunnels and covered locations.
- Measure location update behavior.

## Offline Navigation Testing

- Start navigation without internet.
- Search an address without internet.
- Calculate a route without internet.
- Follow a route.
- Deliberately leave the route.
- Verify automatic rerouting.
- Verify voice instructions.
- Verify alternative route availability.

## Performance Testing

- Application startup time.
- GPS update latency.
- Route calculation time.
- Search response time.
- Battery consumption.
- Offline storage usage.
- Background navigation stability.

## Device Testing

- iPhone 11 baseline device.
- Newer iPhone devices.
- Entry-level Android devices.
- Mid-range Android devices.
- High-end Android devices.

---

# 10. MVP RELEASE SCOPE

The first release should prioritize reliable offline navigation over advanced features.

**Must Have:**
- GPS positioning.
- Offline map.
- Offline destination search.
- Offline route calculation.
- Turn-by-turn navigation.
- Indonesian voice guidance.
- Automatic rerouting.
- Offline region management.

**Should Have:**
- Alternative routes.
- GPS speedometer.
- Favorites.
- Road preference.
- Trip history.

**Future Development:**
- Elevation profile.
- Advanced route customization.
- Multiple vehicle profiles.
- Offline road warnings.
- Custom map themes.
- Map update notifications.

---

# 11. DEVELOPMENT MILESTONES

| Milestone | Target | Result |
|---|---|---|
| M1 | Week 2 | GPS + Map |
| M2 | Week 4 | Offline Map |
| M3 | Week 7 | Offline Routing |
| M4 | Week 9 | Voice Navigation |
| M5 | Week 11 | Search + Favorites |
| M6 | Week 14 | MVP Release Candidate |

---

# 12. PRODUCTION RISKS

| Risk | Mitigation |
|---|---|
| GPS signal loss | GPS filtering and location-quality handling |
| Large map packages | Region-based downloads |
| Incomplete road data | Validate OSM coverage |
| Routing integration complexity | Early native integration prototype |
| Battery consumption | Optimize GPS update intervals |
| Incorrect road classification | Validate routing profiles |
| Background restrictions | Test iOS and Android separately |
| Inconsistent data versions | Package manifest and version validation |
| Offline search gaps | Build and validate local search index |

Additional requirements:
- No remote routing dependency.
- No mandatory online authentication for navigation.
- No mandatory internet connection during navigation.
- Protect location history and user data.
- Respect OSM licensing and map provider offline-use terms.

---

# 13. FINAL PROJECT SUCCESS CRITERIA

The project is considered successful when a user can:

1. Download a map region while connected to the internet.
2. Turn on Airplane Mode.
3. Open the application.
4. See their current GPS position.
5. Search for a destination.
6. Calculate a driving route.
7. Start navigation.
8. Receive voice instructions.
9. Leave the route and receive automatic rerouting.
10. Complete the journey without reconnecting to the internet.

**FINAL PRODUCT GOAL:**

A reliable offline GPS navigation application for iPhone and Android, capable of providing complete driving navigation without cellular signal or internet access.