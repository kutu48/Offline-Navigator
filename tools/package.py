"""Manifest, zip and catalog for a finished region folder."""
import hashlib
import json
import zipfile
from pathlib import Path


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def package(folder, out_dir, region_id, name, bounds, version):
    """Writes package_metadata.json, <id>-<version>.zip and catalog.json."""
    folder, out_dir = Path(folder), Path(out_dir)
    files = sorted(p for p in folder.rglob("*")
                   if p.is_file() and p.name != "package_metadata.json")
    manifest = {
        "region_id": region_id,
        "name": name,
        "bounds": bounds,
        "map_version": version,
        "routing_version": version,
        "search_version": version,
        "size_bytes": sum(p.stat().st_size for p in files),
        "files": {p.relative_to(folder).as_posix(): sha256(p) for p in files},
    }
    meta = folder / "package_metadata.json"
    meta.write_text(json.dumps(manifest, indent=2), encoding="utf-8")

    out_dir.mkdir(parents=True, exist_ok=True)
    target = out_dir / f"{region_id}-{version}.zip"
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        for path in [meta, *files]:
            z.write(path, path.relative_to(folder).as_posix())

    catalog_path = out_dir / "catalog.json"
    catalog = {"regions": []}
    if catalog_path.exists():
        catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    entry = {
        "region_id": region_id, "name": name, "bounds": bounds,
        "version": version, "url": target.name,
        "size_bytes": target.stat().st_size, "sha256": sha256(target),
    }
    catalog["regions"] = [r for r in catalog["regions"]
                          if r["region_id"] != region_id] + [entry]
    catalog_path.write_text(json.dumps(catalog, indent=2), encoding="utf-8")
    return target
