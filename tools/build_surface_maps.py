"""Relief and occlusion maps read from the authored colour of each surface.

    pip install numpy pillow scipy
    python3 tools/build_surface_maps.py

Joints, pores, fibres and scratches are where the colour says they are: the
height comes from its luminance at three scales, wrapped at the edges. Writes
<id>_normal.png and <id>_orm.png (red: occlusion, green: roughness, blue:
height) beside the albedo. Approximations, not scanned data.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

ROOT = Path(__file__).resolve().parents[1] / "prototype/assets/materials"
SIZE = 512
# relief: slope strength. dark: how much dark means deep. fine, broad: share of
# each scale. rough: how far roughness follows the height.
SPECS = {
    "salt_concrete": dict(relief=1.8, dark=0.7, fine=0.6, broad=1.0, rough=0.16),
    "smoked_oak": dict(relief=1.6, dark=0.6, fine=0.7, broad=0.5, rough=0.22),
    "dark_stone": dict(relief=1.4, dark=0.6, fine=0.5, broad=0.7, rough=0.30),
    "brushed_steel": dict(relief=1.0, dark=0.6, fine=1.0, broad=0.1, rough=0.30),
    "rescue_red_paint": dict(relief=1.4, dark=1.0, fine=0.6, broad=0.6, rough=0.26),
    "black_rubber": dict(relief=1.8, dark=0.8, fine=1.0, broad=0.4, rough=0.12),
    "teal_carpet": dict(relief=3.2, dark=1.0, fine=1.2, broad=0.4, rough=0.06),
    "porcelain_tile": dict(middle=0.22, relief=2.0, dark=1.0, fine=0.2, broad=1.0, rough=0.45),
    "ivory_terrazzo": dict(relief=0.8, dark=0.4, fine=0.4, broad=0.4, rough=0.22),
    "kitchen_sage_tile": dict(middle=0.22, relief=2.0, dark=1.0, fine=0.2, broad=1.0, rough=0.35),
    "linen_wallpaper": dict(relief=0.9, dark=0.35, fine=1.0, broad=0.1, rough=0.08),
    "antistatic_floor": dict(relief=1.4, dark=0.8, fine=0.6, broad=0.8, rough=0.20),
}


def blur(x, s):
    return gaussian_filter(x, s, mode="wrap")


for path in sorted(ROOT.glob("*/*.png")):
    spec = SPECS.get(path.stem)
    if not spec:
        continue
    rgb = np.asarray(Image.open(path).convert("RGB").resize((SIZE, SIZE), Image.LANCZOS), float) / 255
    grey = rgb @ [0.30, 0.59, 0.11]
    fine = grey - blur(grey, 2)
    middle = blur(grey, 1) - blur(grey, 9)
    broad = blur(grey, 3) - blur(grey, 40)

    def unit(x):
        return np.clip(x / (3 * x.std() + 1e-6), -1, 1)

    h = unit(fine) * spec["fine"] * 0.30 + unit(middle) * spec.get("middle", 0.6) + unit(broad) * spec["broad"] * 0.5
    # Dark is deep, pale only a little raised.
    h = np.where(h < 0, h * spec["dark"], h * 0.5)
    h = blur(h, 0.6)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * spec["relief"]
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * spec["relief"]
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    # A hollow is shaded by what stands around it, near and far.
    hollow = np.clip(blur(h, 4) - h, 0, None) * 0.9 + np.clip(blur(h, 14) - blur(h, 2), 0, None) * 0.9
    ao = np.clip(1 - hollow, 0.35, 1)
    # Worn heights are smoother, hollows hold dust.
    rough = np.clip(0.86 - unit(blur(h, 1.5)) * spec["rough"], 0.35, 1)
    low, high = np.percentile(h, [1, 99])
    orm = np.stack([ao, rough, np.clip((h - low) / (high - low), 0, 1)], -1)
    for name, data in (("normal", n * 0.5 + 0.5), ("orm", orm)):
        Image.fromarray((data * 255 + 0.5).astype("u1")).save(path.with_name(f"{path.stem}_{name}.png"), optimize=True)
    print(path.stem, "slope", round(float(np.abs(gx).mean()), 3), "ao", round(float(ao.mean()), 3), "seam", round(float(np.abs(h[:, 0] - h[:, -1]).mean() / np.abs(np.diff(h, axis=1)).mean()), 2))


def hide():
    """The skin of the beasts, made here from cells and folds: relief, then
    occlusion and roughness, then the deep seams where embers may show."""
    rng = np.random.default_rng(6)
    y, x = np.mgrid[0:SIZE, 0:SIZE] / SIZE

    def seams(count, soft):
        points = rng.random((count, 2))
        first, second = np.full((SIZE, SIZE), 9.0), np.full((SIZE, SIZE), 9.0)
        for px, py in points:
            dx, dy = np.abs(x + bend[0] - px) % 1, np.abs(y + bend[1] - py) % 1
            far = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
            second = np.where(far < first, first, np.minimum(second, far))
            first = np.minimum(first, far)
        return np.clip((second - first) * count ** 0.5 / soft, 0, 1)

    clouds = [blur(rng.normal(size=(SIZE, SIZE)), s) for s in (22, 22, 9, 1.2)]
    clouds = [c / c.std() for c in clouds]
    bend = clouds[0] * 0.012, clouds[1] * 0.012
    plates, scales = seams(26, 0.30) ** 0.6, seams(620, 0.45) ** 0.7
    folds = np.sin(2 * np.pi * (x * 3 + y * 11) + clouds[2] * 2.2)
    h = plates * 0.55 + scales * 0.26 + folds * 0.10 + clouds[3] * 0.035 + clouds[2] * 0.05
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 3.4, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 3.4
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    deep = np.clip((h - blur(h, 12)) * 1.6, -1, 0)
    out = ROOT / "betes"
    out.mkdir(exist_ok=True)

    def save(a, name):
        Image.fromarray((np.clip(a, 0, 1) * 255).round().astype("u1")).save(out / (name + ".png"))
    save(n * 0.5 + 0.5, "cuir_normal")
    save(np.stack([1 + deep, 0.62 - 0.3 * deep + 0.05 * clouds[3], h], -1), "cuir_orm")
    save(np.clip(0.78 + 0.3 * (h - h.mean()) + 0.06 * clouds[2], 0, 1)[..., None] * np.array([1, 0.97, 0.94]), "cuir")
    save((1 - np.clip(plates * 2.4, 0, 1)) ** 1.5 * np.clip(0.55 + 0.5 * clouds[0], 0, 1), "cuir_braise")


hide()
