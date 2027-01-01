# its head, as a solid shape: the double face (face.py) standing out as far as the photo says, grown onto a skull.  The upper smile is only printed on.  The lower one is a mouth.
# In centimetres of an ordinary head, from the middle of it between the upper eyes; K makes it as big as it is
import numpy as np, os; from scipy.ndimage import gaussian_filter, map_coordinates; from PIL import Image, ImageDraw
from field import *
K = .0150; O = V(0, -.055, 2.645)                             # metres in one of those centimetres; where that middle is
P = lambda *a: O + K * V(*a)
PICS = os.environ.get('STILL_PICS', '/tmp/claude-0/s/614848256841/scratchpad/sl/skin')
_f = np.load(PICS + '/face.npz'); S, CX, CY = 36., 507.5, 455.
PIC = _f['pic']; NEAR, TILT = -7.1, .24                       # how far forward the photo's middle depth is; in the photo he leans his head back
FAR = gaussian_filter(_f['far'], 3) + NEAR + TILT * ((CY - np.arange(1210)) / S)[:, None]
_s = ss_ = np.clip((np.abs((np.arange(1024) - CX) / S) - 4.2) / 1.4, 0, 1) ** 2; _b = gaussian_filter(FAR, 30); FAR = FAR * (1 - _s) + _b * _s                   # the cheeks: the points there are rough
_yy, _xx = np.mgrid[:1210, :1024]; _X, _Z = (_xx - CX) / S, (CY - _yy) / S
for i in range(4):                                            # starved: the eyes lie deep, and there is nothing in the cheeks
    _c = _f['eye%d' % i].mean(0); FAR = FAR + (.75 if i < 2 else .6) * np.exp(-((_X - _c[0]) / 2.1) ** 4 - ((_Z - _c[1] + .15) / 1.55) ** 4)
for s in (-1, 1): FAR = FAR + 1.1 * np.exp(-((_X - s * 5.0) / 1.5) ** 2 - ((_Z + 8.6 + .5 * (_X * s - 5)) / 2.7) ** 2) - .5 * np.exp(-((_X - s * 4.9) / 1.5) ** 2 - ((_Z + 4.6) / .9) ** 2)
GX, GY = gaussian_filter(np.gradient(FAR, axis=1), 4) * S, -gaussian_filter(np.gradient(FAR, axis=0), 4) * S
def at(m, x, z, order=1): x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); return map_coordinates(m, [np.atleast_1d(CY - z * S), np.atleast_1d(x * S + CX)], order=order, mode='nearest').reshape(x.shape)
def sd(poly, n=(1210, 1024)):                                 # how far from the edge of a hole in the face, in centimetres (less than 0: in it)
    from scipy.ndimage import distance_transform_edt as edt; q = 2; im = Image.new('L', (n[1] * q, n[0] * q)); ImageDraw.Draw(im).polygon([((x * S + CX) * q, (CY - z * S) * q) for x, z in poly], fill=1); m = np.asarray(im).astype(bool); d = (edt(~m) - edt(m)).reshape(n[0], q, n[1], q).mean((1, 3)) / q / S; return gaussian_filter(d, 1.2)
