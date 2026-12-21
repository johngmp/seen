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
    "metal_office_desk": "1k", "classic_laptop": "1k", "modern_arm_chair_01": "1k",
    "office_notepads": "1k", "stationery_supplies": "1k", "vintage_stapler": "1k",
    "clipboard": "1k", "mounted_fluorescent_lights": "1k", "wall_clock": "1k",
    "fire_alarm": "1k", "WetFloorSign_01": "1k",
    "projector_screen": "1k", "steel_frame_shelves_01": "1k", "security_camera_01": "1k",
    "cardboard_box_01": "1k", "hanging_picture_frame_01": "1k", "vintage_electric_kettle": "1k",
    "modern_ceiling_lamp_01": "1k", "industrial_pastic_container": "1k",
}
OFFICE_TEXTURES = [
    "painted_plaster_wall", "large_grey_tiles", "concrete_floor_worn_001", "concrete_wall_006",
    "marble_tiles", "oak_wood_planks", "metal_plate", "fabric_pattern_07", "white_plaster_02",
    "brushed_concrete", "ceiling_interior", "dirty_carpet", "fabric_leather_02",
]
OFFICE_HDRIS = []  # the office sky is built in code now
OFFICE_AMBIENTCG = []  # ambientCG downloads come from a host this environment does not allow

# Chapter 2, "The Walk": mostly Poly Haven's "Hidden Alley" collection, so the street reads as one place.
STREET_MODELS = {
    "street_lamp_02": "1k", "metal_trash_can": "1k", "fire_hydrant": "1k",
    "covered_car": "1k", "utility_box_01": "1k", "utility_box_02": "1k", "rollershutter_door": "1k",
    "concrete_road_barrier": "1k", "street_rat": "1k", "water_manhole_cover": "1k",
    "exterior_aircon_unit": "1k", "modular_fire_escape": "1k", "modular_metal_gutter": "1k",
    "security_light": "1k", "old_tyre": "1k", "modular_street_seating": "1k",
    "modular_urban_apartments_facade": "1k", "modular_factory_facade": "1k",
    "CashRegister_01": "1k", "plastic_crate_01": "1k", "plastic_crate_02": "1k", "trashbag": "1k",
    "wooden_crate_01": "1k", "hand_truck": "1k", "pull_chain_light_socket": "1k",
    "large_iron_gate": "1k", "barrel_03": "1k",
}
STREET_TEXTURES = [
    "asphalt_02", "concrete_pavers", "red_brick_03", "dark_brick_wall",
    "rusty_corrugated_iron", "painted_metal_shutter", "rough_concrete", "plywood", "floor_tiles_06",
    "metal_grate_rusty", "wood_planks_grey", "rusty_metal_02", "concrete_wall_008",
]

# Detail pass: clutter and dressing for both chapters. Small props get their textures capped at 512 on import.
DETAIL_MODELS = {
    "potted_plant_01": "1k", "potted_plant_02": "1k", "potted_plant_04": "1k", "standing_picture_frame_01": "1k",
    "drawer_cabinet": "1k", "steel_frame_shelves_02": "1k", "decorative_book_set_01": "1k", "desk_lamp_arm_01": "1k",
    "hanging_picture_frame_02": "1k", "bananas": "1k", "dining_chair_02": "1k",
    "multi_cleaner_bottle": "1k", "security_camera_02": "1k",
    "modular_electricity_poles": "1k", "concrete_road_barrier_02": "1k", "modular_airduct_circular_01": "1k",
    "barrel_stove": "1k", "spray_paint_bottles_02": "1k", "power_box_01": "1k", "industrial_wall_lamp": "1k",
    "standing_chalkboard_01": "1k", "plastic_monobloc_chair_01": "1k", "rusted_wheel_rim_01": "1k",
    "can_rusted": "1k", "plastic_bottle_gallon": "1k", "cigarette_pack": "1k", "Barrel_02": "1k",
    "wooden_ladder": "1k", "cement_bag": "1k",
}

# Chapter 3, "Last Train": station tiles and the carriage. Textures at 1k to keep the download small.
SUBWAY_MODELS = { "caged_hanging_light": "1k",
}
SUBWAY_TEXTURES = [
    "long_white_tiles", "terrazzo_tiles", "anti_skid_tiles", "dashed_anti_skid_tiles", "worn_tile_floor",
    "rounded_square_tiled_wall", "green_metal_rust", "rubber_tiles", "ribbed_concrete_wall",
]

