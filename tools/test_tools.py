"""Tests for the parts of the pipeline that need no downloads."""
import json
import sqlite3
import tempfile
import unittest
import zipfile
from pathlib import Path

from package import package
from search_index import classify, write_index


class PipelineTest(unittest.TestCase):
    def test_classify(self):
        self.assertIsNone(classify({"highway": "residential"}))
        self.assertEqual(classify({"name": "A", "highway": "primary"})[0],
                         "jalan")
        self.assertEqual(classify({"name": "B", "amenity": "fuel"})[0], "fuel")

    def test_index_and_package(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp) / "pkg"
            for sub in ("map", "routing", "search"):
                (folder / sub).mkdir(parents=True)
            (folder / "map" / "map.mbtiles").write_bytes(b"m")
            (folder / "routing" / "valhalla_tiles.tar").write_bytes(b"r")
            db = folder / "search" / "search.sqlite"
            road = ("Jalan Merdeka", "jalan", "", -6.1100, 106.1500)
            self.assertEqual(write_index(db, [road, road]), 1)
            con = sqlite3.connect(db)
            hits = con.execute("SELECT count(*) FROM places_fts WHERE "
                               "places_fts MATCH 'merd*'").fetchone()[0]
            con.close()
            self.assertEqual(hits, 1)

            target = package(folder, Path(tmp) / "dist", "banten", "Banten",
                             [105.0, -7.1, 106.8, -5.8], "1")
            with zipfile.ZipFile(target) as z:
                meta = json.loads(z.read("package_metadata.json"))
                self.assertEqual(set(meta["files"]),
                                 set(z.namelist()) - {"package_metadata.json"})
            catalog = json.loads(
                (Path(tmp) / "dist" / "catalog.json").read_text())
            self.assertEqual(catalog["regions"][0]["url"], target.name)


if __name__ == "__main__":
    unittest.main()
