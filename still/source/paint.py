# its colours and bumps.  Every spot of the two pictures knows where on the body it lies, so this is painted straight onto the sculpture.
# The face is one staff photo of somebody who never existed, printed on it twice: once where it belongs, and once 24 degrees too far round
import numpy as np, os; from PIL import Image; from scipy.ndimage import gaussian_filter, map_coordinates, binary_dilation, distance_transform_edt
from field import *; import head, body, bones as Bn
ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1)); C = lambda *c: np.array(c, float) / 255
load = lambda p: np.asarray(Image.open(p).convert('RGB'), float) / 255
def tex(im, u, v): h, w = im.shape[:2]; return np.stack([map_coordinates(im[..., i], [v, u], order=1, mode='reflect') for i in range(im.shape[2])], -1)
def mirror(im, u, v):                                         # a cut-out of a photo, over and over, every second one turned round so the edges meet
    h, w = im.shape[:2]; f = lambda q, n: n - 1 - np.abs((q % (2 * n)) - (n - .5)) + .0; return tex(im, np.clip(f(u, w), 0, w - 1), np.clip(f(v, h), 0, h - 1))
def noise(p, size, seed=0):                                   # soft noise in space, about -1..1
    g = np.random.default_rng(seed); n = gaussian_filter(g.standard_normal((48,) * 3), 1., mode='wrap'); n /= n.std() * 2; return map_coordinates(n, ((p / size * 2.5) % 48).T, order=1, mode='grid-wrap')
def many(p, size, seed, k=4): return sum(noise(p, size / 2 ** i, seed + i) / 1.7 ** i for i in range(k)) / 1.9
grey = lambda c: c @ np.array([.3, .59, .11])
mix = lambda a, b, w: a * (1 - w[:, None]) + b * w[:, None]
# ---- the photo, made ready
MARKS = [  # on the head (degrees round from the front, height in cm) -> on the photo
    (22.6, 0, 626, 448), (-22.6, 0, 386, 451), (36.5, .1, 679, 452), (-36.5, .1, 335, 455), (12, -.1, 563, 462), (-12, -.1, 449, 462), (22.6, .66, 626, 426), (-22.6, .5, 386, 429), (22.6, -.5, 626, 470), (-22.6, -.42, 386, 473),
    (24, 2.3, 640, 393), (-24, 2.3, 372, 395), (42, 1.5, 714, 434), (-42, 1.5, 300, 436), (7, 1.6, 568, 410), (-7, 1.6, 442, 410), (0, .9, 506, 440), (0, -3.2, 506, 588), (0, -4.35, 507, 628), (11.6, -3.5, 580, 590), (-11.6, -3.5, 437, 592),
    (66, -3.9, 640, 663), (-66, -3.9, 379, 665), (0, -5.45, 508, 652), (0, -5.95, 508, 666), (0, -7.5, 508, 722), (0, -8.2, 508, 752), (33, -4.75, 572, 655), (-33, -4.75, 444, 655), (33, -5.25, 575, 667), (-33, -5.25, 441, 667), (33, -6.6, 578, 715), (-33, -6.6, 438, 716), (33, -7.2, 582, 737), (-33, -7.2, 434, 738),
    (0, -9.0, 508, 775), (0, -11.9, 508, 876), (30, -11., 590, 852), (-30, -11., 426, 852), (62, -9.3, 712, 740), (-62, -9.3, 303, 740), (48, -2.9, 690, 570), (-48, -2.9, 324, 570), (76, -1, 755, 530), (-76, -1, 259, 530), (66, 2.6, 742, 395), (-66, 2.6, 272, 395),
    (0, 7.6, 508, 222), (32, 6.6, 672, 232), (-32, 6.6, 345, 240), (0, 4.5, 508, 330), (0, -15, 508, 955), (45, -15, 645, 935), (-45, -15, 372, 935), (90, -6, 742, 690), (-90, -6, 268, 690)]
