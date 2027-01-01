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
def pale(c, much=.45): g = grey(c)[:, None]; c = c * (1 - much) + g * much; return np.clip((c * [1.0, .985, .955]) ** 1.08 * .97, 0, 1)
def skin(p, n, S, size=.40, seed=0):                           # dead, waxy, veins
    w = np.abs(n) ** 4; w /= w.sum(1, keepdims=True); k = S.shape[0] / size; q = p + seed * .137; c = sum(w[:, i:i + 1] * tex3(S, q[:, a] * k, q[:, b] * k) for i, (a, b) in enumerate(((1, 2), (0, 2), (0, 1)))); return c
def tex3(im, u, v): return np.stack([map_coordinates(im[..., i], [v % im.shape[0], u % im.shape[1]], order=1, mode='grid-wrap') for i in range(3)], -1)
def paint_head(p, n, ctx):
    F, S = ctx['F']['head'], ctx['S']; q = (p - head.O) / head.K; x, y, z = q.T; wd = head.wide(z); side = np.abs(x) / wd
    photo = lambda u, v: np.stack([head.at(head.PIC[..., i], u, v) for i in range(3)], -1)
    base = pale(skin(p, n, S, .30)); base = base / base.mean(0); edge = np.stack([head.at(EDGE_[..., i], np.sign(x) * np.minimum(np.abs(x), wd * .80), np.clip(z, head.CHIN + 1.6, 5)) for i in range(3)], -1)
    c = photo(x, z); far = np.maximum(ss((side - .74) / .2), np.maximum(ss((head.CHIN + .9 - z) / .8), ss((y + 2.5) / 2.))); c = mix(c, edge * (.55 + .45 * base), far); c = pale(c, .30) * [.97, .965, .93]
    # hair: the photo's own where it can be seen, and strands like that everywhere else
    hx = head.hairy(x, y, z); u = x - 4.6; comb = y * .95 + z * .3 + np.where(u < 0, .35 * u, -.5 * u); w = .5 + .5 * np.sin(comb * 11 + 2.2 * noise(p, .05, 5) * 3); s = .5 + .5 * np.sin(comb * 37 + 3 * noise(p, .03, 6) * 3); hair = mix(np.tile(C(9, 8, 8), (len(p), 1)), np.tile(C(36, 32, 30), (len(p), 1)), .5 * w * s + .18 * s)
    back = np.maximum(ss((y + 4.5) / 1.5), ss((z - 9.2) / 1.0)); c = mix(c, hair, hx * back); line = np.exp(-(u / .16) ** 2) * (z > 6.2) * (y < 5) * (y > -6.5); c = mix(c, np.tile(C(120, 108, 98), (len(p), 1)), line * .7)
    # tired, for a very long time
    for i in range(4): e = head.at(SOCKET[i], x, z) ; on = (y < -2) * (np.hypot(x - head.IRIS[i][0], z - head.IRIS[i][1]) < 3.4); c = mix(c, c * [.66, .55, .58], np.exp(-(np.maximum(0, e - .12) / .62) ** 2) * .62 * on)
    c = mix(c, c * [.72, .70, .78], np.exp(-np.minimum(np.maximum(0, head.at(LIPS_[0], x, z)), np.maximum(0, head.at(LIPS_[1], x, z))) ** 2 / .05) * (y < -1) * .6)                     # lips with no blood in them
    # where something was cut: behind the lids, and inside the lower mouth
    deep = -F_at(F.whole, F, p) / head.K; hole = np.min([head.at(head.EDGE[i], x, z) for i in range(4)], 0); eyes = ss((.10 - hole) / .08) * ss((deep - .08) / .12) * (y < -1); c = mix(c, np.tile([[.30, .13, .12]], (len(p), 1)), eyes * .9)
    gum = np.stack([np.interp(deep, [.2, .8, 2., 4], v) for v in ((.34, .22, .09, .02), (.13, .07, .028, .010), (.13, .07, .03, .012))], -1); upper = ss((.25 - head.at(head.GAP[0], x, z)) / .1) * (y < -2); upper = upper * (z > -11.2); inside = ss((deep - .22) / .25) * (z < -8) * (z > -17) * (1 - upper); c = mix(c, gum, inside); c = mix(c, c * [.86, .80, .68], upper * ss((deep - .15) / .1)); ctx['printed'] = upper
    c *= (1 + .07 * many(p, .03, 40))[:, None]; L = grey(photo(x, z)); h = np.where(far < .5, L - head.at(SMOOTH, x, z), .25 * (grey(base) - 1)) * 2.2; h = h * (1 - hx * back) + hx * back * .35 * s; return c, h, .0013 * (1 - ss((deep - .3) / .3))
