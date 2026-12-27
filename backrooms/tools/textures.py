# the yellow rooms' wallpaper, carpet and ceiling, plus see-through grime that goes on top so nothing looks repeated.  python textures.py OUTDIR
import sys, numpy as np
from scipy.ndimage import gaussian_filter as gf
from PIL import Image
out = sys.argv[1]
r = np.random.default_rng(3)
enc = lambda q: np.where(q <= .0031308, q * 12.92, 1.055 * np.maximum(q, 1e-9) ** (1 / 2.4) - .055)
def field(shape, s):
    x = gf(r.standard_normal(shape), s, mode='wrap'); return (x - x.mean()) / x.std()
def save(name, rgb, a=None):
    im = (np.clip(enc(np.clip(rgb, 0, 1)), 0, 1) * 255 + .5).astype(np.uint8)
    if a is not None: im = np.dstack([im, (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)])
    Image.fromarray(im).save(f'{out}/{name}.png')
n = 1024; y, x = np.mgrid[0:n, 0:n] / n; nz = lambda s: field((n, n), s)
# wallpaper: one tile is one metre
st = (.5 + .5 * np.cos(2 * np.pi * x * 10)) ** 6; u = (x * 10 + .5) % 1 - .5; v = (y * 14) % 1
ar = np.exp(-((np.abs(u) * 1.25 + v - .62) / .055) ** 2) * (np.abs(u) < .24) + np.exp(-((np.abs(u) * 1.25 + v - .40) / .05) ** 2) * (np.abs(u) < .16); ar = gf(ar, 1.2, mode='wrap')
w = 1 - .09 * st - .13 * ar + .020 * nz((14, .8)) + .014 * nz(.8) + .03 * nz(38); save('wall', np.stack([.60 * w, .47 * w ** 1.05, .155 * w ** 1.25], -1))
# carpet: one tile is 1.33 metres
c = 1 + .20 * nz(1.1) + .17 * nz(2.4) + .07 * nz(9) + .05 * nz(60); save('carpet', np.maximum(np.stack([.250 * c, .185 * c, .085 * c], -1), .01))
# ceiling: 4.8 metres square, panels of 1.2 x 0.6 metres, each a slightly different shade
s = 1 - .05 * np.clip(nz(.9) - .6, 0, 3) - .10 * np.clip(nz(1.3) - 1.5, 0, 3) + .012 * nz(.6) + .02 * nz(40); i, j = np.floor(x * 4).astype(int), np.floor(y * 8).astype(int); shade = r.uniform(.88, 1.04, (8, 4))[j, i]
e = np.maximum(np.clip((np.abs((x * 4) % 1 - .5) - .4865) / .006, 0, 1), np.clip((np.abs((y * 8) % 1 - .5) - .473) / .012, 0, 1)); s = s * shade * (1 - .40 * e); save('ceiling', np.stack([.60 * s, .535 * s, .36 * s], -1))
# wall grime: 4 metres wide, floor to ceiling; darker near the carpet, faint damp marks
m = 512; Y, X = np.mgrid[0:m, 0:m] / m; f = lambda s: field((m, m), s); up = (1 - Y) * 3.05; g = f(40); low = 1 - np.clip((up + g * .12) / .6, 0, 1); a = .24 * low ** 1.6 + .10 * np.clip(g, 0, 2) + .05 * np.clip(f((50, 6)) - .6, 0, 2) * np.clip(1 - up / 3.05, .2, 1) + .10 * np.clip((up - 2.75) / .3, 0, 1); save('grime', np.dstack([np.full_like(a, .10), np.full_like(a, .062), np.full_like(a, .012)]), a)
# carpet stains: 11 metres
g = f(46) * .7 + f(14) * .35; save('stains', np.dstack([np.full_like(g, .045), np.full_like(g, .030), np.full_like(g, .012)]), .34 * np.clip(g + .1, 0, 2.2) / 2.2 * 1.6)
Image.new('L', (64, 64), 222).convert('RGB').save(f'{out}/rough.png')  # skin that doesn't shine
