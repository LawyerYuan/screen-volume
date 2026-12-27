"""Build a UTF-8 ZIP containing only the signed bundle's three required files."""
from pathlib import Path
import stat
import sys
import zipfile

app = Path(sys.argv[1])
target = Path(sys.argv[2])
allowed = {"Contents/Info.plist", "Contents/MacOS/ScreenVolume", "Contents/_CodeSignature/CodeResources"}
paths = list(app.rglob("*"))
if any(p.is_symlink() for p in paths) or {p.relative_to(app).as_posix() for p in paths if p.is_file()} != allowed:
    raise SystemExit("Unexpected app contents. Build in a clean directory before packaging.")

with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as bundle:
    for rel in sorted(allowed):
        entry = zipfile.ZipInfo(f"{app.name}/{rel}")
        entry.create_system = 3
        mode = 0o755 if rel == "Contents/MacOS/ScreenVolume" else 0o644
        entry.external_attr = (stat.S_IFREG | mode) << 16
        bundle.writestr(entry, (app / rel).read_bytes(), compress_type=zipfile.ZIP_DEFLATED)