EDGE_ = np.stack([gaussian_filter(head.PIC[..., i], 14) for i in range(3)], -1); SMOOTH = gaussian_filter(grey(head.PIC.astype(float)), 5); SOCKET = head.EDGE; LIPS_ = [head.sd(l) for l in head.LIPO]
def F_at(D, F, p): return map_coordinates(D, ((p - F.lo) / F.h).T, order=1, mode='nearest')
def paint_bare(p, n, ctx, name):
    c = pale(skin(p, n, ctx['S'], .34, len(name)), .62) * [.74, .715, .675]; h = grey(c) * .6
    # red where it bends, blue-grey at the far end, dirt under what is left of the nails
    for b in Bn.B:
        if b['n'].startswith({'long': 'Long', 'right': ('Right', 'Extra'), 'rib': 'Rib', 'collar': 'Collar'}[name]) and not b['n'].endswith('Upper'): r = .045 if 'Lower' in b['n'] or 'Middle' in b['n'] else .03; c = mix(c, c * [.82, .74, .74], .6 * np.exp(-(np.linalg.norm(p - b['a'], axis=1) / r) ** 2))
    for t, d, nn, r in body.NAILS:
        v = p - t; l = v @ d; up = -(v @ nn); near = np.linalg.norm(v, axis=1); tip = np.exp(-(near / (r * 4.5)) ** 2); c = mix(c, c * [.50, .46, .47], tip * .9); bk = nz(np.cross(d, nn)); s = v @ bk
        on = (near < r * 4) & (up > r * .25); a = np.sqrt((np.maximum(0, np.abs(l + r * .45) - r * .5) / (r * .85)) ** 2 + (s / (r * .80)) ** 2); w = np.where(on, ss((1.05 - a) / .14), 0); c = mix(c, np.tile(C(120, 104, 78), (len(p), 1)) * (1 - .25 * ss((l - r * .5) / (r * .4)))[:, None], w * .9); e = np.where(on, np.exp(-((a - 1.05) / .13) ** 2), 0); c = mix(c, np.tile(C(58, 38, 32), (len(p), 1)), e * .75); h = h + np.where(on, .5 * ss((1.0 - a) / .1), 0)
    dirt = ss((many(p, .06, 9) - .25) / .5); c = mix(c, c * [.72, .66, .58], dirt * .45); return c, h, .0011
def cloth(p, seed=0):                                         # a brown-black office suit nobody has taken off for forty years
    x, y, z = p.T; w = np.sin(x * 1500 + z * 1500) * np.sin(x * 1500 - z * 1500); stripe = np.exp(-((((x + .3 * y) * 42) % 1 - .5) / .06) ** 2); c = np.tile(C(44, 40, 37), (len(p), 1)) * (1 + .10 * w + .25 * many(p, .16, 31 + seed))[:, None]; c = mix(c, c * 1.55, stripe * .45)
    d = ss((many(p, .24, 33 + seed) - .05) / .7); c = mix(c, np.tile(C(96, 88, 74), (len(p), 1)), d * .38); return c, .3 * w + .5 * many(p, .03, 37 + seed), d
