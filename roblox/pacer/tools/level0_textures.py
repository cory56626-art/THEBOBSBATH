"""Level 0's surfaces, painted procedurally: the yellow wallpaper, the moist carpet and its damp patches, the drop
ceiling tiles, the louvered closet doors and wet spots. Every texture tiles seamlessly (all noise is periodic).

    python3 tools/level0_textures.py      -> build/textures/*.png (and build/textures/sheet.png, a preview)
    python3 tools/upload_textures.py      -> uploads them as Decals

Pixel scales (WorldBuild.luau sets StudsPerTile to match):
    wallpaper   800 x 1024 = 8.2 studs along the wall x the full wall height (10.5 studs), baseboard included
    carpet      1024 x 1024 = 8 x 8 studs
    damp        1024 x 1024 = 48 x 48 studs, an overlay of darker damp patches (alpha)
    ceiling     1024 x 1024 = 8.8 x 8.8 studs: 4 x 4 two-foot tiles in their grid
    door        512 x 1024, one louvered closet door
    wet         256 x 256, a wet spot on the carpet (alpha)
"""
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "build", "textures")


def pnoise(h, w, scale, seed):
    """periodic smooth noise, 0..1: white noise low-passed with a gaussian of `scale` pixels"""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((h, w)))
    ky = np.fft.fftfreq(h)[:, None]
    kx = np.fft.fftfreq(w)[None, :]
    k2 = kx * kx + ky * ky
    out = np.real(np.fft.ifft2(f * np.exp(-k2 * (np.pi * scale) ** 2 * 2)))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def fbm(h, w, scales, seed):
    tot = np.zeros((h, w))
    amp_sum = 0
    for i, (s, a) in enumerate(scales):
        tot += pnoise(h, w, s, seed + i * 17) * a
        amp_sum += a
    return tot / amp_sum


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, rgb, alpha=None):
    os.makedirs(OUT, exist_ok=True)
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    if alpha is not None:
        a = np.clip(alpha * 255, 0, 255).astype(np.uint8)
        img = Image.fromarray(np.dstack([rgb, a]), "RGBA")
    else:
        img = Image.fromarray(rgb, "RGB")
    img.save(os.path.join(OUT, name + ".png"), optimize=True)
    return img


