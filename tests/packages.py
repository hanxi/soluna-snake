"""Check the packaged clients, including nested desktop and Web main.zip files."""
import io
import sys
from pathlib import Path
from zipfile import ZipFile


def check(archive, label):
    bad = archive.testzip()
    if bad:
        raise ValueError(f"{label} has a damaged file {bad}")
    for name in archive.namelist():
        if name.lower().endswith((".ttf", ".otf", ".ttc", ".otc", ".woff", ".woff2")):
            raise ValueError(f"{label} bundles a font at {name}")
        if Path(name).name == "main.zip":
            with ZipFile(io.BytesIO(archive.read(name))) as nested:
                check(nested, f"{label}/{name}")
    if "main.game" in archive.namelist():
        required = {"vg/paint.lua", "vg/gradient.lua", "vg/material/gradient.lua"}
        if "endpoint.txt" in archive.namelist():
            required.add("client/systemfont.lua")
        missing = required.difference(archive.namelist())
        if missing:
            raise ValueError(f"{label} missing {sorted(missing)}")


directory = Path(sys.argv[1])
for platform in ("linux-amd64", "macos-arm64", "windows-amd64", "android", "web", "wechat"):
    suffix = "apk" if platform == "android" else "zip"
    package = directory / f"soluna-snake-{platform}.{suffix}"
    with ZipFile(package) as archive:
        check(archive, package.name)
    print(f"{package.name} passed ({package.stat().st_size:,} bytes)")
