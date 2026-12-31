# the street and the house front as pictures: asphalt, yellow carpet, concrete, turf, boards, wire fence, a black window.  All worked out here.  python street_textures.py OUTDIR
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter as gf, distance_transform_edt as edt
from PIL import Image
out = sys.argv[1]; os.makedirs(out, exist_ok=True); r = np.random.default_rng(29); n = 1024
enc = lambda q: np.where(q <= .0031308, q * 12.92, 1.055 * np.maximum(q, 1e-9) ** (1 / 2.4) - .055)
dec = lambda q: np.where(q <= .04045, q / 12.92, ((q + .055) / 1.055) ** 2.4)
def field(s, k=n):
    x = gf(r.standard_normal((k, k) if np.isscalar(k) else k), s, mode='wrap'); return (x - x.mean()) / x.std()
def byte(x): return (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
def save(name, rgb, a=None):
    im = byte(enc(np.clip(rgb, 0, 1))); im = im if a is None else np.dstack([im, byte(a)]); Image.fromarray(im).save(f'{out}/{name}.png')
def bumps(name, h, wide, tall=None, size=512):
    px = wide / h.shape[1]; py = (tall or wide) / h.shape[0]; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * py)
    v = np.dstack([-gx, gy, np.ones_like(h)]); v /= np.linalg.norm(v, axis=2, keepdims=True); k = h.shape[0] // size
    v = v.reshape(size, k, size, k, 3).mean((1, 3)); v /= np.linalg.norm(v, axis=2, keepdims=True); Image.fromarray(byte(v * .5 + .5)).save(f'{out}/{name}_n.png')
def matt(name, q, size=256): k = q.shape[0] // size; Image.fromarray(byte(q.reshape(size, k, size, k).mean((1, 3)))).convert('RGB').save(f'{out}/{name}_r.png')
grey = lambda q, c: np.stack([q * c[0], q * c[1], q * c[2]], -1)
y, x = np.mgrid[0:n, 0:n] / n

# ASPHALT, 8 studs: stones of every size pressed into tar, worn pale on top; now and then a crack
def stones(count, seed):                                          # how high each spot is in a floor of round stones, and which stone it is
    q = np.random.default_rng(seed); p = q.random((count, 2)) * n; img = np.ones((n, n), bool); ij = np.floor(p).astype(int); img[ij[:, 0], ij[:, 1]] = False
    big = np.pad(img, 64, mode='wrap'); d, (a, b) = edt(big, return_indices=True); d = d[64:-64, 64:-64]; a, b = (a[64:-64, 64:-64] - 64) % n, (b[64:-64, 64:-64] - 64) % n; tone = q.normal(0, 1, (n, n))[a, b]; return d, tone
d1, t1 = stones(16000, 1); d2, t2 = stones(52000, 2); big = np.clip(1 - (d1 / 4.6) ** 2, 0, 1) * (t1 > -.1); small = np.clip(1 - (d2 / 2.6) ** 2, 0, 1); top = np.maximum(big, small * .55)
crack = np.zeros((n, n)); q = np.random.default_rng(8)
for _ in range(3):
    px, py, a = q.random() * n, q.random() * n, q.random() * 6.28
    for _ in range(520): a += q.normal(0, .16); px, py = (px + np.cos(a)) % n, (py + np.sin(a)) % n; crack[int(py), int(px)] = 1
crack = np.clip(gf(crack, 1.0, mode='wrap') * 3.4, 0, 1); worn = field(60) * .5 + field(20) * .3
c = .030 + .030 * top + .085 * np.clip(big - .35, 0, 1) * np.clip(.5 + .5 * t1, 0, 1.6) + .040 * np.clip(small - .5, 0, 1) * np.clip(t2, 0, 2) + .008 * worn; c *= 1.75 * (1 - .75 * crack); save('asphalt', grey(np.maximum(c, .008), (1.0, .985, .95)))
bumps('asphalt', .030 * top + .006 * field(1.0) - .05 * crack + .01 * worn, 8); matt('asphalt', .80 - .16 * np.clip(big - .3, 0, 1) - .10 * np.clip(worn, 0, 1.5))