def paint_shirt(p, n, ctx):                                   # the jacket, and what you see of the shirt
    I = ctx['shirt']; x, y, z = p.T; u, v = 520 + x * 1120, 26 + (2.275 - z) * 1116; white = tex(I, np.clip(u, 262, 772), np.clip(v, 8, 1000)); L = grey(white); white = (white * .5 + L[:, None] * .5) * C(160, 153, 134); c, h, d = cloth(p)
    c = mix(c, np.tile(C(112, 104, 88), (len(p), 1)), ss((n[:, 2] - .35) / .5) * .35)                                          # dust, where it can lie
    V_ = .016 + .088 * np.clip((z - 1.70) / .46, 0, 1) ** .85; front = (y < -.02) | (z > 2.20); e = np.abs(x) - V_; gap = ss(-e / .004 + .5) * front * (z > 1.695); neck = ss((z - 2.185) / .008) * (np.hypot(x, y - .01) < .125); gap = np.maximum(gap, neck)
    lap = V_ + .075 * np.sin(np.pi * np.clip((z - 1.69) / .52, 0, 1)) ** .7; edge = np.exp(-((np.abs(x) - lap) / .005) ** 2) * front * (z > 1.72) * (z < 2.17) * (y < -.04); c = mix(c, c * .35, edge * .9); inl = (np.abs(x) < lap) & front & (z > 1.72) & (z < 2.17); c = np.where(inl[:, None] & (gap < .5)[:, None], c * 1.16, c)
    seam = np.exp(-((x - .012) / .0035) ** 2) * (z < 1.70) * (y < -.05); c = mix(c, c * .3, seam); sh = np.exp(-(np.maximum(0, e) / .012) ** 2) * front * (z > 1.68) * (z < 2.19); c = mix(c, c * .55, sh * .7)
    for bz in (1.655, 1.52): r = np.hypot(x - .030, z - bz); c = mix(c, np.tile(C(20, 17, 15), (len(p), 1)) * (1 + .8 * ss((r - .008) / .003))[:, None], ss((.0125 - r) / .002) * (y < -.05))
    for s in (-1, 1): q = np.exp(-((z - 1.34 - .02 * s * x) / .004) ** 2) * (np.abs(np.abs(x) - .115) < .062) * (y < -.05); c = mix(c, c * .35, q)
    white = mix(white, white * [.55, .48, .38], np.clip(ss((many(p, .09, 15) - .0) / .6) * .7 + np.exp(-((z - 2.235) / .03) ** 2) * .6, 0, 1)); c = mix(c, white, gap); h = np.where(gap > .5, L, h * .5 + .8 * inl * (gap < .5))
    for b in ('RibUpper', 'ExtraLower'): r = np.linalg.norm(p - Bn.P0[Bn.ID[b]], axis=1); c = mix(c, c * [.34, .26, .22], np.exp(-(np.maximum(0, r - .045) / .05) ** 2) * .85)
    return c, h, .0022
def paint_trousers(p, n, ctx):
    c, h, d = cloth(p, 3); z = p[:, 2]; c = mix(c, np.tile(C(104, 96, 80), (len(p), 1)), ss((.34 - z + .1 * many(p, .1, 41)) / .3) * .5); knee = np.exp(-((z - .70) ** 2 / .006 + (p[:, 1] + .11) ** 2 / .004)); return mix(c, np.tile(C(92, 86, 76), (len(p), 1)), np.clip(knee, 0, 1) * .4), h, .0012