def warp():
    M = np.array(MARKS, float); p = M[:, :2] / [6.5, 1.]; U = lambda d2: np.where(d2 > 1e-12, d2 * np.log(np.maximum(d2, 1e-12)), 0); n = len(p); K = U(((p[:, None] - p[None]) ** 2).sum(-1)) + np.eye(n) * .25; Q = np.c_[np.ones(n), p]; A = np.block([[K, Q], [Q.T, np.zeros((3, 3))]]); X = np.linalg.solve(A, np.r_[M[:, 2:], np.zeros((3, 2))])
    def f(deg, z):
        q = np.stack([np.clip(deg, -95, 95) / 6.5, np.clip(z, -17, 9)], -1); o = np.zeros((len(q), 2))
        for i in range(0, len(q), 60000): s = q[i:i + 60000]; o[i:i + 60000] = U(((s[:, None] - p[None]) ** 2).sum(-1)) @ X[:n] + np.c_[np.ones(len(s)), s] @ X[n:]
        return o
    return f
def photo(pics):
    im = load(pics + '/badge.png'); yy, xx = np.mgrid[:1024, :1024]; L = grey(im)
    B = gaussian_filter(im, (26, 26, 0)); hot = np.clip((L - grey(B) - .03) / .12, 0, 1); hot = gaussian_filter(hot, 2)[..., None]; im = im * (1 - hot * .85) + B * hot * .85                       # no lamps on his forehead
    for x, y in ((386, 451), (626, 447)): m = np.exp(-np.maximum(0, np.sqrt(((xx - x) / 52) ** 2 + ((yy - y) / 21) ** 2) - .75) ** 2 / .05)[..., None]; im = im * (1 - m) + C(104, 62, 60) * m                     # the eyes are real ones
    t = (xx - 508) / 126; top, low = 667 - 5 * t * t, 722 - 56 * t * t; m = ((np.abs(t) < 1) & (yy > top) & (yy < low)).astype(float); m = gaussian_filter(m, 1.5)[..., None]; im = im * (1 - m) + C(70, 20, 22) * m          # and so are the teeth
    return im
def pale(c, much=.45): g = grey(c)[:, None]; c = c * (1 - much) + g * much; return np.clip((c * [1.0, .985, .955]) ** 1.08 * .97, 0, 1)
def skin(p, n, S, size=.40, seed=0):                           # dead, waxy, veins
    w = np.abs(n) ** 4; w /= w.sum(1, keepdims=True); k = S.shape[0] / size; q = p + seed * .137; c = sum(w[:, i:i + 1] * tex3(S, q[:, a] * k, q[:, b] * k) for i, (a, b) in enumerate(((1, 2), (0, 2), (0, 1)))); return c
