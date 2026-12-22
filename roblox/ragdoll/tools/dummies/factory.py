"""Turns a character's volumes and paint into one low-poly, textured, bending body in Roblox's 15 parts."""
import numpy as np, io, os, sys, time
sys.path[:0] = [__import__('os').path.dirname(__import__('os').path.abspath(__file__))]
from field import *; from rig import J, V, PARTS; import kit as K, head as H, xatlas, fast_simplification as fs
from PIL import Image; from scipy.ndimage import map_coordinates, distance_transform_edt
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
FACE = {"Jaw": H.JAW, "EyeR": H.EYE, "EyeL": H.EYE * [-1, 1, 1], "LidR": H.EYE, "LidL": H.EYE * [-1, 1, 1], "LowR": H.EYE, "LowL": H.EYE * [-1, 1, 1], "BrowR": V(.185, 2.18, -.42), "BrowL": V(-.185, 2.18, -.42)}
def parts_of(v, f):
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    return connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]])), (len(v), len(v))), False)[1][f[:, 0]]
def lowpoly(g, F, target):
    v, f = mesh(g, F); lab = parts_of(v, f); a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; vol = np.bincount(lab, np.einsum('ij,ij->i', a, np.cross(b, c)) / 6); big = np.abs(vol) > np.abs(vol).max() * 2e-4   # crumbs and closed-in bubbles go
    top = np.sign(vol[np.argmax(np.abs(vol))]); f = f[(big & (np.sign(vol) == top))[lab]]; use = np.unique(f); f = np.searchsorted(use, f); v = v[use]
    room = lambda v, f: np.einsum('ij,ij->', v[f[:, 0]], np.cross(v[f[:, 1]], v[f[:, 2]])) / 6; full = room(v, f)
    for a in (2, 3, 4, 5, 6, 7, 7):
        if len(f) <= target * 1.03: break
        v2, f2 = fs.simplify(v.astype(np.float32), f.astype(np.int64), target_count=max(target, int(len(f) * (.35 if a < 5 else .7))), agg=a)
        if abs(room(v2.astype(float), f2) / full - 1) > .03: break          # never lose the shape
        v, f = v2, f2
    v = v.astype(float)
    for _ in range(3): v -= np.clip(g.sample(F, v), -.02, .02)[:, None] * grad(g, F, v)
    return v, f
def refine(v, f, longest, snap, rounds=4):
    """cut edges that are too long for where they are, so joints have enough points to bend"""
    for _ in range(rounds):
        e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, inv = np.unique(e, axis=0, return_inverse=True); inv = inv.reshape(3, -1).T; a, b = v[u[:, 0]], v[u[:, 1]]; bad = np.linalg.norm(a - b, axis=1) > longest((a + b) / 2)
        L = np.linalg.norm(a - b, axis=1)[inv]; far = L == L.max(1, keepdims=True); has = bad[inv].any(1); mark = np.zeros(len(u), bool); mark[inv[far & has[:, None]]] = True; mark |= bad
        if not mark.any(): break
        mid = np.full(len(u), -1); mid[mark] = len(v) + np.arange(mark.sum()); v = np.concatenate([v, snap((a[mark] + b[mark]) / 2)]); out = []
        for t, m in zip(f, mid[inv]):
            k = (m >= 0).sum()
            if k == 0: out.append(t); continue
            r = {1: int(np.argmax(m >= 0)), 2: int(np.argmax(m < 0)), 3: 0}[k]; (A, B, C), (x, y, z) = np.roll(t, -r), np.roll(m, -r)   # x on AB, y on BC, z on CA
            out += [(A, x, C), (x, B, C)] if k == 1 else ([(y, C, z), (A, B, y), (A, y, z)] if k == 2 else [(A, x, z), (x, B, y), (z, y, C), (x, y, z)])
        f = np.array(out)
    return v, f