# YELLOW CARPET, 4 studs: the loops of the old one (materials.py), in the yellow of a big empty room.  Same bumps, so only the colour is new
src = dec(np.asarray(Image.open(sys.argv[2]).convert('RGB')) / 255.); q = src.mean(2) / src.mean(); q = .45 + .55 * q; save('mustard', np.stack([.500 * q, .372 * q ** 1.05, .092 * q ** 1.25], -1))

# CONCRETE, 12 studs: poured, polished pale, joints cut round every slab
e = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) * 12; joint = np.exp(-(e / .045) ** 2); cloud = field(90) * .55 + field(34) * .35 + field(9) * .14; pore = np.clip(field(1.3) - 2.1, 0, 1.4) / 1.4; smear = field((3, 46))
c = 1 + .060 * cloud + .012 * field(.8) + .018 * smear - .30 * pore - .55 * joint; save('concrete', np.stack([.262 * c, .222 * c ** 1.02, .180 * c ** 1.04], -1))
bumps('concrete', -.05 * joint - .006 * pore + .004 * cloud, 12); matt('concrete', .34 + .07 * cloud * .5 + .40 * joint + .2 * pore)

# TURF, 4 studs: short plastic grass, every blade drawn, leaning its own way
h, tone = np.zeros((n, n)), np.zeros((n, n)); q = np.random.default_rng(5); lean = gf(q.standard_normal((n, n, 2)), (50, 50, 0), mode='wrap'); lean /= lean.std()
for _ in range(23000):
    px, py = q.random(2) * n; a = lean[int(py), int(px)]; dx, dy = a[0] * 5 + q.normal(0, 13), a[1] * 5 + q.normal(0, 13); l = max(8, int(np.hypot(dx, dy))); t = q.normal(0, 1); k = np.arange(l + 1) / l
    X, Y = np.floor(px + dx * k).astype(int) % n, np.floor(py + dy * k).astype(int) % n; z = .25 + .75 * k + q.random() * .25
    for ox, oy in ((0, 0), (1, 0), (0, 1)):
        i, j = (Y + oy) % n, (X + ox) % n; m = z > h[i, j]; h[i[m], j[m]] = z[m]; tone[i[m], j[m]] = t
h = gf(h, .7, mode='wrap'); tone = gf(tone, .6, mode='wrap'); patch = field(80); g = np.clip(h, 0, 1.2) ** 1.6; dry = np.clip(tone - .9, 0, 1.2)
save('turf', np.maximum(np.stack([(.022 + .070 * g) * (1 + .20 * tone + .08 * patch) + .060 * dry * g, (.032 + .115 * g) * (1 + .15 * tone + .06 * patch) + .050 * dry * g, (.012 + .026 * g) * (1 + .15 * tone) + .010 * dry * g], -1) * .82, .004))
bumps('turf', .11 * gf(h, 1.0, mode='wrap') + .02 * patch, 4); matt('turf', .80 - .10 * np.clip(h, 0, 1))

# BOARDS, 4.4 studs: eight painted boards, each lying over the one below; a joint where two meet end to end
v = (y * 8) % 1; row = np.floor(y * 8).astype(int); cut = np.array([.13, .81, .47, .29, .95, .62, .06, .73])[row]; dx = np.abs((x - cut + .5) % 1 - .5) * 4.4; gap = np.exp(-(dx / .012) ** 2)
lip = np.exp(-((1 - v) / .055) ** 2); under = np.exp(-(v / .10) ** 1.2); grain = field((.7, 26)); wood = field((2.2, 70)); tone = r.normal(0, 1, 8)[row]; dirt = np.clip(field(60) * .6 + field(16) * .4 - .4, 0, 2)
c = 1 + .012 * tone + .014 * grain + .012 * wood - .34 * under + .03 * lip - .45 * gap - .045 * dirt; save('boards', np.stack([.430 * c, .366 * c ** 1.05, .272 * c ** 1.12], -1))
bumps('boards', .085 * v - .10 * np.clip(1 - v / .035, 0, 1) - .02 * gap + .0014 * grain + .0014 * wood, 4.4); matt('boards', .52 + .05 * field(20) * .5 + .2 * under)