# Chapter 3 dressing pass: real props for the stations (no box stand-ins), decals for grime.
SUBWAY2_MODELS = {
    "modular_airduct_rectangular_01": "1k", "modular_pipes": "1k",
    "industrial_caged_sconce": "1k", "industrial_wall_sconce": "1k", "worn_metal_rack": "1k",
    "tool_cart": "1k", "metal_toolbox": "1k", "Barrel_01": "1k", "wooden_broom": "1k", "dustpan": "1k",
    "rollershutter_window_03": "1k",
    "plastic_crate_03": "1k", "portable_generator": "1k", "bleach_bottle": "1k",
}
SUBWAY2_AMBIENTCG = [
    "Leaking012A", "Leaking013A", "Leaking016A", "Leaking017A", "Leaking019A", "Leaking014A",
    "ChewingGum001", "ChewingGum002", "GraffitiSet001",
]

# Chapter 4: Nora's flat at 31 Marlowe Court.
HOME_MODELS = {
    "sofa_02": "1k", "sofa_03": "1k", "mid_century_lounge_chair": "1k", "Ottoman_01": "1k",
    "modern_coffee_table_01": "1k", "side_table_01": "1k", "side_table_tall_01": "1k",
    "painted_wooden_nightstand": "1k", "ClassicNightstand_01": "1k", "alarm_clock_01": "1k",
    "throw_pillows_01": "1k", "wooden_display_shelves_01": "1k", "decorative_book_set_01": "1k",
    "book_encyclopedia_set_01": "1k", "ceramic_vase_01": "1k", "ceramic_vase_03": "1k",
    "anthurium_botany_01": "1k", "calathea_orbifolia_01": "1k", "pachira_aquatica_01": "1k",
    "tea_set_01": "1k", "wooden_cutting_board": "1k", "wooden_bowl_01": "1k", "food_apple_01": "1k",
    "lemon": "1k", "standing_picture_frame_02": "1k", "hanging_picture_frame_03": "1k",
    "wicker_basket_01": "1k", "rubber_duck_toy": "1k", "round_wooden_table_01": "1k",
    "rubber_boots": "1k", "old_bed_frame": "1k", "Television_01": "1k", "electric_stove": "1k",
}
HOME_TEXTURES = [
    "herringbone_parquet", "tiled_floor_001", "square_tiled_wall", "plastered_wall_04",
    "kitchen_wood", "wood_table_001", "marble_01", "rough_linen", "cotton_jersey", "wool_boucle",
    "terry_cloth", "quatrefoil_jacquard_fabric", "velour_velvet", "decrepit_wallpaper",
]

LISTS = {
    "office": (OFFICE_MODELS, OFFICE_TEXTURES, OFFICE_HDRIS, OFFICE_AMBIENTCG),
    "street": (STREET_MODELS, STREET_TEXTURES, [], []),
    "detail": (DETAIL_MODELS, [], [], []),
    "subway": (SUBWAY_MODELS, SUBWAY_TEXTURES, [], [], "1k"),
    "subway2": (SUBWAY2_MODELS, [], [], SUBWAY2_AMBIENTCG, "1k"),
    "home": (HOME_MODELS, HOME_TEXTURES, [], [], "2k"),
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
    listing = json.loads(get(f"https://api.polyhaven.com/files/{slug}"))
    if "gltf" not in listing:
        print("skip (no glTF download):", slug)
        return
    files = listing["gltf"][res]["gltf"]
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


def fetch_ambientcg(asset_id, res="2K", root=None):
    out = os.path.join(root or os.path.join(ASSETS, "textures"), asset_id)
    if not os.path.exists(out):
        z = zipfile.ZipFile(io.BytesIO(get(f"https://ambientcg.com/get?file={asset_id}_{res}-JPG.zip")))
        wanted = {"Color": "albedo", "NormalGL": "normal", "Roughness": "rough", "AmbientOcclusion": "ao", "Metalness": "metal", "Opacity": "opacity", "Displacement": "height"}
        for n in z.namelist():
            for k, v in wanted.items():
                if n.endswith(f"_{k}.jpg"):
                    save(os.path.join(out, f"{asset_id}_{v}.jpg"), z.read(n))
    credit(f"- Texture `{asset_id}`: ambientCG, https://ambientcg.com/a/{asset_id} (CC0)")
    print("ambientcg", asset_id)


def main(names):
    for name in names or LISTS:
        models, textures, hdris, acg = LISTS[name][:4]
        tex_res = LISTS[name][4] if len(LISTS[name]) > 4 else "2k"
        for slug, res in models.items():
            fetch_model(slug, res)
        for slug in textures:
            fetch_texture(slug, tex_res)
        for slug in hdris:
            fetch_hdri(slug)
        # Decal sources go outside the project (only the converted PNGs ship); see tools/make_decals.py.
        decal_src = os.path.join(ROOT, ".decal_src") if name == "subway2" else None
        for a in acg:
            fetch_ambientcg(a, tex_res.upper(), decal_src)
        if decal_src and acg:
            import subprocess
            subprocess.run([sys.executable, os.path.join(ROOT, "tools", "make_decals.py"), decal_src], check=True)


if __name__ == "__main__":
    main(sys.argv[1:])
