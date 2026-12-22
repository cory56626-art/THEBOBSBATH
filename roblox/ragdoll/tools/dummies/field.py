"""Signed distance fields on grids: from a mesh, combining, and back to a mesh. Negative = inside."""
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import distance_transform_edt, map_coordinates
from skimage.measure import marching_cubes
def tris(f): f = np.asarray(f); return f if f.shape[1] == 3 else np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])
def vnormals(v, f):
    f = tris(f); a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; fn = np.cross(b - a, c - a); n = np.zeros_like(v)
    for k in range(3): np.add.at(n, f[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
class Grid:
    def __init__(s, lo, hi, h):
        s.lo = np.array(lo, float); s.h = h; s.n = np.ceil((np.array(hi) - s.lo) / h).astype(int) + 1
        s.ax = [s.lo[i] + h * np.arange(s.n[i]) for i in range(3)]
        s.x, s.y, s.z = (s.ax[0][:, None, None].astype(np.float32), s.ax[1][None, :, None].astype(np.float32), s.ax[2][None, None, :].astype(np.float32))
    def pts(s, m=None):
        g = np.stack(np.broadcast_arrays(s.x, s.y, s.z), -1); return g[m] if m is not None else g.reshape(-1, 3)
    def sample(s, fld, p): return map_coordinates(fld, ((p - s.lo) / s.h).T, order=1, mode='nearest')
def surf_samples(v, f, step, extra=()):
    """even points on the surface with smooth normals (and any per-vertex values in extra)"""
    t = tris(f); vn = vnormals(v, f); a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    L = np.maximum(np.maximum(np.linalg.norm(b - a, axis=1), np.linalg.norm(c - b, axis=1)), np.linalg.norm(a - c, axis=1))
    k = np.clip(np.ceil(L / step).astype(int), 1, 40); P, N, X = [v], [vn], [[e] for e in extra]
    for q in np.unique(k):
        s = t[k == q]; ij = [(i, j) for i in range(q + 1) for j in range(q + 1 - i) if not (i in (0, q) and j in (0, q)) and not (i == 0 and j == q)]
        if q == 1: ij = [(1/3, 1/3)]
        w = np.array([(1 - (i + j) / q, i / q, j / q) for i, j in ij], float)
        mix = lambda A: np.einsum('ka,tac->tkc', w, A[s]).reshape(-1, A.shape[1])
        P.append(mix(v)); N.append(mix(vn))
        for e, x in zip(extra, X): x.append(mix(e[:, None])[:, 0])
    N = np.concatenate(N); return np.concatenate(P), N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9), [np.concatenate(x) for x in X]
def from_mesh(g, v, f, band=.16, step=None, extra=()):
    """distance near the surface from the tangent planes of the closest samples; further out from the grid itself"""
    P, N, X = surf_samples(v, f, step or g.h * .7, extra); T = cKDTree(P)
    occ = np.ones(g.n, bool); ij = np.round((P - g.lo) / g.h).astype(int); ok = ((ij >= 0) & (ij < g.n)).all(1); occ[tuple(ij[ok].T)] = False
    far = distance_transform_edt(occ).astype(np.float32) * g.h; near = far < band
    q = g.pts(near); d, i = T.query(q, k=3, workers=4); w = 1 / np.maximum(d, 1e-5) ** 2; w /= w.sum(1, keepdims=True)
    e = np.einsum('nkc,nkc->nk', q[:, None] - P[i], N[i]); plane = (e * w).sum(1); near_d = d[:, 0]
    # tangent-plane distance up close, true distance further away
    m = np.clip((near_d - 1.2 * g.h) / (2 * g.h), 0, 1); val = plane * (1 - m) + np.sign(plane) * near_d * m
    S = np.full(g.n, band, np.float32); S[near] = val
    # inside or outside beyond the band: spread the sign from the band
    from scipy.ndimage import label
    lab, k = label(~near); out = lab[0, 0, 0] if lab[0, 0, 0] else -1; S[(lab > 0) & (lab != out)] = -band
    EX = []
    for x in X: a = np.zeros(g.n, np.float32); a[near] = (x[i] * w).sum(1); EX.append(a)
    return S, near, EX
def smin(a, b, k): h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * .25
def smax(a, b, k): return -smin(-a, -b, k)
def ball(g, c, r): return np.sqrt((g.x - c[0])**2 + (g.y - c[1])**2 + (g.z - c[2])**2) - r
def ellip(g, c, r):
    x, y, z = g.x - c[0], g.y - c[1], g.z - c[2]; k0 = np.sqrt((x / r[0])**2 + (y / r[1])**2 + (z / r[2])**2); k1 = np.sqrt((x / r[0]**2)**2 + (y / r[1]**2)**2 + (z / r[2]**2)**2)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def caps(g, a, b, r0, r1=None):
    """a round bar from a to b"""
    a, b = np.array(a, float), np.array(b, float); d = b - a; t = np.clip(((g.x - a[0]) * d[0] + (g.y - a[1]) * d[1] + (g.z - a[2]) * d[2]) / (d @ d), 0, 1)
    return np.sqrt((g.x - a[0] - d[0] * t)**2 + (g.y - a[1] - d[1] * t)**2 + (g.z - a[2] - d[2] * t)**2) - (r0 + ((r1 if r1 is not None else r0) - r0) * t)
def disc(g, c, axis, r, half, k=.012):
    a = np.array(axis, float); a /= np.linalg.norm(a); dx, dy, dz = g.x - c[0], g.y - c[1], g.z - c[2]
    t = dx * a[0] + dy * a[1] + dz * a[2]; rr = np.sqrt(np.maximum(dx * dx + dy * dy + dz * dz - t * t, 0)); return smax(rr - r, np.abs(t) - half, k)
def box(g, c, half, k=.01):
    q = [np.abs(a - m) - h for a, m, h in zip((g.x, g.y, g.z), c, half)]; return smax(smax(q[0], q[1], k), q[2], k)
def mesh(g, F):
    v, f, _, _ = marching_cubes(F.astype(np.float32), 0.0, spacing=(g.h,) * 3); return v + g.lo, f[:, ::-1].copy() if False else f
def grad(g, F, p):
    e = g.h * .75; G = np.stack([(g.sample(F, p + np.eye(3)[i] * e) - g.sample(F, p - np.eye(3)[i] * e)) for i in range(3)], 1)
    return G / np.maximum(np.linalg.norm(G, axis=1, keepdims=True), 1e-9)
