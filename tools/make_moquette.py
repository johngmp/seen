"""Generate the Line 2 seat moquette: a dense woven transit pattern (original design).

Writes assets/textures/moquette/moquette_albedo.png (512x512, tiles seamlessly)."""
import os
import random
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "textures", "moquette")
S = 512
T = 64  # motif tile

NAVY = (22, 26, 46)
TEAL = (18, 120, 124)
ORANGE = (214, 118, 30)
MAROON = (120, 30, 48)
CREAM = (206, 192, 160)


def motif() -> Image.Image:
    im = Image.new("RGB", (T, T), NAVY)
    d = ImageDraw.Draw(im)
    # Teal diamond lattice.
    c = T // 2
    d.polygon([(c, 6), (T - 6, c), (c, T - 6), (6, c)], outline=TEAL, width=4)
    # Orange square in the middle, maroon ring around it.
    d.rectangle([c - 6, c - 6, c + 5, c + 5], fill=ORANGE)
    d.rectangle([c - 10, c - 10, c + 9, c + 9], outline=MAROON, width=2)
    # Cream ticks at the tile corners (join into a cross across tiles).
    for (x, y) in [(0, 0), (T, 0), (0, T), (T, T)]:
        d.rectangle([x - 3, y - 9, x + 2, y + 8], fill=CREAM)
        d.rectangle([x - 9, y - 3, x + 8, y + 2], fill=CREAM)
    # Small maroon dots on the diamond's edges.
    for (x, y) in [(c // 2 + 3, c // 2 + 3), (T - c // 2 - 4, c // 2 + 3), (c // 2 + 3, T - c // 2 - 4), (T - c // 2 - 4, T - c // 2 - 4)]:
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=TEAL)
    return im


def main() -> None:
    os.makedirs(ROOT, exist_ok=True)
    tile = motif()
    im = Image.new("RGB", (S, S))
    for y in range(0, S, T):
        for x in range(0, S, T):
            im.paste(tile, (x, y))
    a = np.asarray(im).astype(np.float32)
    # Woven texture: fine alternating warp/weft rows plus random fibre fleck, and some wear.
    rng = np.random.default_rng(7)
    yy, xx = np.mgrid[0:S, 0:S]
    weave = 1.0 + 0.07 * np.sign(np.sin(xx * np.pi / 2) * np.sin(yy * np.pi / 2))
    fleck = 1.0 + rng.normal(0, 0.07, (S, S))
    wear = 1.0 - 0.10 * (0.5 + 0.5 * np.sin(xx / S * 2 * np.pi) * np.cos(yy / S * 4 * np.pi))
    a *= (weave * fleck * wear)[..., None]
    a = np.clip(a * 0.92, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(os.path.join(ROOT, "moquette_albedo.png"))
    print("wrote moquette_albedo.png")


if __name__ == "__main__":
    random.seed(1)
    main()