def tex3(im, u, v): return np.stack([map_coordinates(im[..., i], [v % im.shape[0], u % im.shape[1]], order=1, mode='grid-wrap') for i in range(3)], -1)
def paint_head(p, n, ctx):
    F, pics, S, IM, W = ctx['F']['head'], ctx['pics'], ctx['S'], ctx['IM'], ctx['W']; q = (p - head.O) / head.K; x, y, z = q.T; a = np.arctan2(x, -(y + .2)); deg = np.degrees(a); base = pale(skin(p, n, S, .30)) * [1.0, .965, .93]
    one = pale(tex(IM, *W(deg, z).T))
    # the second print: where would this spot be on the first one
    d2 = deg + 24 * 1.02; z2 = z - head.UP; two = pale(tex(IM, *W(d2, z2).T), .62) * [.99, .97, .94]
    eye3 = np.exp(-(((deg + 50) / 15) ** 2 + ((z - 1.9) / 2.6) ** 2)); nose2 = np.exp(-(((deg + 24) / 10) ** 2 + ((z + .6) / 2.1) ** 2)); m = ss((-deg - 36 + 1.2 * noise(p, .05, 3) * 4) / 7) * ss((z + 4.6) / 1.4); m = np.clip(np.maximum(m, np.maximum(ss(eye3 * 1.9 - .35), .75 * ss(nose2 * 1.8 - .4))), 0, 1)
    ghost = .34 * ss((-deg + 14) / 20) * ss((z + 4.) / 2) * ss((8 - z) / 1.5); c = mix(one, np.minimum(one, .35 * one + .65 * two), ghost); c = mix(c, two, m)
    side = ss((np.abs(deg) - 62) / 16); side = np.maximum(side, ss((-z - 11.6) / 1.6)); side = np.maximum(side, ss((z - 6.6) / 1.2)); c = mix(c, base * .5 + .5 * base.mean(0), side * .96); c = c * (.80 + .20 * (grey(base) / grey(base).mean())[:, None])
    # lips, and the corners where it goes on too long
    for g, lip in ((head.mouth, .62), (head.mouth2, .42)): zc, o = g(a); e = np.abs(z - zc) - o; on = (o > .03) & (y < 2) & ((a < -.6) if g is head.mouth2 else True); w = np.where(on, np.exp(-np.maximum(0, e - lip * .5) ** 2 / .05), 0) * (e < lip * 2); c = mix(c, c * [.80, .50, .50], w * .85); w = np.where(on, np.exp(-(np.maximum(0, e) / 1.1) ** 2), 0); c = mix(c, c * [.95, .84, .82], w * .8)
    # round the eyes: tired, for a very long time
    for e in head.EYES: s, d = head.eye(e); r = np.linalg.norm((q - s) * [1, .8, 1.15], axis=1); c = mix(c, c * [.80, .66, .68], np.exp(-((r - 1.6) / 1.0) ** 2) * .72)
    s = head.around(1, (3.0, -7.3, .1)); ln = np.exp(-((z - s[2] + .1 + .1 * (x - s[0]) ** 2) / .12) ** 2) * (np.abs(x - s[0]) < 1.3) * (y < -4); c = mix(c, c * [.45, .32, .32], ln * .8)
    # under the skin, where something was cut: red to black, the deeper the darker
    deep = -F_at(F.whole, F, p) / head.K; w = ss((deep - .42) / .35) * ((z < -1.2) & (z > -10.5)); gum = np.stack([np.interp(deep, [.4, 1., 2.2, 4], v) for v in ((.50, .34, .13, .03), (.20, .10, .035, .012), (.20, .105, .04, .015))], -1); c = mix(c, gum, w); w = ss((deep - .1) / .2) * ((z > -1.4) & (z < 3.4) & (y < -3)); c = mix(c, np.array([[.46, .17, .16]]), w * .85)
    c *= (1 + .10 * many(p, .03, 40))[:, None]; h = grey(c) * .9; return c, h, .0016 * (1 - ss((deep - .3) / .3))
def F_at(D, F, p): return map_coordinates(D, ((p - F.lo) / F.h).T, order=1, mode='nearest')
def paint_hair(p, n, ctx):
    q = (p - head.O) / head.K; x, y, z = q.T; u = x - 3.4; comb = y * .95 + z * .25 + np.where(u < 0, .35 * u, -.5 * u); w = .5 + .5 * np.sin(comb * 13 + 2.2 * noise(p, .05, 5) * 3); s = .5 + .5 * np.sin(comb * 41 + 3 * noise(p, .03, 6) * 3); c = mix(np.tile(C(26, 17, 13), (len(p), 1)), np.tile(C(78, 58, 46), (len(p), 1)), .45 * w * s + .18 * s); line = np.exp(-(u / .17) ** 2) * (z > 5) * (y < 5); c = mix(c, np.tile(C(150, 130, 118), (len(p), 1)), line * .75); return c, .5 * w + .5 * s, .0009
