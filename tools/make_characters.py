# Builds the game's people from MakeHuman with the MPFB2 add-on for Blender and
# exports one GLB per character into assets/characters/people/.
#
#   blender --background --python tools/make_characters.py -- [name ...]
#
# Needs: Blender with the MPFB2 extension, the CC0 "makehuman_system_assets" pack,
# and these community packs unpacked into MPFB's user data folder (see
# assets/CREDITS.md): suits01, suits02, pants01, shirts01, shoes01, gloves01,
# hair01 (CC0); dress03, shirts02, hats03 (CC-BY 4.0).
# Every person shares the "game_engine" skeleton; Godot retargets them to the
# humanoid profile so one animation library plays on all of them.

import bpy, os, sys, importlib

def dynamic_import(pkg, key):
    for m in list(sys.modules):
        if m.endswith(pkg):
            return getattr(importlib.import_module(m), key)
    raise ValueError(pkg)

HumanService = dynamic_import("mpfb.services.humanservice", "HumanService")
AssetService = dynamic_import("mpfb.services.assetservice", "AssetService")
ExportService = dynamic_import("mpfb.services.exportservice", "ExportService")
ObjectService = dynamic_import("mpfb.services.objectservice", "ObjectService")
TargetService = dynamic_import("mpfb.services.targetservice", "TargetService")

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "characters", "people")

def race(c=0.0, a=0.0, s=0.0):
    t = max(c + a + s, 0.001)
    return {"caucasian": c / t, "african": a / t, "asian": s / t}

COAT_DARK = (0.075, 0.08, 0.09)

# Evan's face: an ordinary man's, slightly wrong. Each change is small on its own: a faint fixed smile a
# touch too wide, eyes a little too large and too open, the left eye a fraction larger and lower than
# the right. (MakeHuman targets, weight 0..1.)
EVAN_FACE = [("mouth/mouth-angles-up", 0.85), ("mouth/mouth-scale-horiz-incr", 0.2),
             ("mouth/mouth-scale-vert-decr", 0.25),
             ("eyes/l-eye-scale-incr", 0.3), ("eyes/r-eye-scale-incr", 0.15),
             ("eyes/l-eye-trans-down", 0.12),
             ("eyes/l-eye-height2-incr", 0.55), ("eyes/r-eye-height2-incr", 0.5),
             ("eyes/l-eye-bag-decr", 0.6), ("eyes/r-eye-bag-decr", 0.6),
             ("cheek/l-cheek-bones-incr", 0.3), ("cheek/r-cheek-bones-incr", 0.3),
             # and a man's head, so the pale face under the hood never reads as a woman's
             ("head/head-square", 0.45), ("chin/chin-width-incr", 0.35), ("chin/chin-bones-incr", 0.3),
             ("chin/chin-prominent-incr", 0.25), ("neck/neck-scale-horiz-incr", 0.3),
             ("forehead/forehead-trans-forward", 0.25)]

