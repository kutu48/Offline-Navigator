"""Builds one offline region package from an OSM extract.

Example (Banten):
  python tools/build_region.py --pbf data/java-latest.osm.pbf \
      --region-id banten --name Banten --bounds 105.0,-7.1,106.8,-5.8 \
      --planetiler data/planetiler.jar --fonts data/fonts --out dist
"""
import argparse
import datetime
import shutil
import subprocess
import sys
from pathlib import Path

from package import package
from search_index import read_pbf, write_index


def run(*command, cwd=None):
    print("+", " ".join(map(str, command)), flush=True)
    subprocess.run([str(c) for c in command], check=True, cwd=cwd)


def clip(source, target, bounds):
    """Ways crossing the box are kept whole, with all their nodes."""
    import osmium

    min_lon, min_lat, max_lon, max_lat = bounds
    inside_nodes, inside_ways = set(), set()
    with osmium.BackReferenceWriter(str(target), ref_src=str(source),
                                    overwrite=True) as writer:
        for obj in osmium.FileProcessor(str(source)):
            if obj.is_node():
                loc = obj.location
                if (loc.valid() and min_lon <= loc.lon <= max_lon
                        and min_lat <= loc.lat <= max_lat):
                    inside_nodes.add(obj.id)
                    writer.add(obj)
            elif obj.is_way():
                if any(n.ref in inside_nodes for n in obj.nodes):
                    inside_ways.add(obj.id)
                    writer.add(obj)
            elif obj.is_relation():
                if any((m.type == "w" and m.ref in inside_ways)
                       or (m.type == "n" and m.ref in inside_nodes)
                       for m in obj.members):
                    writer.add(obj)


def build_routing(pbf, work, folder):
    routing = folder / "routing"
    routing.mkdir(parents=True)
    tiles = work / "valhalla_tiles"
    config = work / "valhalla.json"
    scripts = Path(sys.executable).parent
    with open(config, "w", encoding="utf-8") as out:
        subprocess.run(
            [str(scripts / "valhalla_build_config"),
             "--mjolnir-tile-dir", str(tiles),
             "--mjolnir-tile-extract", str(routing / "valhalla_tiles.tar")],
            check=True, stdout=out)
    run(sys.executable, "-m", "valhalla", "valhalla_build_tiles",
        "-c", config, pbf)
    run(scripts / "valhalla_build_extract", "-c", config)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pbf", required=True, type=Path)
    parser.add_argument("--region-id", required=True)
    parser.add_argument("--name", required=True)
    parser.add_argument("--bounds", required=True,
                        help="minLon,minLat,maxLon,maxLat")
    parser.add_argument("--planetiler", required=True, type=Path)
    parser.add_argument("--fonts", required=True, type=Path,
                        help="folder containing 'Noto Sans Regular/*.pbf'")
    parser.add_argument("--out", default=Path("dist"), type=Path)
    parser.add_argument("--version",
                        default=datetime.date.today().strftime("%Y.%m.%d"))
    args = parser.parse_args()
    bounds = [float(v) for v in args.bounds.split(",")]
    if not (args.fonts / "Noto Sans Regular").is_dir():
        sys.exit("font 'Noto Sans Regular' tidak ditemukan di --fonts")

    work = (args.out / "work" / args.region_id).resolve()
    shutil.rmtree(work, ignore_errors=True)
    folder = work / "package"
    (folder / "map").mkdir(parents=True)
    (folder / "search").mkdir()

    clipped = work / "region.osm.pbf"
    clip(args.pbf.resolve(), clipped, bounds)
    # Planetiler downloads its water and Natural Earth sources on first use.
    run("java", "-Xmx4g", "-jar", args.planetiler.resolve(),
        f"--osm-path={clipped}", f"--bounds={args.bounds}",
        f"--output={folder / 'map' / 'map.mbtiles'}", "--download",
        cwd=args.pbf.resolve().parent)
    shutil.copytree(args.fonts / "Noto Sans Regular",
                    folder / "map" / "glyphs" / "Noto Sans Regular")
    build_routing(clipped, work, folder)
    count = write_index(folder / "search" / "search.sqlite",
                        read_pbf(str(clipped)))
    print(f"{count} entri pencarian")
    target = package(folder, args.out, args.region_id, args.name, bounds,
                     args.version)
    print(f"Selesai: {target}")


if __name__ == "__main__":
    main()
