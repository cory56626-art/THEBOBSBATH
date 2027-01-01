# the pool rooms' white tiles, the small blue ones under the water and the light that dances on the ceiling, and what the water mirrors.  python pool_textures.py OUTDIR
import sys, numpy as np
from scipy.ndimage import gaussian_filter as gf
from PIL import Image
out = sys.argv[1]; r = np.random.default_rng(8); n = 1024
enc = lambda q: np.where(q <= .0031308, q * 12.92, 1.055 * np.maximum(q, 1e-9) ** (1 / 2.4) - .055)
def field(s, k=n):
    x = gf(r.standard_normal((k, k)), s, mode='wrap'); return (x - x.mean()) / x.std()
def tiles(name, k, colour, spread, grout, gap, dirt):            # k tiles across a texture of 3 studs
    y, x = np.mgrid[0:n, 0:n] / n * k; i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = np.abs(x - i - .5), np.abs(y - j - .5)
    d = .5 - np.maximum(u, v); round_ = np.hypot(np.maximum(u - .5 + gap + .06, 0), np.maximum(v - .5 + gap + .06, 0)); face = np.clip((.06 - round_) / .012 + .5, 0, 1)   # corners a little round
    shade = r.normal(0, 1, (k, k))[j, i]; warm = r.normal(0, 1, (k, k))[j, i]; c = np.array(colour) * (1 + spread * shade[..., None]) * (1 + np.array([.012, 0, -.018]) * warm[..., None])
    tilt = r.normal(0, 1, (2, k, k)); sheen = 1 + .035 * (tilt[0][j, i] * (x - i - .5) + tilt[1][j, i] * (y - j - .5)) * 2                                                    # no two tiles sit quite flat
    lip = 1 + .10 * np.clip(1 - (d - gap) / .05, 0, 1) * np.where((y - j - .5) < 0, 1, -1.1) * (np.abs(y - j - .5) > np.abs(x - i - .5))                                    # the edge catches the light above and loses it below
    c = c * sheen[..., None] * lip[..., None] * (1 + .008 * field(1.2)[..., None]); g = np.array(grout) * (1 + .10 * field(2.5) + .16 * dirt * field(60))[..., None]
    im = c * face[..., None] + g * (1 - face[..., None]); im *= (1 - .035 * dirt * np.clip(field(90), 0, 3))[..., None]
    Image.fromarray((np.clip(enc(np.clip(im, 0, 1)), 0, 1) * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.png')
tiles('tile', 8, (.735, .765, .735), .020, (.37, .41, .385), .026, 1.)
tiles('mosaic', 16, (.20, .50, .53), .085, (.42, .56, .55), .045, .6)
m = 512; Y, X = np.mgrid[0:m, 0:m] / m * 2 * np.pi                # light through small waves: where it bunches up it is bright
h = np.zeros((m, m))
for _ in range(46):
    a, b = r.integers(-6, 7, 2)
    if a or b: h += np.cos(a * X + b * Y + r.uniform(0, 6.3)) / np.hypot(a, b) ** 1.15
h /= h.std(); q = 2600000; px, py = r.uniform(0, m, (2, q)); gx, gy = [(np.roll(h, -1, k) - np.roll(h, 1, k)) / 2 for k in (1, 0)]; ix, iy = px.astype(int), py.astype(int); F = 420
light = np.histogram2d((py + F * gy[iy, ix]) % m, (px + F * gx[iy, ix]) % m, m, ((0, m), (0, m)))[0]; light = gf(light, 2.4, mode='wrap'); light /= light.mean(); a = np.clip((light - .8) / 2.6, 0, 1) ** .85
Image.fromarray(np.dstack([np.full((m, m), 235), np.full((m, m), 255), np.full((m, m), 250), a * 255]).astype(np.uint8)).save(f'{out}/shimmer.png')
# what the water mirrors: a tiled ceiling with rows of lamps, seen from the water, as a sky.  The same on all four sides
def ceiling(d):                                                  # d: which way you look, one row each
    up = np.maximum(d[..., 1], 1e-4); t = 17 / up; x, z = d[..., 0] * t, d[..., 2] * t; far = np.hypot(x, z)
    cell = lambda v, s: np.abs((v / s) % 1 - .5) * s             # how far from the middle of a square
    gap = np.maximum(cell(x, 24), cell(z, 24)); lamp = 1 / (1 + np.exp((gap - 2.3) * 9)); halo = np.exp(-np.maximum(gap - 2.2, 0) / 2.6)
    joint = np.exp(-((1.5 - np.maximum(cell(x, 3), cell(z, 3))) / .10) ** 2) * np.exp(-far / 30)
    see = np.exp(-(far / 95) ** 2); v = (.26 * (1 - .35 * joint) + .20 * halo) * (1 - lamp) + 1.0 * lamp
    v = (v * see + .24 * (1 - see)) * np.where(d[..., 1] > 0, 1, .5); return np.clip(enc(np.clip(v[..., None] * np.array([.90, 1, .985]), 0, 1)), 0, 1)
s = 2; m = 512; q = ((np.mgrid[0:m * s, 0:m * s] + .5) / (m * s) * 2 - 1); one = np.ones((m * s, m * s))
for name, d in dict(skyside=np.dstack([q[1], -q[0], -one]), skytop=np.dstack([q[1], one, q[0]])).items():
    c = ceiling(d / np.linalg.norm(d, axis=2)[..., None]).reshape(m, s, m, s, 3).mean((1, 3)); Image.fromarray((c * 255 + .5).astype(np.uint8)).save(f'{out}/{name}.png')
# daylight in the air under a skylight: soft at every edge, and a little streaky.  The same whichever way round it is put up
m = 256; v, u = (np.mgrid[0:m, 0:m] + .5) / m * 2 - 1; soft = lambda q: np.clip(1 - q * q, 0, 1) ** 1.6
streak = 1 + .16 * gf(r.standard_normal((m, m)), (40, 3))[:, :] / gf(r.standard_normal((m, m)), (40, 3)).std() * .5
a = np.clip(soft(u) * soft(v) * streak, 0, 1); Image.fromarray(np.dstack([np.full((m, m), 255)] * 3 + [a * 255]).astype(np.uint8)).save(f'{out}/shaft.png')
