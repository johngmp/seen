#!/usr/bin/env python3
"""Set 3D-friendly import options on every texture under assets/: VRAM compression,
mipmaps, and normal-map mode for normal maps. Godot only detects these automatically
when materials are edited in the editor; this game builds its materials in code."""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
changed = 0
for imp in (root / "assets").rglob("*.import"):
    src = imp.with_suffix("")
    if src.suffix.lower() not in (".jpg", ".jpeg", ".png"):
        continue
    if "/fonts/" in str(imp) or "/ui/" in str(imp):
        continue
    s = imp.read_text()
    if 'importer="texture"' not in s:
        continue
    name = src.name.lower()
    is_normal = "_nor" in name or "normal" in name
    want = {
        "compress/mode": "2",
        "mipmaps/generate": "true",
        "detect_3d/compress_to": "0",
        "compress/normal_map": "1" if is_normal else "0",
    }
    new = s
    for k, v in want.items():
        new = re.sub(rf"^{re.escape(k)}=.*$", f"{k}={v}", new, flags=re.M)
    if new != s:
        imp.write_text(new)
        changed += 1
print(f"updated {changed} import files")