# WIRE, 1.2 studs: two wires twisted round each other at every crossing.  See-through
m = 256; Y, X = (np.mgrid[0:m, 0:m] + .5) / m; w = .043; hold, high = np.zeros((m, m)), np.zeros((m, m)) - 1
u, q = (X + Y) % 1, (X - Y) % 1
for a, b in ((u, q), (q, u)):
    d = np.minimum(a, 1 - a) / np.sqrt(2) / w; on = d < 1; z = np.sqrt(np.clip(1 - d * d, 0, 1)) + .35 * np.cos(2 * np.pi * b * 2 + (0 if a is u else np.pi)) * on; better = on & (z > high); high[better] = z[better]; hold = np.maximum(hold, np.clip((1.15 - d) / .25, 0, 1))
z = np.clip(high, 0, 1.4); save('wire', grey(.13 + .42 * z, (1., 1., .97)), hold)

# ENAMEL, 3 studs: a fridge that has been standing somewhere damp.  Fine orange peel, yellowed, handled, scratched, rust coming through
speck = np.clip(field(3.2) * .8 + field(40) * .9 - 3.1, 0, 1); rust = np.clip(gf(speck, 1.2, mode='wrap') * 5, 0, 1); run = np.clip(gf(np.roll(speck, 24, 0), (22, 1.4), mode='wrap') * 9, 0, 1); old = np.clip(.5 + .28 * field(70) + .16 * field(22), 0, 1.3); scratch = np.zeros((n, n)); q = np.random.default_rng(4)
for _ in range(26): px, py, a, l = q.random() * n, q.random() * n, q.normal(0, .5) + (1.57 if q.random() < .3 else 0), int(20 + q.random() ** 2 * 260); k = np.arange(l); scratch[np.floor(py + np.sin(a) * k).astype(int) % n, np.floor(px + np.cos(a) * k).astype(int) % n] = q.random() * .8 + .2
scratch = gf(scratch, .7, mode='wrap') * 1.7; dust = np.clip(field((50, 3)) - 1.1, 0, 2); c = 1 - .035 * old - .03 * dust - .25 * scratch + .008 * field(1.2)
rgb = np.stack([c * (1 - .01 * old), c * (1 - .025 * old), c * (1 - .10 * old)], -1); m = np.clip(rust + .32 * run, 0, 1)[..., None]; save('enamel', rgb * np.array([.70, .68, .60]) * (1 - m) + np.array([.20, .085, .028]) * m)
bumps('enamel', .00035 * field(2.6) - .004 * rust - .003 * scratch, 3); matt('enamel', .30 + .10 * old + .45 * np.clip(rust + run * .4, 0, 1) + .2 * scratch + .08 * dust)

# GLOOM: the light of the street lamps doesn't get up there.  From the top of a tall wall to its foot
t = np.linspace(1, 0, 256)[:, None] * np.ones((1, 64)); a = np.clip((t - .20) / .80, 0, 1) ** 1.15 * .84; save('gloom', np.dstack([np.full_like(a, .020), np.full_like(a, .015), np.full_like(a, .004)]), a)

# WINDOW, 30 by 5.1 studs: a curtain, half drawn, and a dark room you can't make out
Wd, Hd = 1024, 256; Y, X = np.mgrid[0:Hd, 0:Wd] / np.array([Hd, Wd])[:, None, None]; base = .0035 + .003 * (1 - Y); f = lambda s: field(s, (Hd, Wd))
fold = .5 + .5 * np.sin(2 * np.pi * (X * 30 + .35 * np.sin(X * 61) + .10 * np.sin(Y * 5 + X * 40))); fold = fold ** 1.4 * (.75 + .25 * np.sin(X * 97)); edge = lambda a, b: np.clip((X - a) / .004, 0, 1) * np.clip((b + .006 * np.sin(Y * 9) - X) / .004, 0, 1)
cloth = np.maximum(edge(.035, .335), .8 * edge(.94, .996)) * np.clip((.985 - Y) / .01, 0, 1); q = (.018 + .070 * fold) * (.55 + .55 * Y) * (1 + .05 * f(2))
rgb = grey(base, (1, 1, .9)) * (1 - cloth[..., None]) + np.stack([q, q * .82, q * .56], -1) * cloth[..., None]
door = np.clip((X - .62) / .003, 0, 1) * np.clip((.70 - X) / .003, 0, 1) * np.clip((Y - .16) / .01, 0, 1); rgb += grey(door * .006, (1, .9, .6))       # another doorway, far inside
save('window', rgb)
print(sorted(os.listdir(out)))
