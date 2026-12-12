#!/usr/bin/env bash
# Package the base Music Playlists mod (without user audio tracks) into
# docs/mod-base.zip using STORE (uncompressed) so the browser-based ZIP builder
# on GitHub Pages can append converted tracks with zero external dependencies.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

python3 - <<'PY'
import zipfile
from pathlib import Path

root = Path(".")
out = root / "docs" / "mod-base.zip"
out.parent.mkdir(parents=True, exist_ok=True)

include_files = [
    "mod.toml",
    "manifest.json",
    "icon.png",
    "README.md",
    "CHANGELOG.md",
]
include_dirs = [
    "scripts",
    "localizations",
    "assets/sprites",
    "assets/textures",
]

with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_STORED) as zf:
    for rel in include_files:
        p = root / rel
        if p.is_file():
            zf.write(p, rel)
    for d in include_dirs:
        base = root / d
        if not base.is_dir():
            continue
        for p in sorted(base.rglob("*")):
            if p.is_file():
                zf.write(p, p.relative_to(root).as_posix())

print(f"Wrote {out} ({out.stat().st_size} bytes)")
PY
cp icon.png docs/icon.png
touch docs/.nojekyll