# name: body macros, skin, hair (None = none), eyebrows,
# clothes: [(asset, tint rgb or None)], tints multiply a desaturated texture.
CHARS = {
    # Evan Marsh, 34, IT support. A long charcoal winter coat, the hood up, gloves. His own face, a
    # little wrong (EVAN_FACE, pale eyes with pinpoint pupils from tools/make_evan_eye.py).
    "evan": dict(gender=1.0, age=34, height=0.7, weight=0.55, muscle=0.62, race=race(0.9, 0.05, 0.05),
                 skin="young_caucasian_male", hair=None, brows="eyebrow004", eyes="evanpale",
                 targets="EVAN_FACE", contrast=0.35, smooth=True, hood_shade=True,
                 fit={"monk_robe_hood": (1.05, (0.0, 0.012, 0.01))},
                 clothes=[("toigo_wool_pants", (0.09, 0.09, 0.1)), ("mindfront_knitted_sweater_01", (0.1, 0.1, 0.11)),
                          ("punkduck_winter_coat", COAT_DARK), ("donitz_monk_robe_hood", COAT_DARK),
                          ("toigo_gloves_short", (0.05, 0.05, 0.05)), ("toigo_ankle_boots_male", (0.08, 0.07, 0.06))]),
    # Evan at the reveal: the same man, hood down.
    "evan_bare": dict(gender=1.0, age=34, height=0.7, weight=0.55, muscle=0.62, race=race(0.9, 0.05, 0.05),
                      skin="young_caucasian_male", hair="short02", brows="eyebrow004", eyes="evanpale",
                      targets="EVAN_FACE", contrast=0.35, smooth=True,
                      clothes=[("toigo_wool_pants", (0.09, 0.09, 0.1)),
                               ("mindfront_knitted_sweater_01", (0.1, 0.1, 0.11)), ("punkduck_winter_coat", COAT_DARK),
                               ("toigo_gloves_short", (0.05, 0.05, 0.05)),
                               ("toigo_ankle_boots_male", (0.08, 0.07, 0.06))]),
    # Nora: office suit, camel winter coat, ankle boots.
    "nora": dict(gender=0.0, age=27, height=0.66, weight=0.45, muscle=0.45, race=race(0.85, 0.0, 0.15),
                 skin="young_caucasian_female", hair="ponytail01", brows="eyebrow009",
                 eyes="brownlight",
                 clothes=[("female_elegantsuit01", None), ("punkduck_winter_coat", (0.36, 0.27, 0.18)),
                          ("toigo_ankle_boots_female", (0.12, 0.09, 0.07))]),
    # Nora at her desk, coat off (the photo taken of her in the office).
    "nora_desk": dict(gender=0.0, age=27, height=0.66, weight=0.45, muscle=0.45, race=race(0.85, 0.0, 0.15),
                      skin="young_caucasian_female", hair="ponytail01", brows="eyebrow009", eyes="brownlight",
                      clothes=[("female_elegantsuit01", None), ("toigo_ankle_boots_female", (0.12, 0.09, 0.07))]),
    # Mrs. Okafor, the night clerk: sweater, trousers, a bun.
    "clerk": dict(gender=0.0, age=52, height=0.6, weight=0.62, muscle=0.45, race=race(0.0, 1.0, 0.0),
                  skin="middleage_african_female", hair="bob02", brows="eyebrow010", eyes="brown",
                  clothes=[("janexx_old_female_sweater", None), ("toigo_wool_pants", (0.12, 0.12, 0.14)),
                           ("toigo_flats", (0.08, 0.07, 0.07))]),
    # Passers-by and passengers.
    "man_a": dict(gender=1.0, age=45, height=0.6, weight=0.65, muscle=0.5, race=race(0.6, 0.2, 0.2),
                  skin="middleage_caucasian_male", hair="short04", brows="eyebrow002", eyes="blue",
                  clothes=[("male_casualsuit05", None), ("elvs_male_flat_cap1", None), ("shoes01", None)]),
    "man_b": dict(gender=1.0, age=24, height=0.65, weight=0.45, muscle=0.55, race=race(0.0, 0.9, 0.1),
                  skin="young_african_male", hair="short01", brows="eyebrow003", eyes="brown",
                  clothes=[("elvs_hooded_sweat_jacket1", (0.12, 0.12, 0.14)), ("cortu_cargo_pants", None),
                           ("shoes06", None)]),
    "woman_a": dict(gender=0.0, age=33, height=0.62, weight=0.5, muscle=0.45, race=race(0.1, 0.0, 0.9),
                    skin="young_asian_female", hair="toigo_blunt_bob", brows="eyebrow006", eyes="brown",
                    clothes=[("mindfront_knitted_sweater_01", (0.2, 0.2, 0.22)),
                             ("toigo_wool_pants", (0.08, 0.08, 0.09)),
                             ("mindfront_cardigan_long_open_front", (0.12, 0.2, 0.17)),
                             ("toigo_ankle_boots_female", (0.07, 0.06, 0.06))]),
    "man_c": dict(gender=1.0, age=66, height=0.55, weight=0.6, muscle=0.4, race=race(0.9, 0.1, 0.0),
                  skin="old_caucasian_male", hair="short03", brows="eyebrow004", eyes="lightblue",
                  clothes=[("toigo_male_double-breasted_suit", None), ("mindfront_knitted_hat_01", (0.2, 0.18, 0.16)),
                           ("shoes01", None)]),
    "man_d": dict(gender=1.0, age=38, height=0.62, weight=0.5, muscle=0.5, race=race(0.3, 0.1, 0.6),
                  skin="young_asian_male", hair="cortu_short_messy_hair", brows="eyebrow002", eyes="brown",
                  clothes=[("toigo_male_suit_3", None), ("toigo_ankle_boots_male", None)]),
    "woman_b": dict(gender=0.0, age=58, height=0.58, weight=0.55, muscle=0.4, race=race(1.0, 0.0, 0.0),
                    skin="middleage_caucasian_female", hair="toigo_inverted_bob", brows="eyebrow009", eyes="bluegreen",
                    clothes=[("toigo_fisherman_sweater", (0.22, 0.2, 0.24)), ("toigo_wool_pants", None),
                             ("punkduck_winter_coat", (0.16, 0.14, 0.2)), ("toigo_flats", (0.08, 0.07, 0.07))]),
}