EYE = [_f['eye%d' % i] for i in range(4)]; IRIS = [_f['iris%d' % i].mean(0) for i in range(4)]; RIM = [np.linalg.norm(_f['iris%d' % i][1:] - _f['iris%d' % i][0], axis=1).mean() for i in range(4)]
LIPS = [_f['inner0'], _f['inner1']]; LIPO = [_f['outer0'], _f['outer1']]
R_EYE = 1.22
EYES = [dict(i=i, r=R_EYE) for i in range(4)]                 # its right and left, above; its right and left, below
def eye(e): x, z = IRIS[e['i']]; return V(x, at(FAR, x, z) + .13 + e['r'], z), V(0, -1, 0)
# how wide the face is, from the temples down to the chin, and how low it goes
_o = np.concatenate([_f['oval0'][_f['oval0'][:, 1] > -1.2], _f['oval3'][_f['oval3'][:, 1] < -6.]]); CHIN = _f['oval3'][:, 1].min()
_z = np.array([5, 2, 0, -3, -6, -9, -11, -13.6, -15.5, -17, -18, -18.5]); _w = np.array([6.3, 6.85, 7.0, 7.0, 6.8, 6.3, 5.9, 5.1, 4.0, 2.7, 1.4, .8])
wide = lambda z: np.interp(-np.asarray(z), -_z, _w)
HINGE = V(0, .6, -7.)                                        # the jaw turns here
ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
L = PIC @ np.array([.3, .59, .11], np.float32)
_h = ((L < .23) & (_yy < 560) & (np.abs(_xx - 507) < 320)).astype(float); _h[((np.abs(_xx - 507) < 235) & (_yy > 372)) | ((np.abs(_xx - 507) < 205) & (_yy > 300))] = 0
HAIR = np.clip(gaussian_filter(_h, 5) * 1.6 - .2, 0, 1); HAIRY = gaussian_filter(_h, 16)       # where the photo has hair, and how much of it
def hairy(x, y, z, soft=False):                               # 0 skin, 1 hair, anywhere on the head
    front = at(HAIRY if soft else HAIR, np.clip(x, -8.4, 8.4), np.minimum(z, 9.5)); low = np.interp(y, [-4, -2.2, -.6, .6, 3.2, 4.4, 7, 10], [1.5, -2.4, -2.6, 2.6, 2.8, -2.4, -6.2, -7.]); side = ss((z - low) / 2.6 + .1) if soft else ss((z - low) / .7 + .5); k = ss((y + 4.2) / 1.6); k = np.where(z > 9.3, 1, k); ear = ss((np.abs(x) - 7.05) / .35) * ss((3.3 - z) / .9) * ss((y + 1.8) / .8) * ss((4.2 - y) / .8); return (front * (1 - k) + side * k) * (1 - ear)
