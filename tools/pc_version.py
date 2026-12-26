#!/usr/bin/env python3
"""Writes the version.json that PC copies of the game read to update themselves
(scripts/core/self_update.gd).

  tools/pc_version.py <folder with the zips> <base url> <commit> <build number>
"""
import hashlib
import json
import pathlib
import sys
import zipfile

BUILDS = {
    "windows": ("aurem-windows.zip", "aurem.exe"),
    "linux": ("aurem-linux.zip", "aurem.x86_64"),
    "demo-windows": ("aurem-demo-windows.zip", "aurem-demo.exe"),
    "demo-linux": ("aurem-demo-linux.zip", "aurem-demo.x86_64"),
}

folder, url, sha, build = sys.argv[1:]
info = {"sha": sha, "build": int(build)}
for name, (zip_name, file) in BUILDS.items():
    data = (pathlib.Path(folder) / zip_name).read_bytes()
    with zipfile.ZipFile(pathlib.Path(folder) / zip_name) as z:
        inner = z.read(file)
    info[name] = {
        "url": f"{url}/{zip_name}",
        "size": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "file": file,
        "file_sha256": hashlib.sha256(inner).hexdigest(),
    }
(pathlib.Path(folder) / "version.json").write_text(json.dumps(info, indent=1) + "\n")
