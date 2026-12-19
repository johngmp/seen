#!/usr/bin/env python3
"""Download the game's CC0 assets from Poly Haven and ambientCG.

Usage:  python3 tools/fetch_assets.py [asset-list-name ...]
Run from the project root. Files already present are skipped, so it is safe to re-run.
Every downloaded asset is recorded in assets/CREDITS.md.
"""
import io
import json
import os
import sys
import urllib.request
import zipfile

UA = {"User-Agent": "seen-game-asset-fetch"}
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")

# Model resolution: "1k" for most props, "2k" for hero props seen up close.
OFFICE_MODELS = {
    "metal_office_desk": "1k", "classic_laptop": "2k", "modern_arm_chair_01": "1k",
    "office_notepads": "1k", "stationery_supplies": "1k", "vintage_stapler": "1k",
    "clipboard": "1k", "mounted_fluorescent_lights": "1k", "wall_clock": "1k",
    "fire_alarm": "1k", "WetFloorSign_01": "1k", "CoffeeCart_01": "1k",
    "projector_screen": "1k", "steel_frame_shelves_01": "1k", "security_camera_01": "1k",
    "cardboard_box_01": "1k", "hanging_picture_frame_01": "1k", "vintage_electric_kettle": "1k",
    "modern_ceiling_lamp_01": "1k", "industrial_pastic_container": "1k",
}
OFFICE_TEXTURES = [
    "painted_plaster_wall", "large_grey_tiles", "concrete_floor_worn_001", "concrete_wall_006",
    "marble_tiles", "oak_wood_planks", "metal_plate", "fabric_pattern_07", "white_plaster_02",
    "brushed_concrete", "ceiling_interior", "dirty_carpet", "fabric_leather_02",
]
OFFICE_HDRIS = ["unfinished_office_night"]
OFFICE_AMBIENTCG = []  # ambientCG downloads come from a host this environment does not allow

LISTS = {
    "office": (OFFICE_MODELS, OFFICE_TEXTURES, OFFICE_HDRIS, OFFICE_AMBIENTCG),
}


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        return r.read()


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def credit(line):
    path = os.path.join(ASSETS, "CREDITS.md")
    existing = open(path).read() if os.path.exists(path) else "# Asset credits\n\nAll assets below are CC0 (public domain).\n\n"
    if line not in existing:
        save(path, (existing + line + "\n").encode())


def fetch_model(slug, res):
    out = os.path.join(ASSETS, "models", slug)
    files = json.loads(get(f"https://api.polyhaven.com/files/{slug}"))["gltf"][res]["gltf"]
    main = os.path.join(out, f"{slug}.gltf")
    if not os.path.exists(main):
        for rel, info in files["include"].items():
            save(os.path.join(out, rel), get(info["url"]))
        # Keep the original file name references, just rename the .gltf itself.
        save(main, get(files["url"]))
    credit(f"- Model `{slug}`: Poly Haven, https://polyhaven.com/a/{slug} (CC0)")
    print("model", slug)


def fetch_texture(slug, res="2k"):
    out = os.path.join(ASSETS, "textures", slug)
    files = json.loads(get(f"https://api.polyhaven.com/files/{slug}"))
    for key, name in (("Diffuse", "albedo"), ("nor_gl", "normal"), ("arm", "arm")):
        dest = os.path.join(out, f"{slug}_{name}.jpg")
        if key in files and not os.path.exists(dest):
            save(dest, get(files[key][res]["jpg"]["url"]))
    credit(f"- Texture `{slug}`: Poly Haven, https://polyhaven.com/a/{slug} (CC0)")
    print("texture", slug)


def fetch_hdri(slug, res="2k"):
    dest = os.path.join(ASSETS, "hdri", f"{slug}.hdr")
    if not os.path.exists(dest):
        files = json.loads(get(f"https://api.polyhaven.com/files/{slug}"))
        save(dest, get(files["hdri"][res]["hdr"]["url"]))
    credit(f"- HDRI `{slug}`: Poly Haven, https://polyhaven.com/a/{slug} (CC0)")
    print("hdri", slug)


def fetch_ambientcg(asset_id, res="2K"):
    out = os.path.join(ASSETS, "textures", asset_id)
    if not os.path.exists(out):
        z = zipfile.ZipFile(io.BytesIO(get(f"https://ambientcg.com/get?file={asset_id}_{res}-JPG.zip")))
        wanted = {"Color": "albedo", "NormalGL": "normal", "Roughness": "rough", "AmbientOcclusion": "ao", "Metalness": "metal"}
        for n in z.namelist():
            for k, v in wanted.items():
                if n.endswith(f"_{k}.jpg"):
                    save(os.path.join(out, f"{asset_id}_{v}.jpg"), z.read(n))
    credit(f"- Texture `{asset_id}`: ambientCG, https://ambientcg.com/a/{asset_id} (CC0)")
    print("ambientcg", asset_id)


def main(names):
    for name in names or LISTS:
        models, textures, hdris, acg = LISTS[name]
        for slug, res in models.items():
            fetch_model(slug, res)
        for slug in textures:
            fetch_texture(slug)
        for slug in hdris:
            fetch_hdri(slug)
        for a in acg:
            fetch_ambientcg(a)


if __name__ == "__main__":
    main(sys.argv[1:])
