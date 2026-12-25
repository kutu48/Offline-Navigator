"""search.sqlite (FTS5) from named places, POIs and roads."""
import sqlite3

POI_KEYS = ("amenity", "shop", "tourism", "office", "leisure", "healthcare",
            "railway", "aeroway", "public_transport")

SCHEMA = """
CREATE TABLE places(id INTEGER PRIMARY KEY, name TEXT NOT NULL,
    kind TEXT NOT NULL, subtitle TEXT, lat REAL NOT NULL, lon REAL NOT NULL);
CREATE VIRTUAL TABLE places_fts USING fts5(name, subtitle, content='places',
    content_rowid='id', tokenize='unicode61 remove_diacritics 2',
    prefix='2 3');
"""


def classify(tags):
    """(kind, subtitle) for a tagged object, or None when not searchable."""
    if not tags.get("name"):
        return None
    address = ", ".join(v for v in (tags.get("addr:street"),
                                    tags.get("addr:city")) if v)
    if "place" in tags:
        return tags["place"], address
    if "highway" in tags:
        return "jalan", address
    for key in POI_KEYS:
        if key in tags:
            return tags[key].replace("_", " "), address
    return None


def write_index(path, rows):
    """rows: iterable of (name, kind, subtitle, lat, lon)."""
    db = sqlite3.connect(path)
    db.executescript(SCHEMA)
    seen, count = set(), 0
    for name, kind, subtitle, lat, lon in rows:
        # A road is many OSM ways; keep one entry per ~5 km cell.
        cell = (round(lat * 20), round(lon * 20)) if kind == "jalan" else (
            round(lat, 4), round(lon, 4))
        key = (name.lower(), kind, cell)
        if key in seen:
            continue
        seen.add(key)
        db.execute("INSERT INTO places(name,kind,subtitle,lat,lon) "
                   "VALUES(?,?,?,?,?)", (name, kind, subtitle, lat, lon))
        count += 1
    db.execute("INSERT INTO places_fts(places_fts) VALUES('rebuild')")
    db.commit()
    db.execute("VACUUM")
    db.close()
    return count


def read_pbf(pbf):
    import osmium

    for obj in osmium.FileProcessor(pbf).with_locations():
        found = classify(dict(obj.tags))
        if found is None:
            continue
        if obj.is_node() and obj.location.valid():
            lat, lon = obj.location.lat, obj.location.lon
        elif obj.is_way():
            points = [n.location for n in obj.nodes if n.location.valid()]
            if not points:
                continue
            middle = points[len(points) // 2]
            lat, lon = middle.lat, middle.lon
        else:
            continue
        yield obj.tags["name"], found[0], found[1], lat, lon
