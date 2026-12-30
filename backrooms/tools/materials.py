# every surface in the game as pictures: what colour it is, which way every bump faces (_n) and how matt it is (_r), plus shade, glow and dirt that go on top.
# python materials.py OUTDIR   (pool_textures.py makes the pools' tile colours, the light on the ceiling and what the water mirrors)
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter as gf
from PIL import Image
out = sys.argv[1]; os.makedirs(out, exist_ok=True); r = np.random.default_rng(11); n = 1024
enc = lambda q: np.where(q <= .0031308, q * 12.92, 1.055 * np.maximum(q, 1e-9) ** (1 / 2.4) - .055)
dec = lambda q: np.where(q <= .04045, q / 12.92, ((q + .055) / 1.055) ** 2.4)
def field(s, k=n):
    x = gf(r.standard_normal((k, k) if np.isscalar(k) else k), s, mode='wrap'); return (x - x.mean()) / x.std()
def byte(x): return (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
def save(name, rgb, a=None):
    im = byte(enc(np.clip(rgb, 0, 1)));  im = im if a is None else np.dstack([im, byte(a)]); Image.fromarray(im).save(f'{out}/{name}.png')
def bumps(name, h, wide, size=512):                               # h: height in studs, wide: studs across the picture.  Green is up, as Roblox wants it
    px = wide / h.shape[0]; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
    v = np.dstack([-gx, gy, np.ones_like(h)]); v /= np.linalg.norm(v, axis=2, keepdims=True); k = h.shape[0] // size
    v = v.reshape(size, k, size, k, 3).mean((1, 3)); v /= np.linalg.norm(v, axis=2, keepdims=True); Image.fromarray(byte(v * .5 + .5)).save(f'{out}/{name}_n.png')
def matt(name, q, size=256):
    k = q.shape[0] // size; Image.fromarray(byte(q.reshape(size, k, size, k).mean((1, 3)))).convert('RGB').save(f'{out}/{name}_r.png')
y, x = np.mgrid[0:n, 0:n] / n

# WALLPAPER, 3 studs.  Old embossed paper: broad stripes, columns of little arrows between them, woven grain, and one seam where two rolls meet
col = x * 8; c = col % 1 - .5; stripe = 1 / (1 + np.exp((np.abs(c) - .27) * 60)); v = (y * 11 + (np.floor(col) % 2) * .5) % 1
arrow = np.zeros((n, n))
for at, wide, q in ((.70, .21, .055), (.46, .15, .05), (.24, .085, .045)): arrow = np.maximum(arrow, np.exp(-((np.abs(c) * 1.35 + v - at) / q) ** 2) * (np.abs(c) < wide))
arrow = gf(arrow, 1.3, mode='wrap'); edge = np.exp(-((np.abs(c) - .27) / .016) ** 2) + .7 * np.exp(-((np.abs(c) - .315) / .010) ** 2)
grain = gf(r.standard_normal((n, n)), (9, .7), mode='wrap'); grain /= grain.std(); weave = gf(r.standard_normal((n, n)), (.7, 5), mode='wrap'); weave /= weave.std(); soft = field(70)
seam = np.exp(-(np.minimum(x, 1 - x) * n / 1.6) ** 2); lift = np.exp(-(np.minimum(x, 1 - x) * n / 9) ** 2)
w = 1 - .085 * (1 - stripe) - .20 * arrow - .13 * edge + .022 * grain + .014 * weave + .035 * soft - .30 * seam
save('wall', np.stack([.600 * w, .492 * w ** 1.04, .205 * w ** 1.22], -1))
h = .0065 * arrow + .0035 * edge + .0022 * stripe + .0006 * grain + .0005 * weave + .0045 * lift - .010 * seam + .004 * field(28); bumps('wall', h, 3)
matt('wall', .74 - .16 * arrow - .10 * edge + .04 * field(30))

# CARPET, 4 studs.  Short loops, trodden flat here and there
pts = []; k = 150; gy, gx = np.mgrid[0:k, 0:k]; px = ((gx + (gy % 2) * .5 + r.normal(0, .17, (k, k))) / k * n) % n; py = ((gy + r.normal(0, .17, (k, k))) / k * n) % n
loop = np.zeros((n, n)); tone = np.zeros((n, n)); hue = r.normal(0, 1, (k, k)); R = 6
for dy in range(-R, R + 1):
    for dx in range(-R, R + 1):
        ix, iy = (np.floor(px) + dx).astype(int), (np.floor(py) + dy).astype(int); d = np.hypot((ix + .5 - px) / 3.9, (iy + .5 - py) / 3.3); q = np.sqrt(np.clip(1 - d * d, 0, 1)); ix %= n; iy %= n
        better = q > loop[iy, ix]; loop[iy[better], ix[better]] = q[better]; tone[iy[better], ix[better]] = hue[better]
loop = gf(loop, .7, mode='wrap'); trod = np.clip(field(85) * .5 + field(30) * .3, -1, 1); fuzz = field(.8)
q = (.42 + .74 * loop) * (1 + .13 * tone) * (1 + .07 * trod) + .035 * fuzz
save('carpet', np.maximum(np.stack([.262 * q, .205 * q, .098 * q ** 1.05], -1), .008)); bumps('carpet', loop * .040 * (1 - .25 * trod) + .004 * fuzz + .02 * trod, 4); matt('carpet', .93 + .04 * trod)

# CEILING, 14.4 studs: panels of 3.6 by 1.8 pressed mineral wool, full of pinholes and little cracks, lying in a metal grid
n2 = 2048; Y, X = np.mgrid[0:n2, 0:n2] / n2; f2 = lambda s: field(s, n2)
ex, ey = (.5 - np.abs((X * 4) % 1 - .5)) * 3.6, (.5 - np.abs((Y * 8) % 1 - .5)) * 1.8; e = np.minimum(ex, ey)                    # studs to the middle of the nearest bar
bar = 1 / (1 + np.exp((e - .062) * 260)); gap = np.exp(-((e - .083) / .013) ** 2)
i, j = np.floor(X * 4).astype(int), np.floor(Y * 8).astype(int); shade = r.uniform(.93, 1.03, (8, 4))[j, i]; sag = r.uniform(0, 1, (8, 4))[j, i] ** 3
holes = np.clip(f2(1.5) - 2.05, 0, 1.2) / 1.2; crack = np.clip(f2((1.6, 5.5)) - 2.0, 0, 1.2) / 1.2 + np.clip(f2((5.5, 1.6)) - 2.0, 0, 1.2) / 1.2; pit = np.clip(holes * 1.2 + crack, 0, 1) * (1 - bar)
s = shade * (1 - .42 * pit + .012 * f2(.8) + .018 * f2(60)); s = s * (1 - bar) + .97 * bar; s *= 1 - .42 * gap
rgb = np.stack([.800 * s, .752 * s, .600 * s], -1) * (1 - bar[..., None]) + np.stack([.80 * s, .775 * s, .68 * s], -1) * bar[..., None]
save('ceiling', rgb.reshape(n, 2, n, 2, 3).mean((1, 3)))
bumps('ceiling', .030 * bar - .022 * pit - .02 * gap - .05 * sag * np.clip(ex / 1.8, 0, 1) * np.clip(ey / .9, 0, 1) + .0015 * f2(1.2), 14.4, 1024); matt('ceiling', .90 - .42 * bar)

# what goes on top of it, see-through
m = 512; Y, X = np.mgrid[0:m, 0:m] / m; f = lambda s: field(s, m); high = 9.15; up = (1 - Y) * high                                # GRIME: 12 studs of wall, floor to ceiling
g = f(38); foot = np.exp(-up / .55); head = np.exp(-(high - up) / .75); runs = np.clip(f((60, 4)) - .9, 0, 2) * np.clip((up / high - .25) * 1.6, 0, 1); hand = np.clip(f((26, 60)) - .9, 0, 1.4) * np.exp(-((up - 3.6) / 1.1) ** 2)
a = .46 * foot + .40 * head + .075 * np.clip(g + .2, 0, 2) + .085 * runs + .06 * hand + .14 * np.exp(-up / 2.2) * np.clip(.6 + .5 * f(20), 0, 1.4)
save('grime', np.dstack([np.full_like(a, .085), np.full_like(a, .056), np.full_like(a, .016)]), np.clip(a, 0, .8))
g = f(46) * .7 + f(14) * .35; t = f(24) + .42 * f(9) + .22 * f(4) + .10 * f(1.6); spill = np.clip((t - 1.75) / .34, 0, 1); ring = np.exp(-((spill - .5) / .3) ** 2) * (spill > 0) * np.clip(.7 + .5 * f(12), 0, 1)      # STAINS: 36 studs of carpet
save('stains', np.dstack([np.full_like(g, .040), np.full_like(g, .028), np.full_like(g, .012)]), .40 * np.clip(g + .1, 0, 2.2) / 2.2 + .17 * spill * np.clip(.8 + .3 * f(7), 0, 1) + .10 * ring)
wet = np.zeros((m, m)); rim = np.zeros((m, m)); wob = f(16) * 1.0 + f(6) * .45 + f(2.2) * .16                                                                                  # DAMP: 43.2 studs of ceiling, water that came through
for _ in range(9):
    cx, cy, R = r.random(), r.random(), r.uniform(.018, .062); dx, dy = (X - cx + .5) % 1 - .5, (Y - cy + .5) % 1 - .5; d = np.hypot(dx, dy) / R + wob * .16
    for q, k in ((1., 1.), (.80, .35)): rim = np.maximum(rim, np.exp(-((d - q) / .06) ** 2) * k)
    wet = np.maximum(wet, 1 / (1 + np.exp((d - 1) * 14)))
save('damp', np.dstack([np.full_like(wet, .30), np.full_like(wet, .165), np.full_like(wet, .035)]), .20 * wet * np.clip(.8 + .35 * f(9), .2, 1.3) + .34 * rim * np.clip(.8 + .5 * f(14), .15, 1.2))
s = 128; Y, X = np.mgrid[0:s, 0:s] + .5; rad = 60; dx, dy = np.clip(np.abs(X - 64) - 4, 0, None), np.clip(np.abs(Y - 64) - 4, 0, None); d = np.clip(np.hypot(dx, dy) / rad, 0, 1)            # SHADE: where a wall stands on the floor, stretched by its middle
save('shade', np.dstack([np.full((s, s), .020), np.full((s, s), .013), np.full((s, s), .005)]), .62 * (1 - d) ** 2.3)
s = 256; Y, X = (np.mgrid[0:s, 0:s] + .5) / s * 2 - 1; dx, dy = np.clip(np.abs(X) * 6 - 1.8, 0, None), np.clip(np.abs(Y) * 5 - .9, 0, None); d = np.hypot(dx, dy); fade = np.clip(1 - np.maximum(np.abs(X), np.abs(Y)), 0, 1) ** .5      # HALO: a lamp's light on the panels round it, 12 by 10 studs
save('halo', np.dstack([np.ones((s, s)), np.full((s, s), .955), np.full((s, s), .84)]), np.clip(.62 * np.exp(-d / .95) + .16 * np.exp(-d / 2.6), 0, .8) * np.clip(fade * 1.6, 0, 1))
s = 512; Y, X = (np.mgrid[0:s // 2, 0:s] + .5) / np.array([s // 2, s])[:, None, None]; tube = np.exp(-((np.abs(Y - .5) - .23) / .13) ** 2); prism = .5 + .5 * np.cos(X * 2 * np.pi * 64) * np.cos(Y * 2 * np.pi * 32)      # LENS: the lamp's plastic, two tubes behind it
b = (.62 + .38 * tube) * (.93 + .07 * prism) * np.clip(np.minimum(X, 1 - X) / .05, .35, 1) ** .4; save('lens', np.stack([b, .965 * b, .86 * b], -1))

# THE POOLS: the colours are pool_textures.py's; here is how the tiles stand and shine
def tiles(name, count, lip):
    t = x * count, y * count; dx, dy = np.abs(t[0] % 1 - .5), np.abs(t[1] % 1 - .5); q = .5 - np.maximum(dx, dy); ro = np.clip((q - lip * .5) / lip, 0, 1); ro = 1 - (1 - ro) ** 2
    i, j = np.floor(t[0]).astype(int) % count, np.floor(t[1]).astype(int) % count; ta, tb = r.normal(0, .010, (2, count, count)); px = 3 / count
    bumps(name, .028 * ro + px * (ta[j, i] * (t[0] % 1 - .5) + tb[j, i] * (t[1] % 1 - .5)) * ro + .0012 * field(14), 3); matt(name, np.where(ro > .3, .20 + .05 * np.clip(field(50), -1, 2), .88))
tiles('tile', 8, .045); tiles('mosaic', 16, .07)
print(sorted(os.listdir(out)))
