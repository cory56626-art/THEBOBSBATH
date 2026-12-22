"""The wardrobe: clothes as volumes over the body, with folds where cloth folds, and hats for the head grid."""
import numpy as np, os, sys
sys.path[:0] = [__import__('os').path.dirname(__import__('os').path.abspath(__file__))]
from field import *; from rig import V, SOLE; import kit as K, head as H; from kit import R, ss; from factory import noise, fbm, hexc
from scipy.ndimage import gaussian_filter, minimum_filter1d
ridge = lambda u: (.5 + .5 * np.cos(2 * np.pi * u)) ** 1.7
def folds(p):
    """how far cloth stands off at p: drape, elbow and knee creases, stacking at the cuffs, pulls from armpit and crotch"""
    x, y, z = p.T; ax = np.abs(x); c = K.joints(ax, y, z); q = p + np.where(x > 0, 0., 31.7)[:, None]; w1, w2 = noise(q, .38, 1), noise(q, .62, 2); g = lambda a, b: np.exp(-(a / b) ** 2)
    arm = np.where(y < .40, ax > K.armx(y), c['S'] > 0) * 1.; leg = (1 - arm) * (y < -1.0); tor = 1 - arm
    o = .018 * fbm(q * [1, .5, 1], .5, 3, 4); o += arm * .022 * g(c['E'], .30) * ridge(c['E'] / .125 + .9 * w1 + z) * (.75 + .5 * w2); o += arm * .017 * g(c['W'] + .16, .15) * ridge(c['W'] / .10 + .8 * w1)
    o += leg * .024 * g(c['K'] + .02, .34) * ridge(c['K'] / .165 + w1 + .6 * z) * (.75 + .5 * w2); o += leg * .024 * g(y + 3.14, .20) * ridge(y / .118 + .8 * w1); o += tor * .017 * g(y + .36, .26) * ridge(y / .145 + .9 * w2 + .6 * ax)
    r, th = np.hypot(ax - .74, y - .52), np.arctan2(y - .52, ax - .74); o += .017 * g(r, .42) * ridge(th * 1.15 + .5 * w1) * ss(0, .12, r); r, th = np.hypot(x, y + 1.2), np.arctan2(y + 1.2, x); return o + tor * .018 * g(r, .42) * ridge(th * 1.3 + .5 * w1) * ss(.02, .14, r)