def bendy(p, soft):
    """longest edge allowed at p: short where the weights blend"""
    c = K.joints(np.abs(p[:, 0]), p[:, 1], p[:, 2]); x, y = np.abs(p[:, 0]), p[:, 1]; arm = x > K.armx(y); L = np.full(len(p), 9.)
    for k, ok in (('E', arm & (y < .7) & (y > -.4)), ('W', arm & (y < -.4)), ('S', y > .5), ('K', y < -1.6), ('A', y < -2.9), ('H', ~arm & (y < -.6) & (y > -1.7)), ('Y', ~arm & (y < .1) & (y > -.95)), ('N', (y > 1.0) & (x < .5))): L = np.where(ok & (np.abs(c[k]) < soft[k] * 1.1), np.minimum(L, max(soft[k] * .80, .10)), L)
    return L
class Piece:
    """name, mesh, the volumes its paint is looked up in ({material: field}), which face bone turns it (None = the body)"""
    def __init__(s, name, v, f, g=None, layers=None, mat=None, bone=None, n=None, room=1.0): s.name, s.v, s.f, s.g, s.layers, s.mat, s.bone, s.room = name, v, f, g, layers, mat, bone, room; s.n = n if n is not None else (grad(g, np.minimum.reduce(list(layers.values())), v) if g else vnormals(v, f))
def gap(x, y, half=.019):
    """a thin slot from the armpit down past the hand, and one between the legs: without it a sleeve grows into the shirt beside it and a raised arm drags a web of cloth along"""
    x = np.abs(x); arm = np.where(y > -1.6, x - K.armx(np.maximum(y, -1.6)), 9.); return np.maximum(half - np.hypot(arm, np.maximum(y - .60, 0)), half - np.hypot(x, np.maximum(y + 1.38, 0)))
def tabs(v, f):
    """scraps of coat or trouser that the slot cut off on the hand's side"""
    lab = parts_of(v, f); keep = np.ones(lab.max() + 1, bool)
    for i in range(lab.max() + 1):
        q = v[np.unique(f[lab == i])]; x = np.abs(q[:, 0]) - K.armx(np.maximum(q[:, 1], -1.6)); keep[i] = not (q[:, 1].max() < .45 and q[:, 1].min() > -1.65 and x.min() > -.03 and x.max() < .15)
    f = f[keep[lab]]; use = np.unique(f); return v[use], np.searchsorted(use, f)
def solid(name, g, layers, target, soft=None, **k):
    if soft: slot = gap(g.x, g.y).astype(np.float32); layers = {q: np.maximum(L, slot) for q, L in layers.items()}
    F = np.minimum.reduce(list(layers.values())); v, f = lowpoly(g, F, target)
    if soft: v, f = tabs(v, f)
    if soft:
        def snap(q):
            for _ in range(3): q = q - np.clip(g.sample(F, q), -.02, .02)[:, None] * grad(g, F, q)
            return q
        v, f = refine(v, f, lambda q: bendy(q, soft), snap)
    return Piece(name, v, f, g, layers, **k)
def unwrap(pieces, size):
    at = xatlas.Atlas(); co = xatlas.ChartOptions(); co.max_cost, co.max_iterations, co.normal_deviation_weight, co.straightness_weight, co.roundness_weight = 3.2, 3, 1.3, 4.0, .02
    for p in pieces: at.add_mesh(((p.v - p.v.mean(0)) * p.room).astype(np.float32), p.f.astype(np.uint32), p.n.astype(np.float32))
    po = xatlas.PackOptions(); po.resolution, po.padding, po.bilinear, po.blockAlign, po.bruteForce, po.rotate_charts = size, 4 if size > 1024 else 3, True, False, False, True
    at.generate(co, po); out = []
    s = size / max(at.width, at.height)
    for i in range(len(pieces)): vm, idx, uv = at[i]; out.append((vm.astype(int), idx.astype(int), uv * [at.width, at.height] * s))
    return out, at.utilization if np.isscalar(at.utilization) else float(np.mean(at.utilization))
