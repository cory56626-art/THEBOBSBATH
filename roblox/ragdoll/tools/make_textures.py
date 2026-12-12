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


def rgba(rgb, a):
    out = np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def tile_noise(rng, n, k):
    """Noise that tiles: a random grid wrapped around, upsampled."""
    grid = rng.uniform(-1, 1, (k, k))
    grid = np.pad(grid, ((0, 1), (0, 1)), mode="wrap")
    img = Image.fromarray(((grid + 1) * 127.5).astype(np.uint8), "L").resize((n + n // k, n + n // k), Image.BICUBIC)
    return np.asarray(img).astype(float)[:n, :n] / 127.5 - 1


def chainlink():
    """Diamond wire mesh with see-through holes; tiles both ways."""
    n, period, w = 256, 64, 7.0
    y, x = np.mgrid[0:n, 0:n].astype(float)
    a = (x + y) % period
    b = (x - y) % period
    da = np.minimum(a, period - a)
    db = np.minimum(b, period - b)
    wa = np.clip((w / 2 - da) / 1.2, 0, 1)
    wb = np.clip((w / 2 - db) / 1.2, 0, 1)
    alpha = np.maximum(wa, wb)
    # round wire: lighter along its middle; the over-and-under twists catch the light where wires cross
    shade = 0.55 + 0.45 * np.maximum(wa * np.clip(1 - da / (w / 2), 0, 1) ** 0.5, wb * np.clip(1 - db / (w / 2), 0, 1) ** 0.5)
    lum = np.clip(shade, 0, 1) * 0.85
    rgb = np.stack([lum * 0.95, lum * 0.97, lum], -1)
    return rgba(rgb, alpha)


def corrugated():
    """Ribbed steel siding, near white so the game tints it; rust and grime streaks for wear."""
    rng = np.random.default_rng(7)
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(float)
    phase = (x % 32) / 32
    rib = np.where(phase < 0.5, 0.82 + 0.18 * np.sin(phase * 2 * np.pi), 0.82 - 0.22 * np.sin((phase - 0.5) * 2 * np.pi))
    streak = np.clip(tile_noise(rng, n, 32)[:, :1] * 0 + tile_noise(rng, n, 16), -1, 1)
    vert = np.asarray(Image.fromarray(((streak + 1) * 127.5).astype(np.uint8), "L").resize((n, 8)).resize((n, n),
                      Image.BICUBIC)).astype(float) / 127.5 - 1
    grime = 1 - np.clip(vert * 0.12 + 0.04, 0, 0.2)
    spots = np.clip(tile_noise(rng, n, 12) * 3.0 - 2.3, 0, 1) * 0.6
    lum = rib * grime
    rgb = np.stack([lum, lum, lum], -1)
    rust = np.array([0.55, 0.32, 0.18])
    rgb = rgb * (1 - spots[..., None] * 0.65) + rust * spots[..., None] * 0.65
    return rgba(rgb, np.ones((n, n)))


def hazard():
    """Worn yellow-and-black diagonal stripes."""
    rng = np.random.default_rng(11)
    n = 128
    y, x = np.mgrid[0:n, 0:n].astype(float)
    band = ((x + y) % 64) < 32
    yellow = np.array([0.95, 0.74, 0.1])
    black = np.array([0.08, 0.08, 0.09])
    rgb = np.where(band[..., None], yellow, black)
    wear = np.clip(tile_noise(rng, n, 16) * 1.6 - 0.9, 0, 1)
    scuff = np.array([0.45, 0.43, 0.4])
    rgb = rgb * (1 - wear[..., None] * 0.6) + scuff * wear[..., None] * 0.6
    return rgba(rgb, np.ones((n, n)))


def dust():
    """A soft puff of dust for particles: white, so particles colour it."""
    rng = np.random.default_rng(5)
    n = 128
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.hypot(x, y) * 2
    lumps = fbm(rng, n, 4) * 0.35
    a = np.clip(1 - r + lumps, 0, 1) ** 1.6
    a = np.asarray(Image.fromarray((a * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(2))) / 255.0
    return rgba(np.ones((n, n, 3)), a * 0.9)


def oil():
    """A dark stain soaked into concrete, with a lighter ring where it dried."""
    rng = np.random.default_rng(21)
    n = 256
    y, x = np.mgrid[0:n, 0:n] / n - 0.5
    r = np.hypot(x * rng.uniform(0.9, 1.3), y)
    field = 0.36 - r + fbm(rng, n) * 0.12
    a = np.clip(field * 9, 0, 1)
    inner = np.clip(field * 4, 0, 1)
    lum = 0.25 + 0.25 * (1 - inner)
    rgb = np.stack([lum, lum * 0.95, lum * 0.9], -1)
    return rgba(rgb, a * (0.45 + 0.35 * inner))


def grime():
    """Streaks running down a wall from its top edge."""
    rng = np.random.default_rng(31)
    n = 256
    y, x = np.mgrid[0:n, 0:n] / n
    cols = np.asarray(Image.fromarray((rng.uniform(0, 1, (1, 48)) * 255).astype(np.uint8), "L").resize((n, 1),
                      Image.BICUBIC)).astype(float)[0] / 255
    length = 0.15 + cols ** 2 * 0.8
    a = np.clip(1 - y / length[None, :], 0, 1) ** 1.5 * (0.35 + 0.5 * cols[None, :])
    a = a + np.clip(1 - y * 6, 0, 1) * 0.35
    a *= 0.7 + 0.3 * (fbm(rng, n, 4) + 1) / 2
    lum = 0.18
    return rgba(np.full((n, n, 3), lum), np.clip(a, 0, 0.85))


def skid():
    """A tyre's skid mark across the tile (tiles along its length)."""
    rng = np.random.default_rng(41)
    n = 256
    y, x = np.mgrid[0:n, 0:n].astype(float)
    v = np.abs(y - n / 2) / (n / 2)
    tread = 0.8 + 0.2 * np.sin(x / n * np.pi * 2 * 24)
    a = np.clip((0.55 - v) * 6, 0, 1) * tread
    a *= 0.55 + 0.45 * (tile_noise(rng, n, 16) + 1) / 2
    fade = 0.75 + 0.25 * (tile_noise(rng, n, 4) + 1) / 2
    return rgba(np.full((n, n, 3), 0.07), np.clip(a * fade * 0.85, 0, 1))


# a clear desert sky late in the afternoon, by elevation only (deep blue overhead, warm haze at the horizon), so the
# cube's faces meet without seams whichever way Roblox turns them; the dynamic clouds and the sun go on top
SKY = [(-90, (196, 176, 150)), (-2, (214, 196, 170)), (0, (236, 216, 188)), (3, (226, 216, 200)),
       (9, (196, 206, 214)), (20, (150, 182, 216)), (40, (100, 148, 206)), (65, (70, 122, 192)), (90, (58, 108, 182))]


def sky_color(elev_deg):
    e = np.clip(elev_deg, -90, 90)
    xs = np.array([k for k, _ in SKY], float)
    out = np.zeros(e.shape + (3,))
    for c in range(3):
        ys = np.array([v[c] for _, v in SKY], float) / 255.0
        # interpolate in linear light, so the blend doesn't go muddy
        out[..., c] = np.interp(e, xs, ys ** 2.2) ** (1 / 2.2)
    return out


def sky_face(kind, n=1024):
    v, u = np.mgrid[0:n, 0:n]
    u = (u + 0.5) / n * 2 - 1
    v = (v + 0.5) / n * 2 - 1
    if kind == "side":
        dx, dy, dz = u, -v, np.ones_like(u)
    elif kind == "up":
        dx, dy, dz = u, np.ones_like(u), v
    else:
        dx, dy, dz = u, -np.ones_like(u), v
    elev = np.degrees(np.arcsin(dy / np.sqrt(dx * dx + dy * dy + dz * dz)))
    rgb = sky_color(elev)
    rgb += np.random.default_rng(7).uniform(-0.5, 0.5, rgb.shape) / 255.0  # dither: no banding in the gradient
    return Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")


def main():
    os.makedirs(OUT, exist_ok=True)
    for kind in ("side", "up", "dn"):
        sky_face(kind).save(os.path.join(OUT, f"sky_{kind}.png"))
    for i in range(1, 5):
        splat(100 + i).save(os.path.join(OUT, f"splat{i}.png"))
    marker().save(os.path.join(OUT, "marker.png"))
    for name, fn in (("chainlink", chainlink), ("corrugated", corrugated), ("hazard", hazard), ("dust", dust),
                     ("oil", oil), ("grime", grime), ("skid", skid)):
        fn().save(os.path.join(OUT, f"{name}.png"))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
