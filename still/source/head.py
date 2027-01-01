# its head.  A man's face off a staff photo, printed twice: the second print sits 24 degrees to its right and a bit higher, and the two have grown together.
# In centimetres of an ordinary head, from the middle of it at the height of the eyes; K makes it as big as it is
import numpy as np
from field import *
K = .0166; O = V(0, -.055, 2.57)                              # metres in one of those centimetres; where that middle is
P = lambda *a: O + K * V(*a)
TURN, UP = np.radians(-24.), 1.7                              # the second print
HINGE = V(0, 1.2, -2.2)                                       # the jaw turns here
def mouth(a):                                                 # a: how far round from the front, radians.  height of the smile there, and half how far it is open
    u = np.clip(np.abs(a) / np.radians(66), 0, 1); return -6.75 + 2.9 * u ** 1.8, .74 * np.sqrt(np.maximum(0, 1 - u ** 2.6))
def mouth2(a):                                                # the one on its right cheek
    d = np.degrees(-a); u = np.clip(np.abs(d - 62) / 22, 0, 1); return -3.15 + .038 * (d - 62), .40 * np.sqrt(np.maximum(0, 1 - u ** 2.4))
def around(f, p):                                             # one of the two prints of a point
    if f == 0: return V(*p)
    c, s = np.cos(TURN), np.sin(TURN); x, y, z = p; y = y + 1; r = np.hypot(x, y); q = 1 - .13 * min(1, r / 9); return V((x * c - y * s) * q, (x * s + y * c) * q - 1, z + UP)
