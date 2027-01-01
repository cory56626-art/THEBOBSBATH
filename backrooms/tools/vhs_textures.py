#!/usr/bin/env python3
# The pictures the VHS filter is made of (client Vhs), and the pointer (client Dot): tools/vhs_textures.py OUTDIR.  All of it is drawn here, out of random numbers
import sys, os, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
r = np.random.default_rng(11)
def save(name, rgb, a): Image.fromarray(np.dstack([np.clip(rgb, 0, 1) * 255, np.clip(a, 0, 1)[..., None] * 255]).round().astype(np.uint8), 'RGBA').save(f'{out}/{name}.png')
def unit(x): return (x - x.mean()) / x.std()
# grain: a tape smears along the lines, and its colours smear far more than its light does
n = 256
light = unit(gaussian_filter1d(r.standard_normal((n, n)), 1.1, axis=1, mode='wrap'))
colour = np.dstack([unit(gaussian_filter(r.standard_normal((n, n)), (1.2, 7), mode='wrap')) for _ in range(3)])
colour -= colour.mean(2, keepdims=True)
v = light[..., None] * .55 + colour * .26
up, down = np.clip(v, 0, None), np.clip(-v, 0, None)
bright = up.max(2); dark = down.min(2) + np.clip(-light, 0, None) * .35
on = bright > dark
save('grain', np.where(on[..., None], up / np.maximum(bright, 1e-6)[..., None] * .5 + .5, 0), np.where(on, bright * .55, dark * .7))
# lines: two rows of light, two a little darker
a = np.zeros((4, 4)); a[2:] = 1
save('scan', np.zeros((4, 4, 3)), a * .5)
# the band that rolls through when the heads lose the track: white streaks, thick in the middle
w, h = 512, 64
band = np.zeros((h, w))
for y in range(h):
    k = np.exp(-((y - h / 2) / (h * .2)) ** 2)
    for _ in range(int(r.poisson(13 * k))):
        x, l = r.integers(0, w), int(r.exponential(34) + 4)
        s = np.exp(-np.arange(l) / (l * .45)) * r.uniform(.35, 1)
        band[y, (x + np.arange(l)) % w] = np.maximum(band[y, (x + np.arange(l)) % w], s)
    band[y] = np.maximum(band[y], .16 * k * r.random(w))
save('roll', np.ones((h, w, 3)) * np.array([.96, .98, 1]), gaussian_filter1d(band, .7, axis=1, mode='wrap'))
# the corners of a small cheap lens
y, x = np.mgrid[0:256, 0:256] / 127.5 - 1
d = np.sqrt((x * .92) ** 2 + (y * .92) ** 2)
save('corner', np.zeros((256, 256, 3)), np.clip((d - .62) / .68, 0, 1) ** 1.8 * .85)

# the pointer, 64 by 64 with the point in the middle.  In the game it is so faint that on most walls you don't see it at all; with something to open in reach there is a ring round it.
# Only in the settings, where you have to find it, it is solid and has a dark edge
def pointer(name, strong, ring=False, edge=0.):
    s, k = 64, 8
    y, x = (np.mgrid[0:s * k, 0:s * k] + .5) / k - s / 2
    d = np.sqrt(x * x + y * y)
    core = np.clip((2.6 + edge - d) * 1.5, 0, 1) * strong
    if ring: core = np.maximum(core, np.clip((.9 - abs(d - 9.5)) * 1.6, 0, 1) * strong)
    dark = np.clip((4.9 - d) * 1.2, 0, 1) * edge
    a = core + (1 - core) * dark
    c = (core / np.maximum(a, 1e-6))[..., None] * np.array([1., .87, .42])
    f = lambda v: v.reshape(s, k, s, k, -1).mean((1, 3))
    A = f(a)[..., 0]
    save(name, f(c * a[..., None]) / np.maximum(A, 1e-6)[..., None], A)
pointer('faint', .26); pointer('reach', .42, True); pointer('dot', 1., False, .5)