def paint_bare(p, n, ctx, name):
    c = pale(skin(p, n, ctx['S'], .34, len(name))) * [1.0, .965, .93]; h = grey(c) * .6
    # red where it bends, blue-grey at the far end, dirt under what is left of the nails
    for b in Bn.B:
        if b['n'].startswith({'long': 'Long', 'right': ('Right', 'Extra'), 'rib': 'Rib', 'collar': 'Collar'}[name]) and not b['n'].endswith('Upper'): r = .045 if 'Lower' in b['n'] or 'Middle' in b['n'] else .03; c = mix(c, c * [.97, .80, .79], .7 * np.exp(-(np.linalg.norm(p - b['a'], axis=1) / r) ** 2))
    for t, d, nn, r in body.NAILS:
        v = p - t; l = v @ d; up = -(v @ nn); near = np.linalg.norm(v, axis=1); tip = np.exp(-(near / (r * 4.5)) ** 2); c = mix(c, c * [.84, .74, .76], tip * .8); bk = nz(np.cross(d, nn)); s = v @ bk
        on = (near < r * 4) & (up > r * .25); a = np.sqrt((np.maximum(0, np.abs(l + r * .45) - r * .5) / (r * .85)) ** 2 + (s / (r * .80)) ** 2); w = np.where(on, ss((1.05 - a) / .14), 0); c = mix(c, np.tile(C(186, 168, 132), (len(p), 1)) * (1 - .25 * ss((l - r * .5) / (r * .4)))[:, None], w * .9); e = np.where(on, np.exp(-((a - 1.05) / .13) ** 2), 0); c = mix(c, np.tile(C(58, 38, 32), (len(p), 1)), e * .75); h = h + np.where(on, .5 * ss((1.0 - a) / .1), 0)
    dirt = ss((many(p, .06, 9) - .25) / .5); c = mix(c, c * [.72, .66, .58], dirt * .45); return c, h, .0011
def paint_shirt(p, n, ctx):
    I = ctx['shirt']; x, y, z = p.T; u, v = 520 + x * 1120, 26 + (2.275 - z) * 1116; front = tex(I, np.clip(u, 262, 772), np.clip(v, 8, 1000)); crop = I[430:820, 285:480]; k = 900; w = np.abs(n) ** 3; w /= w.sum(1, keepdims=True); t = w[:, :1] * mirror(crop, y * k + 40, -z * k) + w[:, 1:2] * mirror(crop, x * k, -z * k) + w[:, 2:] * mirror(crop, x * k, y * k)
    f = ss((-n[:, 1] - .12) / .35) * ss((.262 - np.abs(x)) / .03); c = mix(t, front, f); L = grey(c)
    c = c * C(236, 222, 176) * 1.02; sweat = np.exp(-((np.abs(x) - .235) ** 2 / .0055 + (z - 1.93) ** 2 / .018)) + .8 * np.exp(-((z - 2.235) / .035) ** 2); c = mix(c, c * [.84, .70, .42], np.clip(sweat, 0, 1) * .85)
    d = many(p, .22, 15); c = mix(c, c * [.66, .56, .42], ss((d - .12) / .55) * .8); e = many(p, .16, 25); ring = np.exp(-((e - .33) / .035) ** 2); c = mix(c, c * [.62, .48, .33], ring * .6); c = mix(c, c * [.52, .45, .36], ss((1.50 - z) / .14) * .55)
    for b in ('RibUpper', 'ExtraLower'): r = np.linalg.norm(p - Bn.P0[Bn.ID[b]], axis=1); c = mix(c, c * [.40, .30, .24], np.exp(-(np.maximum(0, r - .045) / .035) ** 2) * .85)                          # brown round where the others come out
    return c * .93, L + .15 * np.sin(x * 2600) * np.sin(z * 2600) * .2, .0042