LAST = {}
def build(h=.0021):
    F = Field(P(-10.5, -12.5, -30), P(10.5, 13, 14), h); C = lambda a, b, ra, rb=None, k=1., cut=False, flat=None: F.cone(P(*a), P(*b), ra * K, None if rb is None else rb * K, k * K, cut, flat); B = lambda c, r, k=1., cut=False, R=None: F.ball(P(*c), np.array(r) * K, k * K, cut, R)
    X, Y, Z = np.meshgrid(*[((F.ax[i] - O[i]) / K).astype(np.float32) for i in range(3)], indexing='ij', sparse=True); xx, zz = np.meshgrid(X.ravel(), Z.ravel(), indexing='ij')
    def carve(e, k): o = F.D / K; g = np.clip(.5 - .5 * (o + e) / k, 0, 1); F.D = ((o * (1 - g) - e * g + k * g * (1 - g)) * K).astype(np.float32)
    # the skull with skin on it, everywhere the photo can't see
    F.D[:] = 1; B((0, 1.3, 3.4), (7.3, 9.2, 8.0)); B((0, -1.0, -2.5), (6.9, 6.6, 7.), 2.)
    for s in (-1, 1): C((s * 5.3, -.4, -4.0), (s * 4.3, -.8, -11.4), 1.55, 1.4, 2.); C((s * 4.3, -.8, -11.4), (s * 1.5, -5.6, -16.7), 1.4, 1.4, 2.); C((s * 4.4, -2.6, -4.5), (s * 3.5, -3.0, -12.), 1.8, 1.5, 2.)
    C((0, -1.0, -6), (0, -3.9, -14.4), 5.0, 3.2, 1.5); B((0, -6.2, -16.8), (1.8, 1.5, 1.3), 1.4); C((0, -4.6, -16.3), (0, .6, -16.9), 1.5, 2.4, 2.)                     # chin, and under it
    C((0, 1.9, -6), (0, 2.6, -17.), 4.3, 3.7, 2.); C((0, 2.6, -17.), (0, 3.4, -30.), 3.7, 5.0, 2.)                                    # neck
    for s in (-1, 1): C((s * 5.6, 2.4, -6.5), (s * 1.5, -1.2, -25.), .9, .75, 1.2)
    B((0, -2.7, -16.4), (1., .95, 1.3), 1.)
    # the face: as deep as the photo says, fading into that
    far, gx, gz = at(FAR, xx, zz), at(GX, xx, zz), at(GY, xx, zz); n = 1 / np.sqrt(1 + gx ** 2 + gz ** 2); e = (far[:, None] - Y) * n[:, None]
    w = ss((.97 - np.abs(xx) / wide(zz)) / .20) * ss((zz - CHIN - .2) / 1.5) * ss((7.2 - zz) / 3.2); w = w[:, None] * ss((-.5 - Y) / 2.5); d = F.D / K; F.D = ((d * (1 - w) + e * w) * K).astype(np.float32)
    LAST['seam'] = (d, e, w)
    # two ears on each side, the second print lower
    for s in (-1, 1):
        for f, (u, up) in enumerate(((1., -1.4), (.95, -4.6))):
            R = rot(V(0, 0, 1), s * .5); oo = V(s * (6.7 - .15 * f), .9 + .5 * f, up); q = lambda a, r, out: oo + R @ V(s * out, -np.cos(a) * r * 1.1 * u, np.sin(a) * r * 1.75 * u)
            B(oo + V(s * .3, .1, 0), (.55, 1.3 * u, 2.2 * u), .7, False, R); ring = [q(a, 1.3 - .12 * max(0, -a), .95) for a in np.linspace(-.7 if f == 0 else -1.2, np.pi + 1.0 - f * 1.2, 26)]
            for a, b in zip(ring, ring[1:]): C(a, b, .24, .24, .5)
            B(oo + R @ V(s * 1.15, -.1, -.3), (.6, .75 * u, 1.15 * u), .4, True, R); B(oo + R @ V(s * .8, -.35 * u, -2.2 * u), (.34, .6, .7), .5); B(oo + R @ V(s * .8, -1.2 * u, -.5), (.34, .34, .5), .4)
    bare = F.D.copy()
    # hair: a thick layer, combed over, with a parting
    hx = hairy(X + 0 * Y + 0 * Z, Y + 0 * X + 0 * Z, Z + 0 * X + 0 * Y, True); u = X - 4.6; comb = Y * .95 + Z * .3 + np.where(u < 0, .35 * u, -.5 * u); g = np.sin(comb * 4.3 + 1.3 * np.sin(comb * 1.7)) * .5 + np.sin(comb * 9.7 + X * .2) * .25
    thick = .25 + .75 * ss((Z + 2) / 7) + .35 * np.exp(-((X + 1) / 5) ** 2 - ((Y + 6) / 3.5) ** 2) * (Z > 7); F.D -= (hx * (thick + .10 * g - .4 * np.exp(-(u / .35) ** 2) * ((Z > 6.5) & (Y < 5))) * K).astype(np.float32)
    F.whole = F.D.copy(); F.bare = bare
    # the eyes: an opening in the lids, a hollow, and a real ball in it
    for i, ed in enumerate(EYES):
        p, _ = eye(ed); s = at(EDGE[i], xx, zz); near = (np.hypot(xx - p[0], zz - p[2]) < 2.6); s = np.where(near, s, 9.); carve(np.maximum(s[:, None] - .02, Y - (far[:, None] + .55)) + np.where(Y > 0, 9, 0), .05)
        ball = np.sqrt((X - p[0]) ** 2 + (Y - p[1]) ** 2 + (Z - p[2]) ** 2) - ed['r']; q = (np.maximum(ball - .05, s[:, None] - .02)); carve(q, .04)
    # the upper smile: teeth a little behind the lips.  The lower one: open, and deep
    s0, s1 = at(GAP[0], xx, zz), at(GAP[1], xx, zz); soft = at(ARCH[0], xx, zz); carve(np.maximum(s0[:, None], Y - soft[:, None]) + np.where(Y > -1, 9, 0), .07)
    carve(np.maximum(s1[:, None], Y + 2.6), .07); B((0, -3.4, -13.4), (3.7, 2.7, 2.1), .5, True); B((0, -.6, -13.2), (2.1, 3.0, 1.8), .8, True)
    return F
EDGE = [sd(e) for e in EYE]; GAP = [sd(e) for e in LIPS]
def arch(i, back, wide_=26):                                  # the round of the teeth behind a mouth
    m = GAP[i] < .9; a = gaussian_filter(np.where(m, FAR, 0).astype(float), wide_); b = gaussian_filter(m.astype(float), wide_); return a / np.maximum(b, 1e-4) + back