def raster(uv, F, size):
    R, C, T, W = [], [], [], []
    for k, p in enumerate(uv[F]):
        x0, y0 = np.floor(p.min(0) - 1).astype(int); x1, y1 = np.ceil(p.max(0) + 1).astype(int); x, y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); a, b, c = p
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9: continue
        w0 = ((b[1] - c[1]) * (x - c[0]) + (c[0] - b[0]) * (y - c[1])) / den; w1 = ((c[1] - a[1]) * (x - c[0]) + (a[0] - c[0]) * (y - c[1])) / den; w = np.stack([w0, w1, 1 - w0 - w1], -1)
        slack = .6 * np.sqrt(((p[[1, 2, 0]] - p[[2, 0, 1]]) ** 2).sum(1)) / abs(den); j, i = np.nonzero((w >= -slack).all(-1)); ok = (i + x0 >= 0) & (i + x0 < size) & (j + y0 >= 0) & (j + y0 < size)
        R.append(j[ok] + y0); C.append(i[ok] + x0); T.append(np.full(ok.sum(), k)); W.append(w[j[ok], i[ok]])
    R, C, T, W = map(np.concatenate, (R, C, T, W)); o = np.argsort(W.min(1), kind='stable'); where = np.full(size * size, -1); where[R[o] * size + C[o]] = o; o = where[where >= 0]
    W = np.clip(W[o], 0, None); return R[o], C[o], T[o], W / W.sum(1, keepdims=True)
def tangents(v, n, uv, F):
    e1, e2 = v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]]; d1, d2 = uv[F[:, 1]] - uv[F[:, 0]], uv[F[:, 2]] - uv[F[:, 0]]; det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]; det = np.where(np.abs(det) < 1e-9, 1e-9, det)[:, None]
    t = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / det; b = (e2 * d1[:, :1] - e1 * d2[:, :1]) / det; area = np.linalg.norm(np.cross(e1, e2), axis=1, keepdims=True); T, B = np.zeros_like(v), np.zeros_like(v)
    for k in range(3): np.add.at(T, F[:, k], unit(t) * area); np.add.at(B, F[:, k], unit(b) * area)
    T = unit(T - n * (T * n).sum(1, keepdims=True)); sd = np.sign((np.cross(n, T) * B).sum(1, keepdims=True)); return T, np.where(sd == 0, 1, sd)
class Texels:
    """every painted pixel with its place on the character"""
    def __init__(s, p, n, mats, who, piece):
        s.p, s.n, s.mats, s.who, s.piece = p.astype(np.float32), n.astype(np.float32), mats, who, piece; k = len(p); s.col, s.a, s.rough, s.metal, s.ao, s.edge = np.ones((k, 3), np.float32), np.ones(k, np.float32), np.full(k, .6, np.float32), np.zeros(k, np.float32), np.ones(k, np.float32), np.zeros(k, np.float32); s.glow = np.zeros((k, 3), np.float32)
        s.x, s.y, s.z = s.p.T; s.ax = np.abs(s.x); s.j = {k: np.asarray(v, np.float32) for k, v in K.joints(s.ax, s.y, s.z).items()}
    def m(s, *names): return np.isin(s.who, [s.mats.index(k) for k in names if k in s.mats])
    def on(s, *names): return np.isin(s.piece, names)
    def put(s, w, col=None, a=1., rough=None, metal=None):
        """lay paint over what is there; w = how much, 0..1"""
        w = np.asarray(w, np.float32) * np.ones(len(s.p), np.float32); W = w[:, None]
        if col is not None: c = hexc(col) if isinstance(col, str) else np.asarray(col, np.float32); an = w * a + s.a * (1 - w); s.col = np.where(an[:, None] > 1e-4, (c * W * a + s.col * (s.a * (1 - w))[:, None]) / np.maximum(an, 1e-4)[:, None], s.col); s.a = an
        if rough is not None: s.rough = s.rough * (1 - w) + rough * w
        if metal is not None: s.metal = s.metal * (1 - w) + metal * w
    def shine(s, w, col, k=1.):
        """paint that gives off light"""
        s.put(w, col, rough=.3); w = np.clip(np.asarray(w, np.float32), 0, 1)[:, None]; s.glow = s.glow * (1 - w) + hexc(col) * k * w
    def tint(s, w, rough=None): """let the part's own colour show"""; s.a = s.a * (1 - w); s.rough = s.rough if rough is None else s.rough * (1 - w) + rough * w
    def flat(s, c, right, up, face=None, depth=.35, lean=.25):
        """drawing-board coordinates on a plane through c: across, up (studs) and whether this pixel faces it"""
        d = s.p - np.asarray(c, np.float32); right, up = unit(np.array(right, float)), unit(np.array(up, float)); nn = np.cross(up, right) if face is None else np.array(face, float); return d @ right.astype(np.float32), d @ up.astype(np.float32), ((s.n @ nn.astype(np.float32)) > lean) & (np.abs(d @ nn.astype(np.float32)) < depth)
    def decal(s, im, c, right, up, w, h, only=None, **k):
        """im: float (H, W) coverage or (H, W, 4)"""
        u, v, ok = s.flat(c, right, up, **k); i, j = (.5 - v / h) * im.shape[0] - .5, (.5 + u / w) * im.shape[1] - .5; ok &= (i > -1) & (j > -1) & (i < im.shape[0]) & (j < im.shape[1]); ok = ok if only is None else ok & only
        smp = lambda ch: map_coordinates(ch, [i[ok], j[ok]], order=1, cval=0); out = np.zeros((len(s.p), 4 if im.ndim == 3 else 1), np.float32); out[ok] = np.stack([smp(im[..., q]) for q in range(4)], 1) if im.ndim == 3 else smp(im)[:, None]; return out if im.ndim == 3 else out[:, 0]