EYES = [dict(at=(3.2, -6.75, 0), print=0, r=1.22, wide=1.5, up=.62, down=.42), dict(at=(-3.2, -6.75, 0), print=0, r=1.22, wide=1.5, up=.44, down=.36), dict(at=(-3.5, -7.6, .1), print=1, r=1.22, wide=1.45, up=.66, down=.56)]
def eye(e): p = around(e['print'], e['at']); d = nz(V(p[0] * .5, p[1], 0)); return p, d
def build(h=.0026):
    F = Field(P(-10.5, -14.5, -25), P(10.5, 13, 14), h); C = lambda a, b, ra, rb=None, k=1., cut=False, flat=None: F.cone(P(*a), P(*b), ra * K, None if rb is None else rb * K, k * K, cut, flat); B = lambda c, r, k=1., cut=False, R=None: F.ball(P(*c), np.array(r) * K, k * K, cut, R)
    X, Y, Z = np.meshgrid(*[((F.ax[i] - O[i]) / K).astype(np.float32) for i in range(3)], indexing='ij', sparse=True); A = np.arctan2(X, -(Y + .2))
    def carve(e, k):                                          # takes the shape e (in centimetres) away
        o = F.D / K; g = np.clip(.5 - .5 * (o + e) / k, 0, 1); F.D = ((o * (1 - g) - e * g + k * g * (1 - g)) * K).astype(np.float32)
    def add(e, k): o = F.D / K; g = np.clip(.5 + .5 * (o - e) / k, 0, 1); F.D = ((o * (1 - g) + e * g - k * g * (1 - g)) * K).astype(np.float32)
    # the skull, and the thin skin on it
    F.D[:] = 1; B((0, 1.2, 3.6), (7.2, 9.0, 7.6)); B((0, -3.6, 1.6), (6.0, 4.5, 4.6), 2.); B((0, -3.3, -3.2), (5.6, 5.3, 7.4), 2.)
    for s in (-1, 1):
        C((s * 5.9, .6, -3.), (s * 5.0, -1.0, -8.), 1.25, 1.2, 1.8); C((s * 5.0, -1.0, -8.), (s * 1.5, -7.0, -10.6), 1.2, 1.3, 1.4)        # the jaw
        B((s * 4.9, -5.6, -2.3), (1.9, 1.7, 1.15), 1.5); C((s * 5.6, -4.6, -1.9), (s * 6.6, -.6, -.9), .7, .6, 1.2)                # cheekbone
        B((s * 7.3, -3.4, 2.2), (1.2, 2.4, 2.1), 1.3, True); B((s * 6.2, -3.9, -5.9), (1.3, 2.3, 1.9), 1.7, True)                  # temple, hollow cheek
        B((s * 3.1, -8.6, .1), (2.0, 1.1, 1.25), 1.3, True)                                                                     # where the eyes lie
    B((0, -7.9, -10.5), (1.7, 1.3, 1.3), 1.2); B((0, -9.8, -8.9), (2., .45, .45), .9, True)
    C((0, .4, -5), (0, -4.6, -8.6), 3.4, 3.0, 1.5); B((0, -7.0, -6.6), (3.4, 2.3, 2.4), 1.6)                                          # the round of the teeth under the lips
    # the neck
    C((0, 1.8, -4), (0, 2.4, -15.), 3.8, 4.0, 2.); C((0, 2.4, -15.), (0, 3.6, -25.), 4.0, 4.8, 2.)
    for s in (-1, 1): C((s * 5.6, 2.2, -3.5), (s * 1.2, -1.6, -19.5), .9, .7, .9); C((s * 1.9, -1.6, -9.5), (s * 3.0, -1.7, -20), .4, .45, .7)
    B((0, -2.5, -12.2), (.9, .9, 1.2), .9)
    for f in (0, 1):
        q = lambda x, y, z, f=f: around(f, (x, y, z)); u = .88 if f else 1.; dz = -.0
        for s in (-1, 1):
            if f == 0 or s == -1: C(q(s * .9, -8.1, 1.5), q(s * 3.4, -7.7, 2.25), .62 * u, .6 * u, 1.); C(q(s * 3.4, -7.7, 2.25), q(s * 5.3, -6.1, 1.5), .6 * u, .5 * u, 1.)      # brow
        C(q(0, -8.0, .9), q(0, -9.0, -.9), .62 * u, .68 * u, .9); C(q(0, -9.0, -.9), q(0, -10.3, -2.9), .68 * u, .72 * u, .5); B(q(0, -10.45, -3.2), (.95 * u, .9 * u, .8 * u), .5)
        for s in (-1, 1): B(q(s * 1.15, -9.3, -3.45), (.72 * u, .95 * u, .68 * u), .45); B(q(s * .62, -9.9, -4.05), (.36, .6, .42), .22, True); C(q(s * 1.75, -9.1, -3.0), q(s * 1.7, -8.7, -4.0), .1, .1, .3, True)
    whole = F.D.copy()                                        # the skin before anything is cut into it
    # the eyes: a lid over the ball, and an almond cut in it
    for n, e in enumerate(EYES):
        p, d = eye(e); side = V(-d[1], d[0], 0) * -1; R = np.stack([side, d, V(0, 0, 1)], 1); B(p + d * .1, e['r'] + .24, .55)
        q = [X - p[0], Y - p[1], Z - p[2]]; U = q[0] * side[0] + q[1] * side[1]; W = q[0] * d[0] + q[1] * d[1]; ww = np.clip(np.abs(U) / e['wide'], 0, 1); tilt = .07 * U * (1 if e['at'][0] * side[0] > 0 else -1); hi = e['up'] * (1 - ww ** 2.2) ** .9; lo = e['down'] * (1 - ww ** 2.) ** .9
        zz = q[2] - tilt; al = np.maximum(np.maximum(zz - hi, -zz - lo), np.abs(U) - e['wide']); ball = np.sqrt(q[0] ** 2 + q[1] ** 2 + q[2] ** 2) - e['r']; carve(np.maximum(al, -W + .1), .07); carve(ball - .03, .04)
        fold = np.sqrt((zz - hi - .36 + .1 * ww) ** 2 + (F.D / K + .02) ** 2) - .05; carve(np.where((np.abs(U) < e['wide'] * 1.1) & (W > 0) & (np.abs(zz) < 2), fold, 9), .2)
        for j, (dzz, am) in enumerate(((.62, .05),) if n == 0 else ()): bag = np.sqrt((zz + lo + dzz - .25 * ww ** 2) ** 2 + (F.D / K) ** 2) - am; carve(np.where((np.abs(U) < e['wide'] * (1.0 + .1 * j)) & (W > 0) & (np.abs(zz) < 3), bag, 9), .3)
    # the fourth never opened: a lump, with a line in it
    p = around(1, (3.0, -7.3, .1)); B(p + V(0, .35, .1), (1.35, 1.0, 1.0), .8); ln = np.sqrt((Z - p[2] + .1 + .1 * (X - p[0]) ** 2) ** 2 + (F.D / K) ** 2) - .07; carve(np.where((np.abs(X - p[0]) < 1.25) & (Y < -4), ln, 9), .16)
    # the smile
    for g, lip, deep, k0 in ((mouth, .30, 3.2, .35), (mouth2, .20, 1.7, .25)):
        zc, o = g(A); on = (Y < 3) & ((A < 0) if g is mouth2 else True)
        for side in (1, -1): zl = zc + side * (o + lip * .8); d = np.sqrt((Z - zl) ** 2 * .8 + (F.D / K + lip * .5) ** 2) - lip * (1.25 if side < 0 else 1); add(np.where((o > .05) & on, d, 9), k0)       # thin lips, pulled tight
        carve(np.where((o > .02) & on, np.maximum(np.abs(Z - zc) - o, -(F.D / K + deep)), 9), .14)
    B((0, -2.4, -6.3), (4.3, 4.7, 2.6), .5, True); B((0, 1.5, -7.), (2.2, 3.2, 2.4), .8, True)                                    # what is behind it
    # the folds a smile makes
    for s in (-1, 1):
        for r, a0, z0, a1, z1, w in ((9, 13, -3.4, 47, -5.4, .2), (9, 47, -5.4, 68, -4.4, .2), (9, 66, -2.6, 74, -5.2, .16)):
            t = np.clip((np.degrees(s * A) - a0) / (a1 - a0), 0, 1); d = np.sqrt((Z - (z0 + (z1 - z0) * t + .55 * np.sin(np.pi * t))) ** 2 + (F.D / K) ** 2) - w * (.35 + .65 * np.sin(np.pi * np.clip(t * .8 + .15, 0, 1))); carve(np.where((t > 0) & (t < 1), d, 9), .5)
        for j in range(3): t = np.clip((np.degrees(s * A) - 41) / 20, 0, 1); d = np.sqrt((Z - (.15 - j * .5 + (.5 - j * .55) * t)) ** 2 + (F.D / K) ** 2) - .05 * (1 - t); carve(np.where((t > 0) & (t < 1), d, 9), .2)
    for j in range(5): w = 34 - 2.5 * j; d = np.sqrt((Z - (3.7 + j * .95 + .22 * np.sin(A * 5 + j * 2) + .5 * np.cos(A * 4))) ** 2 + (F.D / K) ** 2) - .07 * np.clip(1.6 * (1 - np.abs(np.degrees(A) / w) ** 3), .0, 1); carve(np.where(np.abs(np.degrees(A)) < w, d, 9), .3)
    for s in (-1, 1): C((s * .55, -8.9, 1.5), (s * .75, -8.5, 3.0), .06, .03, .3, True)
    # ears.  There are two on its right as well
    for f, s in ((0, 1), (0, -1), (1, -1)):
        u = 1. if f == 0 else .82; R = rot(V(0, 0, 1), s * .46); oo = V(s * 6.75, 1.0, -.6) if f == 0 else V(s * 6.95, 3.5, 1.3); q = lambda a, r, out: oo + R @ V(s * out, -np.cos(a) * r * 1.1 * u, np.sin(a) * r * 1.75 * u)
        B(oo + V(s * .35, .1, 0), (.55, 1.3 * u, 2.2 * u), .7, False, R); ring = [q(a, 1.3 - .12 * max(0, -a), 1.0) for a in np.linspace(-.7, np.pi + 1.0, 26)]
        for a, b in zip(ring, ring[1:]): C(a, b, .26, .26, .5)
        B(oo + R @ V(s * 1.2, -.1, -.3), (.6, .75 * u, 1.15 * u), .4, True, R); B(oo + R @ V(s * .85, -.35 * u, -2.2 * u), (.38, .62, .72), .5); B(oo + R @ V(s * .85, -1.2 * u, -.5), (.38, .36, .55), .4)
    F.whole = whole; return F