def paint_trousers(p, n, ctx):
    x, y, z = p.T; w = np.sin(x * 1500 + z * 1500) * np.sin(x * 1500 - z * 1500); c = np.tile(C(70, 72, 78), (len(p), 1)) * (1 + .09 * w + .16 * many(p, .10, 31))[:, None]; d = ss((many(p, .12, 33) + .25 - z * .55) / .7); c = mix(c, np.tile(C(112, 104, 88), (len(p), 1)), d * .42); knee = np.exp(-((z - .70) ** 2 / .006 + (y + .11) ** 2 / .004)); c = mix(c, np.tile(C(118, 116, 112), (len(p), 1)), np.clip(knee, 0, 1) * .5); c = mix(c, c * .6, ss((many(p, .2, 36) - .35) / .3) * .6); return c, .3 * w + .5 * many(p, .03, 37), .0012
def paint_shoe(p, n, ctx):
    z = p[:, 2]; c = np.tile(C(70, 42, 26), (len(p), 1)) * (1 + .35 * many(p, .05, 51))[:, None]; c = mix(c, np.tile(C(128, 110, 88), (len(p), 1)), ss((many(p, .03, 53) - .2) / .5) * .35 + .25 * ss((.05 - z) / .03)); c = mix(c, np.tile(C(24, 18, 15), (len(p), 1)), ss((.026 - z) / .004)); return c, many(p, .012, 55), .0006
def paint_tie(p, n, ctx):
    x, z = p[:, 0], p[:, 2]; s = np.sin((x * .8 + z) * 210); c = mix(np.tile(C(24, 25, 33), (len(p), 1)), np.tile(C(84, 30, 34), (len(p), 1)), ss((s - .62) / .2)); c = c * (1 + .2 * many(p, .05, 61))[:, None]; c = mix(c, np.tile(C(86, 78, 64), (len(p), 1)), ss((many(p, .09, 63) - .2) / .5) * .35); return c, .4 * np.sin((x - z) * 2400), .0005
def paint_belt(p, n, ctx): b = ((np.abs(p[:, 0] - .004) < .03) & (p[:, 1] < -.126)).astype(float); c = mix(np.tile(C(36, 26, 20), (len(p), 1)), np.tile(C(150, 138, 108), (len(p), 1)), b); return c * (1 + .25 * many(p, .03, 71))[:, None], many(p, .01, 72), .0004
def bake(pc, size):                                           # which spot of the picture lies where: piece by piece, triangle by triangle
    uv = pc['uv'] * size; uv = np.stack([uv[..., 0], size - uv[..., 1]], -1); T, B, px = [], [], []
    for t in range(len(uv)):
        a, b, c = uv[t]; lo = np.maximum(0, np.floor(uv[t].min(0) - 1).astype(int)); hi = np.minimum(size - 1, np.ceil(uv[t].max(0) + 1).astype(int)); d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9 or (hi < lo).any(): continue
        X, Y = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1)); X, Y = X.ravel(), Y.ravel(); u = ((X + .5 - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y + .5 - a[1])) / d; v = ((b[0] - a[0]) * (Y + .5 - a[1]) - (X + .5 - a[0]) * (b[1] - a[1])) / d; g = .6 / max(1, np.sqrt(abs(d))); k = (u > -g) & (v > -g) & (u + v < 1 + g); T.append(np.full(k.sum(), t)); B.append(np.stack([1 - u - v, u, v], -1)[k]); px.append(Y[k] * size + X[k])
    return np.concatenate(T), np.concatenate(B), np.concatenate(px)
def normals(pc):
    v, f = pc['v'], pc['f']; fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); n = np.zeros_like(v)
    for k in range(3): np.add.at(n, f[:, k], fn)
    pc['n'] = n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-20); u = pc['uv']; e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]; d1, d2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]; r = np.where(np.abs(r) < 1e-12, 1e-12, r)[:, None]; pc['tan'] = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / r; pc['bit'] = (e2 * d1[:, :1] - e1 * d2[:, :1]) / r
