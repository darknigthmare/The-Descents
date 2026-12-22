#!/usr/bin/env python3
"""Tileable sea surface for shaders/water.gdshader (fixed seed, no source image).

R, G: slope along X and Z. B: crest sharpness. A: foam lace.
Usage: python3 tools/generate_water_field.py [output.png]
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(1103)
freq = np.fft.fftfreq(N, 1.0 / N)
kx, kz = np.meshgrid(freq, freq)
k = np.hypot(kx, kz)
k[0, 0] = 1.0

# Wind sea: steep k^-4.3 tail, peak near six waves per tile, spread downwind.
heading = (kx * 0.88 + kz * 0.47) / k
power = np.exp(-(5.0 / k) ** 2) * k ** -4.3 * (0.12 + 0.88 * heading ** 2) * np.exp(-(k / 70.0) ** 2)
power[0, 0] = 0.0
wave = np.fft.fft2(rng.standard_normal((N, N))) * np.sqrt(power)
real = lambda spectrum: np.fft.ifft2(spectrum).real
slope_x, slope_z = real(1j * kx * wave), real(1j * kz * wave)
scale = np.sqrt((slope_x ** 2 + slope_z ** 2).mean() / 2.0)
# Crests gather where a choppy displacement folds the surface.
crest = real(k * wave * np.exp(-(k / 26.0) ** 2))
crest = np.clip(0.5 + crest / crest.std() * 0.17, 0.0, 1.0)

# Foam: distance between the two nearest bubbles leaves connected filaments.
def lace(cells):
    points = (np.stack(np.meshgrid(range(cells), range(cells)), -1) + rng.random((cells, cells, 2))) / cells
    y, x = np.mgrid[0:N, 0:N] / N
    near = np.full((2, N, N), 9.0)
    cy, cx = (y * cells).astype(int), (x * cells).astype(int)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            p = points[(cy + dy) % cells, (cx + dx) % cells]
            d = np.hypot((p[..., 0] - x + 0.5) % 1.0 - 0.5, (p[..., 1] - y + 0.5) % 1.0 - 0.5) * cells
            near = np.sort(np.concatenate([near, d[None]]), 0)[:2]
    return 1.0 - np.clip((near[1] - near[0]) / 0.55, 0.0, 1.0)

foam = 0.5 * lace(9) + 0.3 * lace(21) + 0.2 * lace(47)
foam = (foam - foam.min()) / (foam.max() - foam.min())

encode = lambda slope: np.clip(0.5 + slope / scale / 8.0, 0.0, 1.0)
pixels = np.stack([encode(slope_x), encode(slope_z), crest, foam], -1)
target = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).parents[1] / "prototype/assets/weather/houle_nacre.png"
Image.fromarray((pixels * 255 + 0.5).astype("uint8"), "RGBA").save(target, optimize=True)
print(target, target.stat().st_size)