HAIR_LINE = lambda x, y, z: z                                 # (see hair)
def hair(h=.0034):
    """combed flat over to one side, with a parting like a ruler; nothing on the front but forehead"""
    F = Field(P(-10, -11, -7), P(10, 13, 14), h); B = lambda c, r, k=1., cut=False: F.ball(P(*c), np.array(r) * K, k * K, cut); B((0, 1.35, 3.7), (7.5, 9.35, 8.0)); B((0, 4.0, -.8), (6.9, 6.7, 4.8), 1.2)
    X, Y, Z = np.meshgrid(*[((F.ax[i] - O[i]) / K).astype(np.float32) for i in range(3)], indexing='ij', sparse=True)
    # the strands: from the parting (on its left, x = 3.4) over the top to the right and back, and down the other side
    u = X - 3.4; comb = Y * .95 + Z * .25 + np.where(u < 0, .35 * u, -.5 * u); g = np.sin(comb * 5.3 + 1.3 * np.sin(comb * 1.7)) * .5 + np.sin(comb * 11.7 + X * .2) * .28; F.D += (g * .11 * K).astype(np.float32)
    F.D += (np.exp(-(u / .3) ** 2) * .55 * K * (Z > 5) * (Y < 5)).astype(np.float32)                                          # the parting
    line = np.where(X > 3.4, -3.4 - .5 * (X - 3.4), -5.7 + .018 * (X + 2.) ** 2) + np.maximum(0, 7.2 - Z) * .62 + np.maximum(0, .8 - Z) * 1.0    # how far to the front it grows
    low = np.where(Y > 3.4, -5.6, 1.6)
    cut = np.maximum(line - Y, 0) * K * .7; F.D = np.maximum(F.D, (line - Y).astype(np.float32) * K * .55); F.D = np.maximum(F.D, (-3.3 - Z + np.maximum(0, 3.0 - Y) * .9).astype(np.float32) * K * .6); F.noise(.012, .0009, 3); return F