class Fit:
    def __init__(s, k, path='w/fit.npz'):
        s.k, s.g, s.M, s.c = k, k.g, k.M, k.c; g = s.g; s.far = k.far; s.A = np.where(g.y < .40, s.M.x > K.armx(g.y), s.c['S'] > 0)
        if not os.path.exists(path):
            soft = (gaussian_filter(k.S, 2.4) - .010).astype(np.float32); band = np.abs(soft) < .28; f = np.zeros(g.n, np.float32); f[band] = folds(g.pts(band)); np.savez(path, soft=soft, fold=f)
        d = np.load(path); s.S, s.fold = d['soft'], d['fold']; s.q = np.sqrt((g.x / 1.06) ** 2 + (g.z - .035) ** 2)
    def tube(s, line, y0, y1, ease, end=0., n=96, xlim=(0., 9.), reach=.66, arm=False, sag=0.):
        """cloth that hangs: round a limb (its centre line = [(y, x, z), ...]) it runs straight between the places where the body pushes it out"""
        g = s.g; line = np.array(line, float); line = line[np.argsort(line[:, 0])]; cx, cz = (lambda y: np.interp(y, line[:, 0], line[:, 1])), (lambda y: np.interp(y, line[:, 0], line[:, 2]))
        ys = np.arange(y1, y0 + .02, .02); th = np.arange(n) * 2 * np.pi / n; rr = np.arange(0, reach, .012); Y, T, Q = np.meshgrid(ys, th, rr, indexing='ij'); px, pz = cx(Y) + Q * np.cos(T), cz(Y) + Q * np.sin(T); B = np.where(s.A == arm, s.S, 9).astype(np.float32)
        out = (g.sample(B, np.stack([px, Y, pz], -1).reshape(-1, 3)).reshape(Y.shape) > 0) | (px < xlim[0]) | (px > xlim[1]); out[:, :, -1] = True; r = rr[out.argmax(2)] + ease; r[0] = np.maximum(r[0], end)
        for j in range(n):                                # the tightest line that never bends inwards
            hull = []
            for i in range(len(ys)):
                while len(hull) > 1 and (r[hull[-1], j] - r[hull[-2], j]) * (i - hull[-2]) <= (r[i, j] - r[hull[-2], j]) * (hull[-1] - hull[-2]): hull.pop()
                hull.append(i)
            r[:, j] = np.interp(np.arange(len(ys)), hull, r[hull, j])
        lim = np.minimum(np.where(np.cos(th) > .02, (xlim[1] - cx(ys)[:, None]) / np.maximum(np.cos(th), .02), 9), np.where(np.cos(th) < -.02, (cx(ys)[:, None] - xlim[0]) / np.maximum(-np.cos(th), .02), 9)); r = np.minimum(r, np.maximum(lim, .05))
        r = gaussian_filter(r, (2.5, 1.2), mode=('nearest', 'wrap')); x, z = s.M.x - cx(g.y), g.z - cz(g.y); u = np.broadcast_to((g.y - y1) / .02, g.n); v = np.mod(np.arctan2(z, x), 2 * np.pi) / (2 * np.pi) * n; ok = (u > -4) & (u < len(ys) + 3); d = np.full(g.n, 9., np.float32); rp = np.concatenate([r, r[:, :1]], 1)
        from scipy.ndimage import map_coordinates as mc; d[ok] = (np.broadcast_to(np.sqrt(x * x + z * z), g.n)[ok] - mc(rp, [np.clip(u[ok], 0, len(ys) - 1), v[ok]], order=1)) * .95; d[ok] += .16 * ss(y0 - .16, y0 + .04, np.broadcast_to(g.y, g.n)[ok]); return np.where(s.A == arm, d, 9)
    LEG = [(-.6, .33, .03), (-1.2, .345, .03), (-2.15, .36, .02), (-3.05, .365, .10), (-3.6, .365, .08)]
    ARM = [(1.1, .84, .04), (.6, .93, .05), (.16, 1.045, .06), (-.70, 1.10, .0), (-1.2, 1.12, -.03)]
    def trim(s, F, *cuts, k=.014):
        for c in cuts: F = smax(F, np.asarray(c, np.float32), k)
        return F
    def lip(s, d, w=.028, h=.010): return h * np.exp(-((np.asarray(d) + w) / (w * .6)) ** 2)      # a hem: a raised edge just inside a cut
    def top(s, t=.045, hem=-.80, sleeve=.62, wrist=None, neck=.300, vee=None, fold=1., puff=0, skirt=0, loose=None, arm=None, high=1.235):
        """a shirt or jacket. sleeve: how far past the elbow it goes (None = no sleeves); wrist: or how far past the wrist"""
        g, A, c = s.g, s.A, s.c; e = np.where(A, (c['W'] - wrist) if wrist is not None else (c['E'] - sleeve if sleeve is not None else 1), -9); h = np.where(A, -9, hem - g.y); t0 = t; t = t + puff * np.exp(-((g.y + .45) / .30) ** 2) * ~A + skirt * ss(-.45, -1.0, g.y) * ~A
        n = np.minimum(s.q - neck, 9) ; op = neck - s.q; op = np.where(g.y > .9, op, -9)
        B = s.S - t
        if loose is not None: B = smin(B, s.tube([(-2, 0, .035), (2, 0, .035)], .66, max(hem, -.98) - .02, t0 + loose, xlim=(-9., .775 if hem < -.62 else .752), reach=.86, n=128), .05)
        if arm is not None: B = smin(B, s.tube(s.ARM, .52, -.60 if wrist is not None else float(R['Elbow'][1] - sleeve) - .02, t0 + arm, xlim=(.765, 9.), arm=True), .05)
        F = B - fold * s.fold - s.lip(e) - s.lip(h); F = s.trim(F, e, h, op, g.y - 1.50, g.y - (high + .30 * (g.z - .03) + 1.3 * np.maximum(s.q - .385, 0)))
        if vee: F = smax(F, np.where(g.z < .05, smin(-(s.M.x - np.maximum(g.y - vee[0], 0) * vee[1]), g.y - vee[0] + .0, .02) * 1., -9) * 1., .012)
        return F
    def trousers(s, t=(.045, .050, .060), top=-.52, hem=-3.30, fold=1., ease=.050, end=.268):
        """end = how wide the hem is"""
        g = s.g; T = np.interp(-g.y.ravel(), [.5, 2.1, 3.3], t).astype(np.float32)[None, :, None]; d = hem - g.y; F = smin(np.where(s.A, 9, s.S - T), s.tube(s.LEG, -1.12, hem - .02, ease, end, xlim=(.012, 9.)), .05); return s.trim(np.where(s.A, 9, F - fold * s.fold - s.lip(d)), d, g.y - top)
    def shell(s, t, half=.012): return np.abs(s.S - t) - half
    def belt(s, y=-.63, h=.052, t=.085): F = smax(np.where(s.A, 9, s.S - t), np.abs(s.g.y - y) - h, .010); return F
    def collar(s, y0=1.20, y1=1.385, r=.300, flare=.30, gap=.05, point=.15, t=.016):
        """a turned-down shirt collar with two points at the front"""
        g, ax = s.g, s.M.x; q = s.q - (r + flare * (y1 - g.y)); lo = y0 - point * ss(.05, .30, -(g.z - .035)) * ss(.03, .20, ax) * (1 - ss(.26, .36, ax)) + .05 * ss(.0, .3, g.z); F = smax(smax(np.abs(q) - t, g.y - y1, .012), lo - g.y, .012); return smax(F, np.where(g.z < 0, gap * (1 + 2.4 * (y1 - g.y)) - ax, -9), .010)
    def stand(s, y0=1.12, y1=1.42, r=.315, t=.026, gap=0): q = np.abs(s.q - r) - t; F = smax(smax(q, s.g.y - y1, .02), y0 - s.g.y, .02); return smax(F, np.where(s.g.z < 0, gap - s.M.x, -9), .01)
    def front(s, t, x=.42, y0=-1.9, y1=.95, flat=.05):
        """cloth hanging in front, bridging the legs: x may be a function of y"""
        g = s.g; Q = np.where(s.A, 9, s.S - t); hit = Q < 0; first = np.where(hit.any(2), hit.argmax(2), 10 ** 6); zf = g.lo[2] + g.h * np.where(first < 10 ** 6, first, g.n[2]); zf = np.minimum(minimum_filter1d(np.minimum(zf, .30), 47, axis=0), .30); zf = gaussian_filter(zf, (5.0, 4.0)) - .022; X = x(g.y) if callable(x) else x
        lay = np.abs(g.z - zf[:, :, None] - .010) * .92 - .024; return s.trim(np.maximum(lay, -9), s.M.x - X, y0 - g.y, g.y - y1, k=.02)
    def skirt(s, y0, y1=-.45, a=(.70, .86), b=(.44, .56), t=.020, slit=None, n=9, amp=.02, over=None):
        """a coat's tails: a cone round both legs, open in front if slit is given"""
        g = s.g; k = np.clip((y1 - g.y) / (y1 - y0), 0, 1); A_, B_ = a[0] + (a[1] - a[0]) * k, b[0] + (b[1] - b[0]) * k; th = np.arctan2(g.x, g.z - .03); r = ((np.abs(g.x) / A_) ** 2.7 + (np.abs(g.z - .03) / B_) ** 2.7) ** (1 / 2.7); d = (r - 1) * np.minimum(A_, B_) - amp * k * np.cos(th * n + 1.3 * np.sin(2 * th)); F = np.abs(d) - t
        if over is not None: F = np.minimum(F, np.maximum(over - .040, -over + .004))          # cloth is never inside what it covers
        F = smax(smax(F, y0 - g.y, .01), g.y - y1, .01)
        return F if slit is None else smax(F, np.where(g.z < 0, slit(g.y) - s.M.x, -9), .012)
    def band(s, t, a, n, half, part='torso'):
        """a strap: a slab through point a with normal n, lying on the clothes"""
        n = np.array(n, float) / np.linalg.norm(n); g = s.g; d = np.abs((g.x - a[0]) * n[0] + (g.y - a[1]) * n[1] + (g.z - a[2]) * n[2]) - half; return smax(np.where(s.A, 9, s.S - t), d, .010)
    def sash(s, F, t, a, n, half):
        """a strap lying on the garment F"""
        n = np.array(n, float) / np.linalg.norm(n); g = s.g; d = np.abs((g.x - a[0]) * n[0] + (g.y - a[1]) * n[1] + (g.z - a[2]) * n[2]) - half; ring = np.where(s.A | (g.y > 1.24), 9, F - t); return smax(smax(ring, d, .010), -(F + .03), .01)
    def glove(s, t=.030, cuff=-.16, flare=.02): c = s.c['W']; return np.where(s.A, smax(s.k.S - t - flare * np.exp(-((c - cuff - .03) / .05) ** 2), np.maximum(cuff - c, .85 - s.M.x), .012), 9)
    def boot(s, high=-2.75, thick=.055): g = s.g; d = g.y - high; F = smax(np.where(g.y < -2.4, s.k.S - thick - .016 * np.exp(-((d + .05) / .04) ** 2), 9), d, .03); return smax(F, SOLE + .05 - g.y, .02)