ARCH = [arch(0, .42), arch(1, .55)]
# ---- the real teeth, of the lower mouth: as wide and as long as in the photo, which is also painted on them.  In dots of the photo round the mouth (four to one)
UP = [(200, 228, 105, 205), (230, 258, 120, 235), (259, 293, 140, 268), (294, 388, 105, 315), (391, 472, 152, 316), (474, 602, 158, 332), (606, 733, 158, 332), (752, 812, 168, 305), (814, 898, 118, 308), (900, 922, 160, 300), (922, 962, 130, 268), (963, 998, 118, 235), (999, 1030, 100, 205)]
DOWN = [(285, 330, 290, 372), (332, 378, 300, 398), (380, 440, 300, 428), (443, 501, 318, 438), (503, 552, 330, 452), (552, 604, 330, 458), (610, 675, 330, 458), (677, 740, 322, 447), (742, 808, 305, 435), (812, 876, 300, 412), (878, 925, 290, 390), (925, 965, 265, 345)]
def teeth(F):
    import face; l = face.LAYERS[3]; out = []; A = ARCH[1]; g = np.random.default_rng(7)
    def put(x0, x1, z0, z1, low, deep):                       # centimetres on the face
        x, z = (x0 + x1) / 2, (z0 + z1) / 2; zq = np.interp(abs(x), [0, 4], [-13.5, -12.4]); y = at(A, x, zq) + .10 + deep + .05 * x * x * .35; gr = at(np.gradient(A, axis=1) * S, x, zq) + .07 * x; a = np.arctan2(gr, 1.); w = (x1 - x0) / 2 / np.cos(a); out.append(dict(c=P(x, y, z), s=np.array([w * .985, .30, (z1 - z0) / 2]) * K, R=rot(V(0, 0, 1), a + g.uniform(-.06, .06)) @ rot(V(0, 1, 0), g.uniform(-.05, .05)), low=low, which=1, deep=deep, n=len(out)))
    for low, row in ((0, UP), (1, DOWN)):
        for x0, x1, t, b in row:
            px = np.array([x0, x1]) / 4 + face.TEETH[0]; (u0, u1), (v0, v1) = face.forth(l, px, np.full(2, (t if low else b) / 4 + face.TEETH[1])); z = (CY - (v0 + v1) / 2) / S; long = (b - t) / 4 / S; put((u0 - CX) / S, (u1 - CX) / S, z - long - .35 if low else z, z if low else z + long + .45, low, .40 if low else 0.)
    for i in range(14): x = (i - 6.5) * .5; put(x - .24, x + .24, -13.1 + .07 * x * x, -11.9, 0, 1.3)                                # and a second print of them, further back
    for i in range(12): x = (i - 5.5) * .5; put(x - .24, x + .24, -15.2 + .05 * x * x, -13.9 + .07 * x * x, 1, 1.55)
    return out
def tooth(t):                                                 # a little wider where it bites, and round
    o = []; f = []; lv = ((-1, .70, .7), (-.2, .93, .95), (.55, 1., .9), (.9, .95, .6), (1., .8, .35)); m = 8
    for z, a, b in lv: o += [(np.sign(np.cos(q)) * abs(np.cos(q)) ** .5 * a, np.sin(q) * b, z) for q in np.arange(m) * 2 * np.pi / m]
    for i in range(len(lv) - 1): f += [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for j in range(m)]
    f.append(tuple(range((len(lv) - 1) * m, len(lv) * m))); v = np.array(o) * t['s']
    if not t['low']: v[:, 2] *= -1; f = [q[::-1] for q in f]
    return v @ t['R'].T + t['c'], f
MID = lambda x: np.interp(np.abs(x), [0, 1, 2, 3, 3.7, 5], [-13.6, -13.5, -13.3, -12.9, -12.4, -12.1])                                # the line between its lower lips
def jaw(v):                                                   # how much of a spot on the head goes with the jaw
    x, y, z = ((v - O) / K).T; cut = ss((MID(x) - z) / .35 + .5); cheek = ss((MID(x) + 1.6 - z) / 5.5); inside = ss((4.0 - np.abs(x)) / .9 + .0) * (y < 2); w = cut * inside + cheek * (1 - inside)
    w = w * ss((3.4 - y) / 4.2 + .15); under = ss((-z - 16.8) / 3.6) * ss((y + 6.5) / 5.); return np.clip(w * (1 - under), 0, 1) * (z > -23)
