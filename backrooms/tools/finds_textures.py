# the pictures of the places to find (src/shared/Finds.luau): old plaster, pale wood, cloth, a beige carpet and olive wallpaper.  All worked out here.
# python finds_textures.py OUTDIR carpet.png wall.png
import sys, os, numpy as np
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
from PIL import Image
out = sys.argv[1]; os.makedirs(out, exist_ok=True); r = np.random.default_rng(31); n = 1024
enc = lambda q: np.where(q <= .0031308, q * 12.92, 1.055 * np.maximum(q, 1e-9) ** (1 / 2.4) - .055)
dec = lambda q: np.where(q <= .04045, q / 12.92, ((q + .055) / 1.055) ** 2.4)
def field(s, k=n):
    x = gf(r.standard_normal((k, k) if np.isscalar(k) else k), s, mode='wrap'); return (x - x.mean()) / x.std()
def byte(x): return (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
def save(name, rgb): Image.fromarray(byte(enc(np.clip(rgb, 0, 1)))).save(f'{out}/{name}.png')
def bumps(name, h, wide, size=512):
    px = wide / h.shape[1]; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
    v = np.dstack([-gx, gy, np.ones_like(h)]); v /= np.linalg.norm(v, axis=2, keepdims=True); k = h.shape[0] // size
    v = v.reshape(size, k, size, k, 3).mean((1, 3)); v /= np.linalg.norm(v, axis=2, keepdims=True); Image.fromarray(byte(v * .5 + .5)).save(f'{out}/{name}_n.png')
def matt(name, q, size=256): k = q.shape[0] // size; Image.fromarray(byte(q.reshape(size, k, size, k).mean((1, 3)))).convert('RGB').save(f'{out}/{name}_r.png')
grey = lambda q, c: np.stack([q * v for v in c], -1)
y, x = np.mgrid[0:n, 0:n] / n

# PLASTER, 6 studs: painted over many times with a roller, touched by many hands, here and there a dent
roll = field(2.6) * .6 + field(1.3) * .4; band = field((60, 9)) * .5; smudge = np.clip(field(46) * .7 + field(17) * .45 - .9, 0, 2); dent = np.clip(field(5) - 3.0, 0, 1)
c = 1 + .010 * roll + .018 * band + .020 * field(90) - .055 * smudge - .16 * dent; save('plaster', np.stack([.560 * c, .492 * c ** 1.04, .372 * c ** 1.12], -1))
bumps('plaster', .0065 * roll + .004 * band - .03 * dent, 6); matt('plaster', .66 + .05 * smudge + .03 * roll)

# WOOD, 6 studs, the grain along x.  Nearly white, so that a colour on top makes it any wood there is
warp = field((26, 150)) * 26 + field((7, 90)) * 5; v = (y * n + warp) / n; ring = np.sin(2 * np.pi * v * 26 + 1.6 * np.sin(2 * np.pi * v * 5)); ring = np.sign(ring) * np.abs(ring) ** .7
fine = field((.7, 30)); long = field((2.6, 110)); pore = np.clip(field((.6, 9)) - 1.5, 0, 2); tone = field((70, 260))
c = .80 * (1 + .060 * ring * (.6 + .4 * np.clip(long, -1, 1.5)) + .035 * fine + .040 * long + .055 * tone - .11 * pore); save('wood', np.stack([c, c ** 1.10 * .985, c ** 1.24 * .97], -1))
bumps('wood', .0009 * fine + .0025 * long - .0022 * pore + .002 * ring, 6); matt('wood', .46 + .05 * long + .12 * pore)

# CLOTH, 2.4 studs: thick upholstery, over and under, worn smooth where somebody sat, with creases
k = 64; u, w = x * k, y * k; over = (np.floor(u) + np.floor(w)) % 2; du, dw = np.abs(u % 1 - .5) * 2, np.abs(w % 1 - .5) * 2
thread = np.where(over > 0, np.sqrt(np.clip(1 - du ** 2 * .9, 0, 1)) * (1 - .35 * dw ** 2), np.sqrt(np.clip(1 - dw ** 2 * .9, 0, 1)) * (1 - .35 * du ** 2))
crease = np.abs(field((14, 44))) + .4 * np.abs(field((30, 12))); fold = np.exp(-(crease / .12) ** 2); wear = np.clip(field(70), 0, 2); fuzz = field(1.1)
c = .78 * (.78 + .24 * thread + .04 * fuzz + .035 * wear + .03 * field(30) - .10 * fold); save('cloth', np.stack([c, c, c], -1))
bumps('cloth', .007 * thread - .014 * fold + .016 * field(40), 2.4); matt('cloth', .84 - .10 * wear)

# BEIGE CARPET, 4 studs, and OLIVE WALLPAPER, 3 studs: the bumps of the old ones (materials.py), so only the colour is new
src = dec(np.asarray(Image.open(sys.argv[2]).convert('RGB')) / 255.); q = src.mean(2) / src.mean(); q = .5 + .5 * q; save('beige', np.stack([.330 * q, .226 * q ** 1.04, .122 * q ** 1.15], -1))
src = dec(np.asarray(Image.open(sys.argv[3]).convert('RGB')) / 255.); q = src.mean(2) / src.mean(); q = .3 + .7 * q; save('olive', np.stack([.330 * q, .305 * q ** 1.03, .062 * q ** 1.3], -1))
print(sorted(os.listdir(out)))

# FELT, 3 studs: what the thin walls between desks are covered in.  Pulled tight over a board, so it is flat: a fine weave and nothing else.  (They wore CLOTH, and looked like dented leather)
k = 128; u, w = x * k, y * k; over = (np.floor(u) + np.floor(w)) % 2; du, dw = np.abs(u % 1 - .5) * 2, np.abs(w % 1 - .5) * 2
thread = np.where(over > 0, 1 - .55 * du ** 2 - .2 * dw ** 2, 1 - .55 * dw ** 2 - .2 * du ** 2); fleck = np.clip(field(1.6) - 1.7, 0, 2); fuzz = field(1.0)
c = .72 * (.84 + .14 * thread + .045 * fuzz - .10 * fleck + .018 * field(60)); save('felt', np.stack([c, c, c], -1))
bumps('felt', .0022 * thread + .0009 * fuzz, 3); matt('felt', .90 - .02 * field(20))