def age(years):
    # MakeHuman: 0.1875 = 11 years, 0.5 = 25, 1.0 = 90
    if years <= 25:
        return 0.1875 + (years - 11) / 14.0 * 0.3125
    return 0.5 + (years - 25) / 65.0 * 0.5


def asset(fname, subdir):
    p = AssetService.find_asset_absolute_path(fname, asset_subdir=subdir)
    if p is None:
        raise RuntimeError("missing asset " + subdir + "/" + fname)
    return p


def clear_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.materials, bpy.data.images, bpy.data.armatures):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def tint_material(obj, rgb, contrast=1.0):
    """Recolour obj's base colour image (glTF can't carry shader maths): desaturate,
    then multiply by rgb, so the cloth keeps its weave and folds."""
    import numpy as np
    for slot in obj.material_slots:
        m = slot.material
        if m is None or not m.use_nodes:
            continue
        for n in m.node_tree.nodes:
            name = n.image.name.lower() if n.type == "TEX_IMAGE" and n.image else ""
            if name and not any(k in name for k in ("normal", "_ao", "bump", "rough", "spec")):
                img = n.image
                px = np.empty(len(img.pixels), dtype=np.float32)
                img.pixels.foreach_get(px)
                px = px.reshape(-1, 4)
                lum = (px[:, 0] * 0.3 + px[:, 1] * 0.59 + px[:, 2] * 0.11)[:, None]
                lum = lum / max(float(lum.mean()), 0.05) * 0.5
                lum = 0.5 + (lum - 0.5) * contrast
                px[:, :3] = np.clip(lum * np.array(rgb, dtype=np.float32) * 2.0, 0, 1)
                img.pixels.foreach_set(px.ravel())
                img.update()
                break