def lay(under, *over):
    """clothes on top of each other: {material: field} dicts, later ones win; hidden layers are dropped inside"""
    out = dict(under)
    for o in over: out.update(o)
    return out
# ------------------------------------------------------------------ hats and faces, on the head's own grid
class Hats:
    def __init__(s, g, F): s.g, s.M, s.b, s.F = g, H.Mir(g), F['base'], F
    def line(s, y=2.17, tilt=-.18): return y + tilt * s.g.z - s.g.y          # negative above the hat line
    def cap(s, back=False, y=2.19):
        g, M = s.g, s.M; sg = 1 if back else -1; dome = smax(smin(s.b - .050, ellip(g, (0, 2.12, .03), (.47, .42, .53)), .06), s.line(y), .015); z = g.z * -sg
        yv = 2.245 + .16 * (z + .45) - .55 * g.x ** 2; vis = smax(smax(np.abs(g.y - yv) - .015, np.sqrt((g.x / .37) ** 2 + ((z + .42) / .42) ** 2) * .38 - .38, .012), z + .36, .02); return dome, vis, ball(g, (0, 2.555, .03), .035)
    def hard(s):
        g, M = s.g, s.M; e = ellip(g, (0, 2.10, .03), (.525, .455, .585)); rid = .022 * (np.exp(-(g.x / .045) ** 2) + np.exp(-((M.x - .17) / .032) ** 2)) * ss(2.15, 2.30, g.y); dome = smax(e - rid, s.line(2.150, -.14), .015); r = np.sqrt((g.x / .60) ** 2 + ((g.z - .0) / (.655 + .10 * (g.z < 0))) ** 2)
        brim = smax(np.abs(g.y - (2.150 - .14 * g.z)) - .016, (r - 1) * .6, .015); return smin(dome, brim, .03)
    def ranger(s):
        g, M = s.g, s.M; r = np.sqrt((g.x / .86) ** 2 + ((g.z - .02) / .82) ** 2); yb = 2.215 - .10 * g.z + .30 * np.maximum(M.x - .40, 0) ** 1.5; brim = smax(np.abs(g.y - yb) - .017, (r - 1) * .8, .014); top = 2.62 - .30 * np.exp(-((g.x) / .12) ** 2) * ss(-.1, -.5, g.z) * .5; k = np.clip((g.y - 2.2) / .42, 0, 1)
        q = np.sqrt((g.x / (.46 - .13 * k)) ** 2 + ((g.z - .02) / (.52 - .12 * k)) ** 2); d = .07 * np.exp(-((M.x - .24) / .11) ** 2 - ((g.z + .30) / .15) ** 2) * k; crown = smax(smax((q - 1) * .40 + d, g.y - top, .05), 2.20 - .10 * g.z - g.y, .01); bd = smax(smax((q - 1) * .40 - .014, g.y - (2.30 - .10 * g.z), .006), 2.20 - .1 * g.z - g.y, .006); return np.minimum(brim, crown), bd
    def pillbox(s): g = s.g; y = g.y + .10 * g.z; r = np.sqrt(g.x ** 2 + (g.z + .02) ** 2); F = smax(smax(r - .375 - .02 * (y - 2.4), y - 2.60, .02), 2.29 - y, .012); return F, smax(smax(r - .388, np.abs(y - 2.335) - .035, .008), -9 + 0 * r, .008)
    def beanie(s): g = s.g; rib = .010 * np.cos(np.arctan2(g.x, g.z - .03) * 34); d = smax(smin(s.b - .060, ellip(g, (0, 2.16, .06), (.455, .44, .52)), .08) - rib, s.line(2.16, -.16), .02); cuff = smax(s.b - .100 - rib, np.abs(s.line(2.235, -.16)) - .075, .03); return d, cuff
    def helmet(s):
        g, M = s.g, s.M; e = smin(ellip(g, (0, 2.00, .04), (.585, .585, .640)), ellip(g, (0, 1.72, .10), (.560, .36, .50)), .10); face = smax(smax(M.x - .385 - .10 * (g.y - 1.9), np.abs(g.y - 1.80) - .44, .10), g.z - .05, .03); sh = smax(smax(e, -face, .02), 1.50 - .1 * g.z - g.y, .03); inner = np.minimum(s.b - .012, ellip(M, (.30, 1.9, .07), (.21, .22, .22))); return smax(sh, -inner, .01), smax(np.abs(ellip(g, (0, 2.02, .03), (.60, .60, .665))) - .012, smax(np.abs(g.y - (2.36 - .1 * g.z)) - .115, g.z + .06, .02), .012)
    def cups(s, r=.175): g, M = s.g, s.M; c = V(.50, 1.895, .07); cup = disc(M, c, (1, -.04, 0), r, .075, .045); q = np.sqrt((g.y - 1.90) ** 2 + g.x ** 2) - .640; arc = np.sqrt((g.x / .565) ** 2 + ((g.y - 1.90) / .690) ** 2); band = smax(smax(np.abs((arc - 1) * .6) - .020, np.abs(g.z - .07) - .045, .015), 1.93 - g.y, .02); return cup, band
    def rings(s, y=1.925, r=.150, z=-.535, t=.014, x=.170, sq=1.): g, M = s.g, s.M; zz = z + .30 * M.x ** 2; dx, dy = M.x - x, (g.y - y) * sq; d = (np.abs(dx) ** 2.6 + np.abs(dy) ** 2.6) ** (1 / 2.6); ring = np.sqrt((d - r) ** 2 + (g.z - zz) ** 2) - t; bridge = np.where(M.x < .05, np.sqrt((g.y - y - .035) ** 2 + (g.z - z + .004) ** 2) - t * .9, 1); arm = np.where((M.x > .30) & (g.z > zz) & (g.z < .02), np.sqrt((M.x - .345 - .30 * np.sqrt(np.maximum(g.z + .5, 0)) * .55) ** 2 + (g.y - y - .03) ** 2) - t, 1); return np.minimum(np.minimum(ring, bridge), arm)
    def goggles(s, y=2.33): g, M = s.g, s.M; b = s.b; band = smax(b - .055, np.abs(g.y - (y - .10 * (g.z + .4))) - .040, .012); d = np.sqrt(((M.x - .165) / 1.15) ** 2 + (g.y - y) ** 2) - .130; cup = np.where(g.z < 0, smax(b - .105, d, .03), 1); lens = np.where(g.z < 0, smax(b - .112, d + .030, .012), 1); return band, cup, lens
    def hair(s, t=.055, front=2.275, side=2.02, back=1.62, wave=.012, n=26, part=None, lift=0):
        """moulded plastic hair with combed grooves"""
        g, M = s.g, s.M; z = g.z; ln = np.where(z < -.12, side + (front - side) * ss(-.12, -.40, z), side + (back - side) * ss(.02, .22, z)); ln = np.where((M.x > .30) & (np.abs(z - .07) < .17), np.maximum(ln, 2.075), ln); a = np.arctan2(g.x, z - .1) if part is None else (g.x - part) * 3; grv = wave * np.cos(a * n + 3 * np.sin(g.y * 7)); up = lift * np.exp(-(g.x / .30) ** 2 - ((z + .36) / .22) ** 2) * ss(2.1, 2.4, g.y)
        F = s.b - t - grv - up + (0 if part is None else .035 * np.exp(-((g.x - part) / .018) ** 2) * ss(2.2, 2.35, g.y)); return smax(F, ln - g.y, .022)
    def tash(s, w=.17, t=.045, curl=.05): g, M = s.g, s.M; y = 1.690 - .22 * M.x + curl * np.maximum(M.x - .09, 0) ** 1.4 * 9; F = np.sqrt((g.y - y) ** 2 * 1.0 + (np.minimum(s.b, .3) - .012) ** 2) - np.maximum(t * (1 - (M.x / w) ** 2 * .65), .008); return np.where(g.z < -.3, smax(F, M.x - w, .02), 1)
