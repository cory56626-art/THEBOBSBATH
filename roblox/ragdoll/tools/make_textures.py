"""Draw BONEBREAK's textures from scratch: blood splats and the crash-test marker disc.

    python3 tools/make_textures.py     # build/textures/*.png
    python3 tools/upload_assets.py     # uploads them and writes src/ReplicatedStorage/Assets.luau

Splats are white-to-grey shapes with transparency; the game tints them (Decal.Color3), so one set serves blood,
dark blood and scorch marks.
"""
from __future__ import annotations

import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "build", "textures")
SIZE = 256


def fbm(rng, n, octaves=5):
    """Smooth random noise (several octaves of upsampled random grids), roughly -1..1."""
    out = np.zeros((n, n))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        k = 4 * 2 ** o
        grid = rng.uniform(-1, 1, (k + 1, k + 1))
        img = Image.fromarray(((grid + 1) * 127.5).astype(np.uint8), "L").resize((n, n), Image.BICUBIC)
        out += (np.asarray(img).astype(float) / 127.5 - 1) * amp
        total += amp
        amp *= 0.55
    return out / total


def blob_field(rng, n=256):
    """A pool with a ragged, organic edge, thrown a little to one side, with spatter beyond it."""
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    # stretched along a random direction: blood lands moving
    ang = rng.uniform(0, 6.28)
    ca, sa = np.cos(ang), np.sin(ang)
    u = x * ca + y * sa
    v = -x * sa + y * ca
    stretch = rng.uniform(1.0, 1.5)
    r = np.hypot(u / stretch, v)
    field = rng.uniform(0.17, 0.23) - r + fbm(rng, n) * 0.09
    pool = np.clip(field * 80, 0, 1)
    # spatter: fine drops, denser on the thrown side
    for _ in range(rng.integers(25, 60)):
        side = rng.normal(0.6, 0.6)
        da = rng.normal(0, 0.9)
        dist = rng.uniform(0.22, 0.47)
        cx = (np.cos(da) * ca * side - np.sin(da) * sa) * dist
        cy = (np.cos(da) * sa * side + np.sin(da) * ca) * dist
        if abs(cx) > 0.47 or abs(cy) > 0.47:
            continue
        rad = rng.uniform(0.003, 0.016) * (1.2 - dist)
        pool = np.maximum(pool, np.clip((rad - np.hypot(x - cx, y - cy)) * 400, 0, 1))
    return pool


def splat(seed):
    rng = np.random.default_rng(seed)
    f = blob_field(rng, SIZE)
    img = Image.fromarray((f * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(1.2))
    alpha = np.asarray(img).astype(float) / 255
    # wet look: darker toward the edges (blood dries and thickens at the rim), a little shine in the middle
    edge = np.asarray(img.filter(ImageFilter.GaussianBlur(6))).astype(float) / 255
    shade = 0.72 + 0.28 * np.clip(edge * 1.3, 0, 1)
    rim = np.clip(alpha - edge, 0, 1) * 0.6
    lum = np.clip(shade - rim, 0, 1)
    rgb = np.stack([lum, lum, lum], -1)
    a = np.clip(alpha * 0.96, 0, 1)
    out = np.dstack([rgb, a])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def marker():
    """The crash-test marker: a disc in four quarters, black and yellow, with a thin black ring."""
    n = SIZE
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.hypot(x, y)
    q = ((x > 0) ^ (y > 0)).astype(float)
    yellow = np.array([1.0, 0.8, 0.1])
    black = np.array([0.06, 0.06, 0.07])
    rgb = np.where(q[..., None] > 0.5, yellow, black)
    ring = (r > 0.43) & (r < 0.48)
    rgb = np.where(ring[..., None], black, rgb)
    a = np.clip((0.48 - r) * n * 0.5, 0, 1)
    out = np.dstack([rgb, a])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def main():
    os.makedirs(OUT, exist_ok=True)
    for i in range(1, 5):
        splat(100 + i).save(os.path.join(OUT, f"splat{i}.png"))
    marker().save(os.path.join(OUT, "marker.png"))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