def paint_shoe(p, n, ctx):
    z = p[:, 2]; c = np.tile(C(34, 28, 25), (len(p), 1)) * (1 + .35 * many(p, .05, 51))[:, None]; c = mix(c, np.tile(C(128, 110, 88), (len(p), 1)), ss((many(p, .03, 53) - .2) / .5) * .35 + .25 * ss((.05 - z) / .03)); c = mix(c, np.tile(C(24, 18, 15), (len(p), 1)), ss((.026 - z) / .004)); return c, many(p, .012, 55), .0006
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
    ss_ = 2; big = size * ss_; S = load(pics + '/skin.png'); g = grey(S); S = S * (1 + .55 * np.clip(.74 - g, 0, .6) / np.maximum(g, .1))[..., None]; S = .30 * gaussian_filter(S, (1, 1, 0)) + .70 * S; ctx = dict(F=F, pics=pics, S=S, shirt=load(pics + '/shirt.png')); badge = load(pics + '/staff.png')
    do = dict(head=paint_head, shirt=paint_shirt, tail=paint_shirt, trousers=paint_trousers, belt=paint_belt, shoeL=paint_shoe, shoeR=paint_shoe, tie=paint_tie)
    col = [np.zeros((big * big, 3)) for _ in range(3)]; nrm = [np.tile([.5, .5, 1.], (big * big, 1)) for _ in range(3)]; rough = [np.full(big * big, .7) for _ in range(3)]; hit = [np.zeros(big * big, bool) for _ in range(3)]
    for name, pc in out.items():
        normals(pc); t, b, px = bake(pc, big); f = pc['f'][t]; p = (pc['v'][f] * b[..., None]).sum(1); n = (pc['n'][f] * b[..., None]).sum(1); n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12; k = pc['pic']; r = np.full(len(p), .75)
        if name in F:
            G = F[name]; q = p.copy()
            for _ in range(2): g = grad(G, q, G.h); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; q = q - g * np.clip(G.at(q), -.006, .006)[:, None]
            g = grad(G, q, G.h * .8); g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-9; g = np.where(((g * n).sum(1) > .25)[:, None], g, n); c, h, deep = (do[name](q, g, ctx) if name in do else paint_bare(q, g, ctx, name))
            ao = np.ones(len(p))
            for d, wg in ((.008, .8), (.02, .9), (.05, .8)): m = np.full(len(p), d); [np.minimum(m, O.at(q + g * d) + (9. * ((q + g * d < O.lo) | (q + g * d > O.lo + O.h * (O.n - 1))).any(1)), out=m) for O in F.values()]; ao *= 1 - wg * .45 * (1 - np.clip(m / d, 0, 1))
            if name == 'head': ao = ao + (1 - ao) * .75 * ctx['printed']                                                # (the printed smile stays as light as it is on the photo)
            c = c * np.stack([ao ** .85, ao, ao], -1); r = dict(head=.62, belt=.5, shoeL=.42, shoeR=.42, tie=.55).get(name, .62 if k == 2 else .92) + 0 * ao
            if name == 'head': q3 = (q - head.O) / head.K; wet = F_at(G.whole, G, q) < -.004; r = np.where(wet, .22, np.where(head.hairy(*q3.T) > .5, .38, r))
            # bumps out of the picture itself
            H = np.zeros(big * big); H[px] = h; Hm = np.zeros(big * big, bool); Hm[px] = True; H2 = H.reshape(big, big); Hm = Hm.reshape(big, big); gx = np.zeros_like(H2); gy = np.zeros_like(H2); gx[:, 1:-1] = (H2[:, 2:] - H2[:, :-2]) * (Hm[:, 2:] & Hm[:, :-2]); gy[1:-1] = (H2[2:] - H2[:-2]) * (Hm[2:] & Hm[:-2]); sc = np.linalg.norm(pc['tan'][t], axis=1) / big     # metres in one dot
            bx, by = gx.ravel()[px] / 2 * deep / np.maximum(sc, 1e-6), gy.ravel()[px] / 2 * deep / np.maximum(sc, 1e-6)
        elif name == 'teeth':
            i = (pc['info'][f] * b[..., None]).sum(1); z, u, which = i[:, 1], i[:, 2], np.round(pc['info'][f[:, 0], 3]).astype(int); c = np.zeros((len(p), 3)); low = i[:, 0] > 5
            for j in range(which.max() + 1):                     # the photo's own tooth on each of them
                m = which == j; lo_ = low[m].any(); row = head.DOWN if lo_ else head.UP; k0 = j - len(head.UP) if lo_ and j < len(head.UP) + len(head.DOWN) else j; x0, x1, t0, b0 = row[k0 if k0 < len(row) else 2 + (j * 5) % 7]; mid, half = (x0 + x1) / 2, (x1 - x0) / 2; zz = np.clip((1 - z[m]) / 2, 0, 1) * 1.3; q = np.clip(zz, .06, .86); import face
                c[m] = tex(badge, (mid + u[m] * half * .82) / 4 + face.TEETH[0], ((t0 + q * (b0 - t0)) if lo_ else (b0 - q * (b0 - t0))) / 4 + face.TEETH[1])
            c = pale(c, .35) * C(240, 232, 212) * 1.0; root = ss((-.25 - z) / .6); c = mix(c, c * [.72, .52, .40], root * .8); c = mix(c, c * [.80, .68, .50], ss((many(p, .012, 83) - .1) / .5) * .55); back = (i[:, 0] % 10) > .9; c[back] *= .45; g = n; r[:] = .26; bx = by = np.zeros(len(p))
        else:
            i = np.round(pc['info'][f[:, 0]]).astype(int); c = np.zeros((len(p), 3))
            for j, e in enumerate(head.EYES):
                s, d = head.eye(e); m = i == j; v = p[m] - head.P(*s); v /= np.linalg.norm(v, axis=1, keepdims=True); an = np.degrees(np.arccos(np.clip(v @ d, -1, 1))); side = nz(np.cross(d, V(0, 0, 1))); th = np.arctan2(v[:, 2], v @ side); iris = 23.; rays = .5 + .5 * np.sin(th * 23 + 3 * np.sin(th * 7)) * np.cos(an)
                K_ = lambda *q: np.tile(C(*q), (m.sum(), 1)); w = K_(196, 190, 176); vein = ss((1 - np.abs(np.sin(th * 9 + 1.5 * np.sin(an * .23 + j) + .06 * an)) * 9)) * ss((an - 34) / 16); w = mix(w, K_(150, 60, 54), vein * .5); w = mix(w, K_(150, 104, 94), ss((an - 40) / 28) * .55); w = mix(w, w * .80, ss((v[:, 2] - .25) / .3) * .8)
                ir = mix(K_(128, 136, 138), K_(76, 84, 88), rays * .8); ir = mix(ir, K_(16, 15, 15), ss((an - iris + 7) / 6)); w = mix(w, ir, ss((iris - an) / 2.4 + .5)); w = mix(w, K_(4, 4, 5), ss(((4.2, 3.6, 5.0, 4.2)[j] - an) / 1.4 + .5)); glint = np.exp(-(((an - 8) / 3.) ** 2 + ((np.angle(np.exp(1j * (th - 1.9)))) / .4) ** 2)); w = mix(w, K_(235, 238, 240), glint * .7); c[m] = w
            g = n; r[:] = .12; bx = by = np.zeros(len(p))
        # into the surface's own directions
        N = n; Tn = pc['tan'][t]; Tn = Tn - N * (Tn * N).sum(1, keepdims=True); Tn /= np.linalg.norm(Tn, axis=1, keepdims=True) + 1e-12; Bt = np.cross(N, Tn); flip = np.sign((Bt * pc['bit'][t]).sum(1)); flip[flip == 0] = 1; Bt *= flip[:, None]; nt = np.stack([(g * Tn).sum(1) - bx, (g * Bt).sum(1) + by, np.maximum(.15, (g * N).sum(1))], -1); nt /= np.linalg.norm(nt, axis=1, keepdims=True)
        col[k][px] = np.clip(c, 0, 1); nrm[k][px] = nt * .5 + .5; rough[k][px] = r; hit[k][px] = True; say('painted', name, len(px))
    for k, nm in ((0, 'face'), (1, 'dress'), (2, 'flesh')):
        ix = distance_transform_edt(~hit[k].reshape(big, big), return_distances=False, return_indices=True); fill = lambda a: a.reshape(big, big, -1)[ix[0], ix[1]]; dn = lambda a: a.reshape(size, ss_, size, ss_, -1).mean((1, 3))
        Image.fromarray((np.clip(dn(fill(col[k])), 0, 1) * 255 + .5).astype(np.uint8)).save(OUT + f'/{nm}.png'); q = dn(fill(nrm[k])) * 2 - 1; q /= np.linalg.norm(q, axis=-1, keepdims=True); Image.fromarray(((q * .5 + .5) * 255 + .5).astype(np.uint8)).save(OUT + f'/{nm}_n.png'); Image.fromarray((np.clip(dn(fill(rough[k]))[..., 0], 0, 1) * 255 + .5).astype(np.uint8)).save(OUT + f'/{nm}_r.png')