# ------------------------------------------------------------------ paint for cloth
def mixc(a, b, t): return hexc(a) * (1 - t) + hexc(b) * t
def dye(X, m, col, rough=.86, shade=.55, worn=.10, grain=.05):
    """cloth colour: darker in the folds, paler where it rubs"""
    c = hexc(col); X.put(m, c, rough=rough); n = noise(X.p, .30, 11) * .6 + noise(X.p, .09, 12) * .4; X.put(m * np.clip(n, 0, 1) * grain * 2, c * .72); X.put(m * np.clip((1 - X.ao) * 1.1 - .13, 0, .66) * shade / .55, c * .30); X.put(m * np.clip(X.edge, 0, 1) * worn, np.minimum(c * 1.35 + .10, 1))
def stripe(X, m, d, half, col, soft=.005, **k): X.put(m * ss(half + soft, half - soft, np.abs(d)), col, **k)
def seam(X, m, d, t=None, dark=.45, thread=None, w=.0065, off=.022):
    """a sewn line at d = 0 with stitches beside it; t runs along the line"""
    X.put(m * np.exp(-(d / w) ** 2) * dark, '#000000')
    if thread is not None and t is not None: X.put(m * np.exp(-((np.abs(d) - off) / .0045) ** 2) * (np.cos(2 * np.pi * t / .042) > -.2) * .75, thread)