hexc = lambda h: np.array([int(h[i:i+2], 16) for i in (1, 3, 5)], np.float32) / 255
_N = np.random.default_rng(5).random((64, 64, 64), np.float32) * 2 - 1
def noise(p, size, seed=0): return map_coordinates(_N, ((p / size + seed * 7.31) % 64).T, order=1, mode='grid-wrap')
def fbm(p, size, n=4, seed=0): return sum(noise(p, size / 2 ** i, seed + i) * .55 ** i for i in range(n)) / 1.6
def png(a): b = io.BytesIO(); Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(b, 'PNG', compress_level=6); return b.getvalue()
def build(name, pieces, paint, bump, size=2048, soft=K.STIFF, faceless=False, log=True):
    size = size // int(os.environ.get('DRAFT', 1))
    t0 = time.time(); un, util = unwrap(pieces, size); V_, N_, U_, F_, P_, off = [], [], [], [], [], 0
    for i, (p, (vm, idx, uv)) in enumerate(zip(pieces, un)): V_.append(p.v[vm]); N_.append(unit(p.n[vm])); U_.append(uv); F_.append(idx + off); P_.append(np.full(len(vm), i)); off += len(vm)
    v, n, uv, f, pc = map(np.concatenate, (V_, N_, U_, F_, P_)); t1 = time.time()
    R, C, T, W = raster(uv, f, size); mix = lambda A: np.einsum('nk,nkc->nc', W, A[f[T]]); p, nl = mix(v), unit(mix(n)); tg, sd = tangents(v, n, uv, f); tl = unit(mix(tg)); bl = np.cross(nl, tl) * sd[f[T[:]][:, 0]]
    pid = pc[f[T][:, 0]]; mats = sorted({m for q in pieces for m in (q.layers or {q.mat: 0})}); who = np.zeros(len(p), int); nh = nl.copy(); ao = np.ones(len(p)); edge = np.zeros(len(p))
    for i, q in enumerate(pieces):
        k = pid == i
        if q.layers is None: who[k] = mats.index(q.mat); continue
        U = np.minimum.reduce(list(q.layers.values())); x = p[k]
        for _ in range(3): x = x - np.clip(q.g.sample(U, x), -.02, .02)[:, None] * grad(q.g, U, x)
        x = np.where(np.linalg.norm(x - p[k], axis=1, keepdims=True) < .06, x, p[k]); p[k] = x; nn = grad(q.g, U, x); nh[k] = np.where((nn * nl[k]).sum(1, keepdims=True) > .15, nn, nl[k])
        ls = list(q.layers); who[k] = np.array([mats.index(m) for m in ls])[np.argmin(np.stack([q.g.sample(q.layers[m], x) for m in ls]), 0)]
        o = np.zeros(len(x))
        for d, w in ((.03, .30), (.07, .35), (.13, .35)): o += w * np.clip(1 - q.g.sample(U, x + nh[k] * d) / d, 0, 1)
        ao[k] = np.where(gap(x[:, 0], x[:, 1], .05) > 0, np.maximum(1 - o, .6), 1 - o); edge[k] = np.clip(-(q.g.sample(U, x + nh[k] * -.03) + .03) / .03 * -1, -1, 1)
    X = Texels(p, nh, mats, who, np.array([q.name for q in pieces])[pid]); X.ao, X.edge = ao.astype(np.float32), edge.astype(np.float32); X.tri = T
    e = .0045; h0 = bump(X, X.p); dT, dB = (bump(X, X.p + (d * e).astype(np.float32)) - h0 for d in (tl, bl)); X.h = h0; nh = unit(nh - tl * (dT / e)[:, None] - bl * (dB / e)[:, None]); X.n = nh.astype(np.float32); paint(X); t2 = time.time()
    tn = np.stack([(nh * tl).sum(1), -(nh * bl).sum(1), (nh * nl).sum(1)], 1); tn[:, 2] = np.maximum(tn[:, 2], .1); tn = unit(tn)   # v runs down the picture, green runs up
    im = np.zeros((size, size, 4), np.float32); nm = np.zeros((size, size, 3), np.float32); nm[:] = (.5, .5, 1); rm = np.zeros((size, size, 3), np.float32); im[R, C] = np.c_[X.col, X.a]; nm[R, C] = tn * .5 + .5; rm[R, C] = np.stack([0 * X.a, X.rough, X.metal], 1)
    hole = np.ones((size, size), bool); hole[R, C] = False; ii = distance_transform_edt(hole, return_distances=False, return_indices=True); im, nm, rm = im[ii[0], ii[1]], nm[ii[0], ii[1]], rm[ii[0], ii[1]]
    # the rig
    names = ["Root", "HumanoidRootNode"] + RIGN; W16 = np.zeros((len(v), len(names) + len(FACE)), np.float32); allb = names + list(FACE); w = K.weights(v, soft)
    for i, q in enumerate(pieces):
        k = pc == i
        if q.bone is None: W16[np.ix_(k, [names.index(r) for r in K.RIG])] = w[k]
        else:
            for sfx, sgn in (('R', v[:, 0] >= 0), ('L', v[:, 0] < 0)): b = q.bone if q.bone in allb else q.bone + sfx; W16[k & sgn, allb.index(b)] = 1
    np.savez(f'w/{name}.npz', v=v, f=f, n=n, uv=uv / size, W=W16, bones=np.array(allb), pc=pc, names=np.array([q.name for q in pieces]))
    Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)).save(f'w/{name}_base.png', compress_level=3); Image.fromarray((nm * 255 + .5).astype(np.uint8)).save(f'w/{name}_normal.png', compress_level=3)
    for q, c in (('rough', 1), ('metal', 2)): Image.fromarray((rm[..., c] * 255 + .5).astype(np.uint8)).save(f'w/{name}_{q}.png', compress_level=3)
    Image.fromarray((rm * 255 + .5).astype(np.uint8)).save(f'w/{name}_rm.png', compress_level=3)
    if X.glow.any(): gl = np.zeros((size, size, 3), np.float32); gl[R, C] = X.glow; gl = gl[ii[0], ii[1]]; Image.fromarray((np.clip(gl, 0, 1) * 255 + .5).astype(np.uint8)).save(f'w/{name}_glow.png', compress_level=3)
    elif os.path.exists(f'w/{name}_glow.png'): os.remove(f'w/{name}_glow.png')
    if log: print(name, len(f), 'tris', len(v), 'verts', round(100 * len(R) / size ** 2), '% used', 'unwrap', round(t1 - t0, 1), 'paint', round(t2 - t1, 1), 'all', round(time.time() - t0, 1), flush=True)
RIGN = ["LowerTorso", "UpperTorso", "Head"] + [s + p for s in ("Left", "Right") for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]
