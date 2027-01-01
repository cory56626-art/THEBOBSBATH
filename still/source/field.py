# solid shapes from simple ones (distance fields on a grid), for sculpting the Still Life.  Metres; +x its left, -y the way it faces, z up
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
V = lambda *a: np.array(a, float)
nz = lambda v: np.asarray(v, float) / (np.linalg.norm(v) + 1e-12)
def rot(axis, a):
    x, y, z = nz(axis); c, s = np.cos(a), np.sin(a); C = 1 - c
    return np.array([[c + x * x * C, x * y * C - z * s, x * z * C + y * s], [y * x * C + z * s, c + y * y * C, y * z * C - x * s], [z * x * C - y * s, z * y * C + x * s, c + z * z * C]])
class Field:
    def __init__(s, lo, hi, h):
        s.lo, s.h = np.array(lo, float), h; s.n = np.ceil((np.array(hi, float) - s.lo) / h).astype(int) + 1
        s.ax = [(s.lo[i] + h * np.arange(s.n[i])).astype(np.float32) for i in range(3)]; s.D = np.full(s.n, 1., np.float32)
    def near(s, m, M):                                        # the part of the grid between two corners
        q = [slice(max(0, int((m[i] - s.lo[i]) / s.h)), max(0, min(s.n[i], int((M[i] - s.lo[i]) / s.h) + 2))) for i in range(3)]
        if min(a.stop - a.start for a in q) <= 0: return None, None
        return tuple(q), np.meshgrid(*[s.ax[i][q[i]] for i in range(3)], indexing='ij', sparse=True)
    def mix(s, q, e, k, cut=False):                           # k: how far two shapes melt into each other
        o = s.D[q]
        if cut: g = np.clip(.5 - .5 * (o + e) / k, 0, 1); s.D[q] = o * (1 - g) - e * g + k * g * (1 - g)
        else: g = np.clip(.5 + .5 * (o - e) / k, 0, 1); s.D[q] = o * (1 - g) + e * g - k * g * (1 - g)
    def cone(s, a, b, ra, rb=None, k=.01, cut=False, flat=None):  # flat: (direction, how many times thinner that way)
        rb = ra if rb is None else rb; a, b = np.array(a, float), np.array(b, float); pad = max(ra, rb) + 3 * k + 3 * s.h
        q, X = s.near(np.minimum(a, b) - pad, np.maximum(a, b) + pad)
        if q is None: return
        d = b - a; L = max(1e-9, d @ d); t = np.clip(sum((X[i] - a[i]) * d[i] for i in range(3)) / L, 0, 1); r = [X[i] - (a[i] + t * d[i]) for i in range(3)]
        if flat is not None: n, f = nz(flat[0]), flat[1]; c = sum(r[i] * n[i] for i in range(3)) * (f - 1); r = [r[i] + c * n[i] for i in range(3)]
        s.mix(q, np.sqrt(sum(x * x for x in r)) - (ra + (rb - ra) * t), k, cut)
    def ball(s, c, r, k=.01, cut=False, R=None):              # r: one radius or three; R: how it is turned
        c = np.array(c, float); r = np.ones(3) * r; pad = r.max() + 3 * k + 3 * s.h; q, X = s.near(c - pad, c + pad)
        if q is None: return
        p = [X[i] - c[i] for i in range(3)]
        if R is not None: p = [sum(p[j] * R[j, i] for j in range(3)) for i in range(3)]
        a = np.sqrt(sum((p[i] / r[i]) ** 2 for i in range(3))); g = np.sqrt(sum((p[i] / r[i] ** 2) ** 2 for i in range(3))); s.mix(q, a * (a - 1) / np.maximum(g, 1e-6), k, cut)
    def box(s, c, half, r=.005, k=.004, cut=False, R=None):
        c = np.array(c, float); half = np.array(half, float); pad = np.linalg.norm(half) + 3 * k + 3 * s.h; q, X = s.near(c - pad, c + pad)
        if q is None: return
        p = [X[i] - c[i] for i in range(3)]
        if R is not None: p = [sum(p[j] * R[j, i] for j in range(3)) for i in range(3)]
        d = [np.abs(p[i]) - (half[i] - r) for i in range(3)]; s.mix(q, np.sqrt(sum(np.maximum(x, 0) ** 2 for x in d)) + np.minimum(np.maximum(np.maximum(d[0], d[1]), d[2]), 0) - r, k, cut)
    def line(s, pts, r, k=.01, cut=False, flat=None):         # a chain of cones
        r = np.ones(len(pts)) * r
        for i in range(len(pts) - 1): s.cone(pts[i], pts[i + 1], r[i], r[i + 1], k, cut, flat)
    def noise(s, size, amp, seed=0, stretch=(1, 1, 1)):       # size: of its bumps
        g = np.random.default_rng(seed); q = np.maximum(1, np.array(stretch, float) * size / s.h / 2.5); m = np.ceil(s.n / q).astype(int) + 4
        n = gaussian_filter(g.standard_normal(m).astype(np.float32), 1.); n /= n.std(); near_ = np.flatnonzero(np.abs(s.D.ravel()) < 4 * s.h + 4 * amp); I = np.unravel_index(near_, s.D.shape); X = [I[i].astype(np.float32) / q[i] + 1.5 for i in range(3)]; s.D.ravel()[near_] += amp * map_coordinates(n, X, order=3, mode='nearest').astype(np.float32)
    def at(s, p): return map_coordinates(s.D, ((np.asarray(p) - s.lo) / s.h).T, order=1, mode='nearest')
    def mesh(s):
        from skimage import measure
        v, f, _, _ = measure.marching_cubes(s.D, 0., spacing=(s.h,) * 3); v = v.astype(float); out = np.einsum('ij,ij->i', v[f[:, 0]], np.cross(v[f[:, 1]], v[f[:, 2]])).sum() > 0; return v + s.lo, f if out else f[:, ::-1]        # seen from outside they run anticlockwise