def button(X, c, r, col, only, ring='#00000055', metal=0., **f):
    u, v, ok = X.flat(c, (-1, 0, 0), (0, 1, 0), **f); d = np.hypot(u, v); w = ok & only; X.put(w * ss(r + .012, r, d) * .45, '#000000'); X.put(w * ss(r, r - .005, d), col, rough=.32, metal=metal); X.put(w * np.exp(-((d - r * .72) / .004) ** 2) * .4, '#000000')
    for a, b in ((1, 1), (-1, 1), (1, -1), (-1, -1)): X.put(w * ss(.0065, .003, np.hypot(u - a * r * .24, v - b * r * .24)) * (.8 if not metal else 0), '#1a1512')
def panel(X, m, u, v, a, b, col=None, line='#000000', w=.006, dark=.55, r=.02, thread=None):
    """a sewn-on rectangle (pocket, patch): |u| < a, |v| < b"""
    q = np.maximum(np.abs(u) - a + r, 0), np.maximum(np.abs(v) - b + r, 0); d = np.hypot(*q) + np.minimum(np.maximum(np.abs(u) - a + r, np.abs(v) - b + r), 0) - r
    if col: X.put(m * ss(.003, -.003, d), col, rough=.85)
    X.put(m * np.exp(-(d / w) ** 2) * dark, line)
    if thread: X.put(m * np.exp(-((d + .018) / .0045) ** 2) * (np.cos(2 * np.pi * (u + v) / .042) > -.2) * .75, thread)
    return d