def teeth(F):
    """lots of small ones, two rows behind each other and not quite the same.  Each: middle, half its size, how it is turned, whether it is on the jaw"""
    out = []; g = np.random.default_rng(7); rr = np.arange(3, 12, .04)
    def face(a, z): d = F.at(np.array([P(np.sin(a) * q, -np.cos(a) * q - .2, z) for q in rr])); k = np.flatnonzero(d < 0); return rr[k[-1]] if len(k) else 8.
    for which, deep, n, arc, a0 in ((0, .95, 30, 126, -63), (0, 1.75, 27, 120, -60), (1, .6, 12, 42, -83)):
        for low in (0, 1):
            m = n - (3 if low else 0)
            for i in range(m):
                a = np.radians(a0 + arc * (i + .5) / m); z, o = (mouth, mouth2)[which](a); mid = abs(i + .5 - m / 2) / (m / 2)
                R = face(a, z + o + .75) if which == 0 else face(a, z + o + .5); R = min(R, 8.9 - 1.2 * mid) if which == 0 else R; r = R - deep; w = np.radians(arc) * r / m / 2 * .97; h = ((.66 if low else .82) - .2 * mid) * g.uniform(.9, 1.1) * (1 if which == 0 else .55)
                bite = -.18 + g.uniform(-.05, .05); c = P(np.sin(a) * r, -np.cos(a) * r - .2, z + bite + (-h if low else h)); out.append(dict(c=c, s=np.array([w, .24, h]) * K, R=rot(V(0, 0, 1), a + g.uniform(-.07, .07)) @ rot(V(0, 1, 0), g.uniform(-.05, .05)), low=low, which=which, deep=deep))
    return out
def tooth(t):                                                 # a little wider where it bites, and round
    o = []; f = []; lv = ((-1, .74, .7), (.35, 1., .95), (1., .86, .45)); m = 6
    for z, a, b in lv: o += [(np.sign(np.cos(q)) * abs(np.cos(q)) ** .55 * a, np.sin(q) * b, z) for q in np.arange(m) * 2 * np.pi / m]
    for i in range(len(lv) - 1): f += [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for j in range(m)]
    f.append(tuple(range((len(lv) - 1) * m, len(lv) * m))); v = np.array(o) * t['s']
    if not t['low']: v[:, 2] *= -1; f = [q[::-1] for q in f]
    return v @ t['R'].T + t['c'], f
