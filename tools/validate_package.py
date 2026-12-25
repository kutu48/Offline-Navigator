#!/usr/bin/env python3
"""Validasi paket wilayah offline: field manifest, checksum, ukuran, versi."""
import hashlib, json, sys
from pathlib import Path

REQUIRED = ["region_id", "bounds", "map_version", "routing_version",
            "search_version", "size_bytes", "files"]

def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def validate(root):
    root = Path(root).resolve()
    try:
        m = json.loads((root / "package_metadata.json").read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        return [f"manifest tidak terbaca: {e}"]
    errors = [f"field hilang: {k}" for k in REQUIRED if k not in m]
    if errors:
        return errors
    b = m["bounds"]
    if not (len(b) == 4 and -180 <= b[0] < b[2] <= 180 and -90 <= b[1] < b[3] <= 90):
        errors.append("bounds tidak valid")
    if len({m["map_version"], m["routing_version"], m["search_version"]}) > 1:
        errors.append("versi map/routing/search tidak sama")
    total = 0
    for rel, digest in m["files"].items():
        p = (root / rel).resolve()
        if root not in p.parents:
            errors.append(f"path di luar paket: {rel}")
        elif not p.is_file():
            errors.append(f"file hilang: {rel}")
        else:
            total += p.stat().st_size
            if sha256(p) != digest.lower():
                errors.append(f"checksum salah: {rel}")
    if total != m["size_bytes"]:
        errors.append(f"size_bytes {m['size_bytes']} != ukuran nyata {total}")
    for prefix in ("map/", "routing/", "search/"):
        if not any(k.startswith(prefix) for k in m["files"]):
            errors.append(f"dataset tidak ada: {prefix}")
    return errors

if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("pakai: validate_package.py <folder_wilayah>")
    errs = validate(sys.argv[1])
    print("\n".join(errs) if errs else "OK")
    sys.exit(1 if errs else 0)
