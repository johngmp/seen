# Evan's eyes: MakeHuman's grey eye with the pupils shrunk to pinpoints and the irises a little paler.
# Writes "evanpale_eye.png" next to the MakeHuman eye materials, for tools/make_characters.py (eyes="evanpale").
#   python3 tools/make_evan_eye.py <mpfb eyes/materials dir>
import sys, os
import numpy as np
from PIL import Image

d = sys.argv[1]
im = np.asarray(Image.open(os.path.join(d, "grey_eye.png")).convert("RGBA")).astype(np.float32)
h, w = im.shape[:2]
out = im.copy()
PUPIL, IRIS, NEW = 34.0, 92.0, 15.0
for cx, cy in ((720, 300), (300, 720)):
    # find the true pupil centre: the darkest spot near the guess
    y0, x0 = cy - 40, cx - 40
    win = im[y0:y0 + 80, x0:x0 + 80, :3].sum(2)
    iy, ix = np.unravel_index(np.argmin(win), win.shape)
    cy, cx = y0 + iy, x0 + ix
    ys, xs = np.mgrid[0:h, 0:w]
    dx, dy = xs - cx, ys - cy
    r = np.sqrt(dx * dx + dy * dy)
    m = r < IRIS
    src_r = np.where(r < NEW, r * PUPIL * 0.8 / NEW, PUPIL + 7 + (r - NEW) * (IRIS - PUPIL - 7) / (IRIS - NEW))
    k = np.where(r > 0, src_r / np.maximum(r, 1e-6), 0)
    sx = np.clip(cx + dx * k, 0, w - 1).astype(int)
    sy = np.clip(cy + dy * k, 0, h - 1).astype(int)
    samp = im[sy, sx]
    # paler iris: lift and desaturate the ring between the new pupil and the iris edge
    ring = (r >= NEW) & m
    lum = samp[..., :3].mean(-1, keepdims=True)
    pale = samp.copy()
    fade = np.clip((IRIS - r) / 12.0, 0, 1)[..., None]
    pale[..., :3] = samp[..., :3] + (np.clip(samp[..., :3] * 0.7 + lum * 0.15 + 50, 0, 255) - samp[..., :3]) * fade
    samp = np.where(ring[..., None], pale, samp)
    out = np.where(m[..., None], samp, out)
Image.fromarray(out.astype(np.uint8)).save(os.path.join(d, "evanpale_eye.png"))
print("WROTE", os.path.join(d, "evanpale_eye.png"))