def wallpaper():
    H, W = 1024, 800  # 97.5 px per stud both ways
    ppu = H / 10.5
    y = np.arange(H)[:, None] / H  # 0 at the ceiling, 1 at the floor
    x = np.arange(W)[None, :]
    base = np.array([210, 186, 104], float)  # mono-yellow
    # vertical stripes: broad bands of a slightly different yellow, with a faint pinstripe between
    band = (x // 49) % 2
    stripe = 1 + 0.022 * band + np.zeros((H, 1))
    pin = np.exp(-(((x % 49) - 0.5) ** 2) / 1.2) * 0.05
    stripe -= pin
    # a faint diamond motif down the lighter bands
    cx = (x % 98) - 73.5
    cy = ((np.arange(H)[:, None]) % 64) - 32
    diamond = np.abs(cx) / 10 + np.abs(cy) / 16
    motif = np.where((band == 1), np.exp(-((diamond - 1) ** 2) / 0.02) * 0.035, 0)
    stripe -= motif
    # paper grain and blotchy ageing
    grain = pnoise(H, W, 0.7, 1) - 0.5
    blotch = fbm(H, W, [(60, 1), (20, 0.6), (6, 0.3)], 2) - 0.5
    shade = stripe * (1 + grain * 0.07 + blotch * 0.12)
    # seams between the paper strips (every 2.05 studs), slightly lifted
    seam = np.zeros((1, W))
    for sx in range(0, W, 200):
        seam += np.exp(-((x - sx - 1) ** 2) / 0.8) * 0.16 - np.exp(-((x - sx - 3) ** 2) / 1.5) * -0.04
    shade = shade * (1 - seam)
    # damp: tide-line stains rising from the floor, ragged at the top, darkest at the line
    edge = 0.80 - 0.10 * fbm(1, W, [(40, 1), (10, 0.4)], 3)[0][None, :]
    wet = smooth(y, edge - 0.02, edge + 0.08)
    tide = np.exp(-((y - edge) ** 2) / 0.0004) * 0.32
    edge2 = 0.88 - 0.05 * fbm(1, W, [(25, 1), (8, 0.5)], 4)[0][None, :]
    tide2 = np.exp(-((y - edge2) ** 2) / 0.0003) * 0.22
    damp = np.clip(wet * 0.14 + tide * 0.22 + tide2 * 0.2, 0, 0.5)
    # drip streaks from the ceiling here and there
    streak = np.zeros((H, W))
    rng = np.random.default_rng(5)
    for _ in range(5):
        sx, length, width = rng.uniform(0, W), rng.uniform(0.25, 0.7), rng.uniform(2, 6)
        dx = np.minimum(np.abs(x - sx), W - np.abs(x - sx))
        streak += np.exp(-dx ** 2 / (2 * width ** 2)) * np.clip(1 - y / length, 0, 1) ** 1.5 * 0.12
    col = base[None, None, :] * shade[:, :, None]
    damp_col = np.array([118, 96, 48], float)
    k = (damp + streak)[:, :, None]
    col = col * (1 - k) + damp_col * k
    # shadow under the ceiling
    col *= (1 - 0.18 * np.exp(-y / 0.012))[:, :, None]
    # the baseboard: 0.45 studs of yellowed painted wood
    bb = int(0.45 * ppu)
    by = np.arange(H)[:, None]
    board = by >= H - bb
    wood = np.array([196, 180, 132], float) * (1 + (pnoise(H, W, 1.5, 7)[:, :, None] - 0.5) * 0.08)
    wood *= (1 - 0.25 * smooth(by.astype(float), H - 6, H)[:, :, None])  # grime at the floor
    col = np.where(board[:, :, None], wood, col)
    top = (by >= H - bb - 2) & (by < H - bb)
    col = np.where(top[:, :, None], col * 0.72, col)  # the shadow line on its top edge
    hl = (by == H - bb)
    col = np.where(hl[:, :, None], np.minimum(col * 1.2, 255), col)
    return save("wallpaper", col)


def carpet():
    N = 1024  # 128 px per stud
    base = np.array([160, 137, 80], float)
    fibre = pnoise(N, N, 0.6, 11) - 0.5
    tufts = pnoise(N, N, 2.2, 12) - 0.5
    mottle = fbm(N, N, [(30, 0.7), (10, 0.4)], 13) - 0.5
    shade = 1 + fibre * 0.32 + tufts * 0.22 + mottle * 0.16
    col = base[None, None, :] * shade[:, :, None]
    # slightly greener and darker where it's damp
    damp = smooth(fbm(N, N, [(70, 1), (25, 0.5)], 14), 0.55, 0.75)[:, :, None]
    col = col * (1 - damp * 0.05)
    return save("carpet", col)


def damp():
    N = 1024
    n = fbm(N, N, [(110, 1), (40, 0.6), (12, 0.3)], 21)
    a = smooth(n, 0.56, 0.78) * 0.5
    ring = np.exp(-((n - 0.56) ** 2) / 0.0004) * 0.25  # the drying edge of a damp patch is darker
    a = np.clip(a + ring, 0, 0.6)
    col = np.zeros((N, N, 3)) + np.array([62, 50, 24], float)
    return save("damp", col, a)


def ceiling():
    N, T = 1024, 256  # four 2-ft tiles a side
    y, x = np.mgrid[0:N, 0:N]
    tile_i = (x // T) + 4 * (y // T)
    rng = np.random.default_rng(31)
    tone = rng.uniform(-0.035, 0.03, 16)[tile_i]
    base = np.array([226, 219, 190], float)
    # fissured mineral-fibre: small dark pits and worms
    pits = smooth(pnoise(N, N, 1.1, 32), 0.70, 0.84) * 0.22
    worms = smooth(np.abs(pnoise(N, N, 3.0, 33) - 0.5), 0.0, 0.03)
    worms = (1 - worms) * smooth(pnoise(N, N, 12, 34), 0.5, 0.7) * 0.12
    grain = (pnoise(N, N, 0.6, 35) - 0.5) * 0.06
    shade = 1 + tone - pits - worms + grain
    col = base[None, None, :] * shade[:, :, None]
    # water stains on a couple of tiles: brown rings
    for t in rng.choice(16, 3, replace=False):
        cx, cy = (t % 4) * T + rng.uniform(60, 196), (t // 4) * T + rng.uniform(60, 196)
        r = rng.uniform(35, 80)
        d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) * (1 + (pnoise(N, N, 8, 40 + int(t)) - 0.5) * 0.6)
        inside = smooth(r - d, 0, 25) * 0.18
        rim = np.exp(-((d - r) ** 2) / 18) * 0.35
        k = np.clip(inside + rim, 0, 0.5)[:, :, None] * (tile_i == t)[:, :, None]
        col = col * (1 - k) + np.array([150, 112, 55], float) * k
    # the T-bar grid: light grey metal with a shadow line
    gx = np.minimum(x % T, T - (x % T))
    gy = np.minimum(y % T, T - (y % T))
    g = np.minimum(gx, gy)
    bar = g < 4
    col = np.where(bar[:, :, None], np.array([206, 204, 192], float) * (1 + grain[:, :, None] * 0.3), col)
    shadow = (g >= 4) & (g < 8)
    col = np.where(shadow[:, :, None], col * 0.86, col)
    return save("ceiling", col)


def door():
    H, W = 1024, 512
    y, x = np.mgrid[0:H, 0:W].astype(float)
    paint = np.array([214, 204, 166], float)
    grain = (pnoise(H, W, 1.0, 51) - 0.5) * 0.05 + (pnoise(H, W, 12, 52) - 0.5) * 0.06
    shade = np.ones((H, W)) + grain
    stile = 52
    panels = [(70, 470), (560, 960)]  # louvered panels, top and bottom
    in_panel = np.zeros((H, W), bool)
    for (a, b) in panels:
        in_panel |= (x > stile) & (x < W - stile) & (y > a) & (y < b)
    # louvers: each slat lit on top, in shadow below, a dark gap between
    slat = 30.0
    v = (y % slat) / slat
    louver = 1.06 - 0.35 * v
    louver = np.where(v > 0.86, 0.35, louver)
    shade = np.where(in_panel, louver + grain, shade)
    # a bevel round each panel
    for (a, b) in panels:
        edge = (np.abs(x - stile) < 5) | (np.abs(x - (W - stile)) < 5)
        edge &= (y > a - 5) & (y < b + 5)
        edge |= ((np.abs(y - a) < 5) | (np.abs(y - b) < 5)) & (x > stile - 5) & (x < W - stile + 5)
        shade = np.where(edge, shade * 0.8, shade)
    # grime: hand marks by the knob side, scuffs at the bottom
    hand = np.exp(-(((x - 70) / 40) ** 2 + ((y - 520) / 90) ** 2)) * 0.12
    foot = smooth(y, H - 120, H) * 0.2
    col = paint[None, None, :] * shade[:, :, None]
    k = (hand + foot)[:, :, None]
    col = col * (1 - k) + np.array([120, 100, 60], float) * k
    # the outline (so the door reads against the wall)
    out = (x < 3) | (x > W - 4) | (y < 3) | (y > H - 4)
    col = np.where(out[:, :, None], col * 0.55, col)
    return save("door", col)


def wet():
    N = 256
    y, x = np.mgrid[0:N, 0:N].astype(float)
    d = np.sqrt((x - N / 2) ** 2 + (y - N / 2) ** 2) / (N / 2)
    wob = (pnoise(N, N, 10, 61) - 0.5) * 0.7
    r = d + wob
    a = smooth(1 - r, 0.0, 0.45) * 0.55 + np.exp(-((r - 0.9) ** 2) / 0.003) * 0.25 * (r < 1.0)
    a *= 0.85 + (pnoise(N, N, 3, 62) - 0.5) * 0.4
    col = np.zeros((N, N, 3)) + np.array([48, 38, 18], float)
    return save("wet", col, np.clip(a, 0, 0.7))


def main():
    imgs = [wallpaper(), carpet(), damp(), ceiling(), door(), wet()]
    # preview sheet
    sheet = Image.new("RGB", (6 * 260, 300), (40, 40, 40))
    for i, im in enumerate(imgs):
        t = im.convert("RGBA")
        bg = Image.new("RGBA", t.size, (160, 140, 80, 255))
        bg.alpha_composite(t)
        th = bg.convert("RGB")
        th.thumbnail((256, 296))
        sheet.paste(th, (i * 260 + 2, 2))
    sheet.save(os.path.join(OUT, "sheet.png"))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