def build(name, spec):
    clear_scene()
    macros = {"gender": spec["gender"], "age": age(spec["age"]), "muscle": spec["muscle"],
              "weight": spec["weight"], "proportions": 0.6, "height": spec["height"],
              "cupsize": 0.5, "firmness": 0.5, "race": spec["race"]}
    basemesh = HumanService.create_human(macro_detail_dict=macros)
    HumanService.set_character_skin(asset(spec["skin"] + ".mhmat", "skins"), basemesh, skin_type="GAMEENGINE")
    if spec.get("targets"):
        tdir = os.path.join(os.path.dirname(dynamic_import("mpfb.services.targetservice", "__file__")), "..", "data", "targets")
        for tname, w in globals()[spec["targets"]]:
            tp = os.path.abspath(os.path.join(tdir, tname + ".target.gz"))
            TargetService.load_target(basemesh, tp, weight=w)
            print("TARGET", tname, w)
    HumanService.add_builtin_rig(basemesh, "game_engine")
    parts = [("high-poly.mhclo", "eyes", "Eyes"),
             (spec["brows"] + ".mhclo", "eyebrows", "Eyebrows"),
             ("eyelashes01.mhclo", "eyelashes", "Eyelashes"),
             ("teeth_base.mhclo", "teeth", "Teeth")]
    if spec["hair"]:
        parts.append((spec["hair"] + ".mhclo", "hair", "Hair"))
    for fname, sub, kind in parts:
        HumanService.add_mhclo_asset(asset(fname, sub), basemesh, asset_type=kind, material_type="GAMEENGINE")
    eyes_img = os.path.join(os.path.dirname(asset("high-poly.mhclo", "eyes")), "..", "materials",
                            spec.get("eyes", "brown") + "_eye.png")
    tints = {}
    for cname, tint in spec["clothes"]:
        HumanService.add_mhclo_asset(asset(cname + ".mhclo", "clothes"), basemesh, asset_type="Clothes",
                                     material_type="GAMEENGINE")
        if tint:
            tints[cname.lower()] = tint

    root = ExportService.create_character_copy(basemesh, name_suffix="_x")
    body = ObjectService.find_object_of_type_amongst_nearest_relatives(root, "Basemesh")
    ExportService.bake_modifiers_remove_helpers(body, bake_masks=True, bake_subdiv=False,
                                                remove_helpers=True, also_proxy=True)
    keep = set([root] + list(ObjectService.get_list_of_children(root)))
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in keep:
        if "high-poly" in o.name:
            for slot in o.material_slots:
                for n in slot.material.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image and "normal" not in n.image.name.lower():
                        n.image = bpy.data.images.load(eyes_img)
                        break
        for cname, tint in tints.items():
            if cname in o.name.lower():
                tint_material(o, tint, spec.get("contrast", 1.0))

    # Smooth shading on every mesh (the clothes are low-poly and facet in a close light), and
    # pieces fitted closer to the body: scale about the head bone.
    if spec.get("smooth"):
        for o in keep:
            if o.type == "MESH":
                for poly in o.data.polygons:
                    poly.use_smooth = True
    if spec.get("fit"):
        arm = next(o for o in keep if o.type == "ARMATURE")
        hb = next(b for b in arm.data.bones if b.name.lower() == "head")
        centre = arm.matrix_world @ ((hb.head_local + hb.tail_local) * 0.5)
        from mathutils import Vector
        for o in keep:
            for key, (k, off) in spec["fit"].items():
                if o.type == "MESH" and key in o.name.lower():
                    inv = o.matrix_world.inverted()
                    for v in o.data.vertices:
                        w = o.matrix_world @ v.co
                        w = centre + (w - centre) * k + Vector(off)
                        v.co = inv @ w
                    print("FIT", o.name, k)

    # The hood's shadow, painted into vertex colours so it holds under any light: the forehead,
    # temples and the band of his eyes darker, fading out over the cheeks; the eyes themselves are a
    # separate mesh and stay bright, so they look out of the dark.
    if spec.get("hood_shade"):
        body = next(o for o in keep if o.name == "Human_x")
        eyes = next(o for o in keep if "high-poly" in o.name)
        dg0 = bpy.context.evaluated_depsgraph_get()
        eev = eyes.evaluated_get(dg0)
        em = eev.to_mesh()
        ez = sum((eev.matrix_world @ v.co).z for v in em.vertices) / len(em.vertices)
        eev.to_mesh_clear()
        # Positions as shown (shape keys and modifiers applied): v.co alone is the unshaped base mesh.
        dg = bpy.context.evaluated_depsgraph_get()
        ev = body.evaluated_get(dg)
        shown = [ev.matrix_world @ v.co for v in ev.to_mesh().vertices]
        mesh = body.data
        col = mesh.color_attributes.new("Col", "BYTE_COLOR", "POINT")
        assert len(shown) == len(mesh.vertices), (len(shown), len(mesh.vertices))
        for i, v in enumerate(mesh.vertices):
            w = shown[i]
            f = min(max((w.z - (ez - 0.035)) / 0.06, 0.0), 1.0)
            side = min(max((abs(w.x) - 0.035) / 0.05, 0.0), 1.0) * min(max((w.z - (ez - 0.09)) / 0.08, 0.0), 1.0)
            d = max(f * 0.78, side * 0.6)
            g = 1.0 - d
            col.data[i].color = (g, g * 0.98, g * 0.98, 1.0)
        mesh.color_attributes.active_color = col
        ev.to_mesh_clear()
        print("HOOD SHADE eye z", round(ez, 3), "head top", round(max(p.z for p in shown), 3),
              "dark verts", sum(1 for c in col.data if c.color[0] < 0.9))

    # Smaller textures: the game ships many people.
    for img in bpy.data.images:
        if img.size[0] == 0:
            continue
        n = img.name.lower()
        lim = 1024 if n.startswith(("young", "middleage", "old")) or "skin" in n else 512
        if any(k in n for k in ("_eye", "eyebrow", "eyelash", "teeth")):
            lim = 256
        if max(img.size) > lim:
            s = lim / max(img.size)
            img.scale(max(1, int(img.size[0] * s)), max(1, int(img.size[1] * s)))

    os.makedirs(OUT, exist_ok=True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    # Textures extracted by Godot from an earlier export of this character.
    import glob
    # (Only this character's: "evan_*" must not take "evan_bare_*" with it.)
    others = [n + "_" for n in CHARS if n != name and n.startswith(name + "_")]
    for old in glob.glob(os.path.join(OUT, name + "_*.png*")):
        if not any(os.path.basename(old).startswith(o) for o in others):
            os.remove(old)
    for o in bpy.data.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                              export_apply=True, export_animations=False,
                              export_image_format="AUTO", export_skins=True, export_morph=False,
                              export_vertex_color="ACTIVE")
    print("WROTE", path, os.path.getsize(path))


names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for n in (names or list(CHARS)):
    build(n, CHARS[n])
