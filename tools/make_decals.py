#!/usr/bin/env python3
"""Turn ambientCG decal downloads into RGBA PNG decals for Godot's Decal node.

Usage: python3 tools/make_decals.py <dir with ambientCG folders>
Writes assets/decals/*.png. Needs ImageMagick (`convert`).
- Leaking*: the leak height map becomes the alpha of a grime-coloured (and a rust-coloured) streak.
- GraffitiSet001: the 4x4 atlas is cut into 16 tags, albedo + opacity.
- ChewingGum*: albedo + opacity.
"""
import os, subprocess, sys

src = sys.argv[1]
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "decals")
os.makedirs(out, exist_ok=True)

def run(*a):
    subprocess.run(["convert", *a], check=True)

for d in sorted(os.listdir(src)):
    p = os.path.join(src, d)
    if d.startswith("Leaking"):
        # The roughness map holds the streaks (wet = smoother). Turn "smoother than the wall" into
        # alpha, strongest at the top where the water comes in, fading out toward the floor, with
        # soft sides.
        from PIL import Image
        import numpy as np
        r = np.asarray(Image.open(os.path.join(p, f"{d}_rough.jpg")).convert("L").resize((512, 512))).astype(np.float32)
        streak = np.clip((np.percentile(r, 92) - r) / 22.0, 0.0, 1.0)
        yy, xx = np.mgrid[0:512, 0:512] / 511.0
        fall = np.clip(1.0 - yy * 0.8, 0.0, 1.0) ** 1.1
        sides = np.clip(np.minimum(xx, 1.0 - xx) / 0.18, 0.0, 1.0)
        top = np.clip(yy / 0.04, 0.0, 1.0)
        alpha = np.clip((0.3 + 1.0 * streak) * fall * sides * top * 1.2, 0.0, 1.0)
        for tag, col in (("grime", (40, 35, 28)), ("rust", (92, 50, 22))):
            rgba = np.zeros((512, 512, 4), np.uint8)
            rgba[..., 0], rgba[..., 1], rgba[..., 2] = col
            rgba[..., 3] = (alpha * 255).astype(np.uint8)
            Image.fromarray(rgba).save(os.path.join(out, f"leak_{d[7:].lower()}_{tag}.png"))
        print("decal", d)
    elif d.startswith("GraffitiSet"):
        a = os.path.join(p, f"{d}_albedo.jpg")
        o = os.path.join(p, f"{d}_opacity.jpg")
        for i in range(16):
            x, y = (i % 4) * 256, (i // 4) * 256
            crop = f"256x256+{x}+{y}"
            run("(", a, "-crop", crop, "+repage", ")", "(", o, "-crop", crop, "+repage", ")",
                "-alpha", "off", "-compose", "CopyOpacity", "-composite", os.path.join(out, f"graffiti_{i:02d}.png"))
        print("decal", d)
    elif d.startswith("ChewingGum"):
        run(os.path.join(p, f"{d}_albedo.jpg"), "-resize", "512x512", "(", os.path.join(p, f"{d}_opacity.jpg"), "-resize", "512x512", ")",
            "-alpha", "off", "-compose", "CopyOpacity", "-composite", os.path.join(out, f"gum_{d[-3:]}.png"))
        print("decal", d)