def grad(F, p, h): return np.stack([F.at(p + e) - F.at(p - e) for e in np.eye(3) * h], -1)
def all(F, out, pics, OUT, size, say):
    ss_ = 2; big = size * ss_; S = load(pics + '/skin.png'); g = grey(S); S = S * (1 + .55 * np.clip(.74 - g, 0, .6) / np.maximum(g, .1))[..., None]; S = .30 * gaussian_filter(S, (1, 1, 0)) + .70 * S; ctx = dict(F=F, pics=pics, S=S, IM=photo(pics), W=warp(), shirt=load(pics + '/shirt.png'))
    do = dict(head=paint_head, hair=paint_hair, shirt=paint_shirt, tail=paint_shirt, trousers=paint_trousers, belt=paint_belt, shoeL=paint_shoe, shoeR=paint_shoe, tie=paint_tie)
    col = [np.zeros((big * big, 3)) for _ in (0, 1)]; nrm = [np.tile([.5, .5, 1.], (big * big, 1)) for _ in (0, 1)]; rough = [np.full(big * big, .7) for _ in (0, 1)]; hit = [np.zeros(big * big, bool) for _ in (0, 1)]
    for name, pc in out.items():
        normals(pc); t, b, px = bake(pc, big); f = pc['f'][t]; p = (pc['v'][f] * b[..., None]).sum(1); n = (pc['n'][f] * b[..., None]).sum(1); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12; k = pc['pic']; r = np.full(len(p), .75)
        if name in F:
            G = F[name]; q = p.copy()
            for _ in range(2): g = grad(G, q, G.h); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; q = q - g * np.clip(G.at(q), -.006, .006)[:, None]
            g = grad(G, q, G.h * .8); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; g = np.where(((g * n).sum(1) > .25)[:, None], g, n); c, h, deep = (do[name](q, g, ctx) if name in do else paint_bare(q, g, ctx, name))
            ao = np.ones(len(p))
            for d, wg in ((.008, .8), (.02, .9), (.05, .8)): m = np.full(len(p), d); [np.minimum(m, O.at(q + g * d) + (9. * ((q + g * d < O.lo) | (q + g * d > O.lo + O.h * (O.n - 1))).any(1)), out=m) for O in F.values()]; ao *= 1 - wg * .45 * (1 - np.clip(m / d, 0, 1))
            c = c * np.stack([ao ** .85, ao, ao], -1); r = dict(head=.52, hair=.34, belt=.5, shoeL=.42, shoeR=.42, tie=.55).get(name, .62 if k == 0 else .92) + 0 * ao
            if name == 'head': wet = F_at(G.whole, G, q) < -.004; r = np.where(wet, .22, r)
            # bumps out of the picture itself
            H = np.zeros(big * big); H[px] = h; Hm = np.zeros(big * big, bool); Hm[px] = True; H2 = H.reshape(big, big); Hm = Hm.reshape(big, big); gx = np.zeros_like(H2); gy = np.zeros_like(H2); gx[:, 1:-1] = (H2[:, 2:] - H2[:, :-2]) * (Hm[:, 2:] & Hm[:, :-2]); gy[1:-1] = (H2[2:] - H2[:-2]) * (Hm[2:] & Hm[:-2]); sc = np.linalg.norm(pc['tan'][t], axis=1) / big     # metres in one dot
            bx, by = gx.ravel()[px] / 2 * deep / np.maximum(sc, 1e-6), gy.ravel()[px] / 2 * deep / np.maximum(sc, 1e-6)
        elif name == 'teeth':
            i = (pc['info'][f] * b[..., None]).sum(1); z = i[:, 1]; c = mix(np.tile(C(206, 186, 132), (len(p), 1)), np.tile(C(108, 70, 40), (len(p), 1)), ss((.15 - z) / 1.1)) * (1 + .22 * many(p, .012, 81))[:, None]; c *= np.where(i[:, 0] > 1.3, .42, 1.)[:, None]; c = mix(c, np.tile(C(60, 34, 22), (len(p), 1)), ss((many(p, .02, 83) - .35) / .3) * .6); g = n; r[:] = .3; bx = by = np.zeros(len(p))
        else:
            i = np.round(pc['info'][f[:, 0]]).astype(int); c = np.zeros((len(p), 3))
            for j, e in enumerate(head.EYES):
                s, d = head.eye(e); m = i == j; v = p[m] - head.P(*s); v /= np.linalg.norm(v, axis=1, keepdims=True); an = np.degrees(np.arccos(np.clip(v @ d, -1, 1))); side = nz(np.cross(d, V(0, 0, 1))); th = np.arctan2(v[:, 2], v @ side); iris = 27.; rays = .5 + .5 * np.sin(th * 23 + 3 * np.sin(th * 7)) * np.cos(an)
                w = np.tile(C(214, 200, 182), (m.sum(), 1)); vein = ss((1 - np.abs(np.sin(th * 9 + 1.5 * np.sin(an * .23 + j) + .06 * an)) * 9)) * ss((an - 30) / 14); w = mix(w, np.tile(C(168, 40, 34), (m.sum(), 1)), vein * .75); w = mix(w, np.tile(C(176, 92, 74), (m.sum(), 1)), ss((an - 42) / 26) * .7); ir = mix(np.tile(C(92, 104, 92), (m.sum(), 1)), np.tile(C(48, 54, 46), (m.sum(), 1)), rays * .8); ir = mix(ir, np.tile(C(20, 20, 18), (m.sum(), 1)), ss((an - iris + 6) / 5)); w = mix(w, ir, ss((iris - an) / 2 + .5)); pup = (9.5, 9.5, 5.)[j]; w = mix(w, np.tile(C(5, 5, 5), (m.sum(), 1)), ss((pup - an) / 1.5 + .5)); glint = np.exp(-(((an - 9) / 3.2) ** 2 + ((np.angle(np.exp(1j * (th - 2.1)))) / .5) ** 2)); w = mix(w, np.ones((m.sum(), 3)), glint * .8); c[m] = w
            g = n; r[:] = .12; bx = by = np.zeros(len(p))
        # into the surface's own directions
        N = n; Tn = pc['tan'][t]; Tn = Tn - N * (Tn * N).sum(1, keepdims=True); Tn /= np.linalg.norm(Tn, axis=1, keepdims=True) + 1e-12; Bt = np.cross(N, Tn); flip = np.sign((Bt * pc['bit'][t]).sum(1)); flip[flip == 0] = 1; Bt *= flip[:, None]; nt = np.stack([(g * Tn).sum(1) - bx, (g * Bt).sum(1) + by, np.maximum(.15, (g * N).sum(1))], -1); nt /= np.linalg.norm(nt, axis=1, keepdims=True)
        col[k][px] = np.clip(c, 0, 1); nrm[k][px] = nt * .5 + .5; rough[k][px] = r; hit[k][px] = True; say('painted', name, len(px))
    for k, nm in ((0, 'flesh'), (1, 'dress')):
        ix = distance_transform_edt(~hit[k].reshape(big, big), return_distances=False, return_indices=True); fill = lambda a: a.reshape(big, big, -1)[ix[0], ix[1]]; dn = lambda a: a.reshape(size, ss_, size, ss_, -1).mean((1, 3))
        Image.fromarray((np.clip(dn(fill(col[k])), 0, 1) * 255 + .5).astype(np.uint8)).save(OUT + f'/{nm}.png'); q = dn(fill(nrm[k])) * 2 - 1; q /= np.linalg.norm(q, axis=-1, keepdims=True); Image.fromarray(((q * .5 + .5) * 255 + .5).astype(np.uint8)).save(OUT + f'/{nm}_n.png'); Image.fromarray((np.clip(dn(fill(rough[k]))[..., 0], 0, 1) * 255 + .5).astype(np.uint8)).save(OUT + f'/{nm}_r.png')
