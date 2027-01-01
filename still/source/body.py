# the rest of it: arms, hands, clothes.  Every piece is one solid (field.py) with a name, a colour of its own (paint.py) and the bones it may hang on (skin.py)
import numpy as np
from field import *
from bones import *
lerp = lambda a, b, t: np.asarray(a) * (1 - t) + np.asarray(b) * t
def hand(F, W, d, n, a, L, size=1., num=4, spread=.30, curl=(.25, .45, .35), seed=1, thumb=True, fork=(), palm=None, fat=1., nails=None, wide=None):
    """W: wrist, d: along, n: the way the palm looks, a: across, towards the thumb, L: how long each of the three parts of a finger is"""
    g = np.random.default_rng(seed); s = size; pl = palm or .095 * s; w = (wide or .036 * s * (num / 4) ** .8); base = []
    for i in range(num):
        u = (i - (num - 1) / 2) / max(1, (num - 1) / 2); k = W + d * pl * (1 - .09 * u * u) - a * u * w; base.append((k, u)); F.cone(W + d * .012 * s - a * u * w * .55, k, .0135 * s * fat, .0115 * s * fat, .016 * s, flat=(n, 1.15)); F.cone(W + d * .01 * s - a * u * w * .45 - n * .0105 * s, k - n * .008 * s, .0024 * s, .0034 * s, .006 * s)
    F.ball(W + d * pl * .55 + n * .002 * s, (.026 * s * fat, w * 1.02, pl * .56), .016 * s, R=np.stack([n, a, d], 1)); F.ball(W + d * pl * .45 + n * (.030 + .026 * fat) * s, (.034 * s, w * .7, pl * .42), .012 * s, True, R=np.stack([n, a, d], 1))      # hollow, from outside: it must not break through the skin
    for i, (k, u) in enumerate(base):
        ln = 1 - .17 * u * u + g.uniform(-.06, .06); da = nz(d - a * u * spread); q = [k]; c = 0.
        for j in range(3): c += curl[j] * g.uniform(.75, 1.25); q.append(q[-1] + nz(da * np.cos(c) + n * np.sin(c)) * L[j] * ln)
        rr = np.array([.0098, .0088, .0080, .0066]) * s * fat
        for j in range(3): F.cone(q[j], q[j + 1], rr[j], rr[j + 1], .006 * s); F.ball(q[j], rr[j] * (1.05 if j else 1.16), .008 * s)
        if nails is not None: nails.append((q[3], nz(q[3] - q[2]), n, rr[3]))
        if i in fork:                                         # printed twice, like the rest of this side
            o = nz(n * -.5 + a * .75); z = [q[1], q[1] + nz(nz(q[2] - q[1]) + o * .42) * L[1] * ln * .92]; z.append(z[1] + nz(nz(q[3] - q[2]) + o * .25) * L[2] * ln)
            for j in range(2): F.cone(z[j], z[j + 1], rr[j + 1], rr[j + 2], .006 * s); F.ball(z[j], rr[j + 1] * 1.12, .005 * s)
            if nails is not None: nails.append((z[2], nz(z[2] - z[1]), n, rr[3]))
    if thumb:
        b = W + d * .022 * s + a * w * .62; m = b + nz(d * .62 + a * .72 + n * .25) * .045 * s; e = m + nz(d * .8 + a * .45 + n * .2) * .034 * s; t = e + nz(d * .92 + a * .15 + n * .3) * .030 * s
        F.cone(b, m, .0165 * s * fat, .0115 * s * fat, .016 * s); F.cone(m, e, .0108 * s * fat, .0092 * s * fat, .005 * s); F.ball(m, .0122 * s * fat, .006 * s); F.cone(e, t, .0095 * s * fat, .0078 * s * fat, .005 * s); F.ball(e, .0104 * s * fat, .005 * s)
        if nails is not None: nails.append((t, nz(t - e), nz(n + a), .0066 * s))
def limb(F, pts, r, k=.03):                                   # a bare arm: two bones, a muscle, the elbow
    F.line(pts, r, k)
def side(pts, i, palm): return handframe(pts, i, palm)
NAILS = []
def skin():
    """everything of it that is bare, but for the head"""
    out = {}; lo = lambda P: np.min(P, 0) - .09; hi = lambda P: np.max(P, 0) + .09
    # the long arm.  Out of the torn sleeve, two elbows, and a hand that goes all the way round a head
    a = ARML; F = Field(np.minimum(lo(a[1:]), V(9, -.36, 9)), np.maximum(hi(a[1:]) + .04, V(-9, .27, -9)), .0042); e1, e2, w = a[1], a[2], a[3]; u1, u2, u3 = nz(a[1] - a[0]), nz(e2 - e1), nz(w - e2)
    F.line([a[0] + u1 * .30, e1 - u1 * .03, e1 + u2 * .1, e1 + u2 * .32, e2 - u2 * .03], [.050, .045, .045, .040, .037], .03); F.ball(e1 + V(0, .026, 0), (.024, .026, .04), .03)
    F.line([e2, e2 + u3 * .12, e2 + u3 * .34, w - u3 * .03, w + u3 * .02], [.040, .044, .036, .026, .029], .025); F.ball(e2 + V(0, .024, 0), (.023, .024, .038), .03)
    for s in (-1, 1): F.cone(e2 + u3 * .08 + V(0, -.03, 0) + LN * .012 * s, w + V(0, -.018, 0) + LN * .008 * s, .008, .006, .012)                # tendons
    hand(F, w, LD, LN, -V(0, 1, 0), (.190, .125, .085), 2.15, 6, .17, (.10, .12, .10), 4, False, (), .20, .92, NAILS, .082)
    b, m, t = THUMB; F.cone(b, m, .030, .022, .03); F.ball(m, .0235, .01); F.cone(m, t, .0205, .0125, .01); NAILS.append((t, nz(t - m), LN, .0125))
    b = w + LD * .05 + V(0, 1, 0) * .060; m = b + nz(LD * .6 + V(0, .8, 0)) * .075; t = m + nz(LD * .9 + V(0, .3, 0) + LN * .2) * .07; F.cone(b, m, .025, .018, .025); F.ball(m, .020, .01); F.cone(m, t, .0175, .011, .01); NAILS.append((t, nz(t - m), LN, .011))       # and one on the other side
    F.noise(.05, .0006, 2); out['long'] = F
    # the right arm, and the same again out of its elbow
    a = ARMR; F = Field(np.minimum(lo(a[1:]), lo(EXTRA)) - .04, np.maximum(hi(a[1:]), hi(EXTRA)) + .03, .0038); e, w = a[1], a[2]; d = nz(w - e); pd = nz(a[3] - w)
    F.line([e - d * .04, e + d * .09, e + d * .26, w - d * .02, w + d * .015], [.042, .044, .035, .0235, .026], .025); x = EXTRA; d2 = nz(x[1] - x[0]); F.line([x[0] - d2 * .03, x[0] + d2 * .08, x[0] + d2 * .24, x[1] - d2 * .02, x[1] + d2 * .012], [.034, .038, .031, .021, .023], .025)
    _, hd, hn, ha = handframe(a, 2, V(1, 0, -.6)); hand(F, w, hd, hn, V(0, -1, 0), (.066, .046, .033), 1.34, 4, .26, (.18, .35, .3), 2, True, (1, 3), .125, .92, NAILS)
    _, hd, hn, ha = handframe(x, 1, V(.2, .35, -1)); hand(F, x[1], hd, hn, nz(np.cross(hd, hn)), (.064, .044, .032), 1.25, 5, .42, (.05, .3, .35), 3, True, (), .115, .88, NAILS)
    F.noise(.05, .0005, 3); out['right'] = F
    # out of its ribs: a smaller arm, somebody else's
    x = RIB; F = Field(lo(x) - .05, hi(x) + .05, .0034); d1, d2 = nz(x[1] - x[0]), nz(x[2] - x[1]); F.line([x[0], x[0] + d1 * .15, x[1]], [.036, .034, .030], .02); F.ball(x[1] + V(.014, -.004, -.006), .025, .015); F.line([x[1], x[1] + d2 * .08, x[1] + d2 * .2, x[2]], [.030, .031, .024, .0185], .02)
    _, hd, hn, ha = handframe(x, 2, V(-.2, .6, -1)); hand(F, x[2], hd, hn, -nz(np.cross(hd, hn)), (.058, .040, .029), 1.12, 4, .40, (.02, .25, .35), 5, True, (), .10, .82, NAILS); out['rib'] = F
    # out of its collar: one that holds on to the knot of its tie
    x = COLLAR; F = Field(lo(x) - .03, hi(x) + .03, .0026); d1 = nz(x[1] - x[0]); F.line([x[0] - d1 * .05, x[0], x[1]], [.024, .021, .017], .012); _, hd, hn, ha = handframe([x[1], x[2]], 0, V(-.1, .9, -.35)); hand(F, x[1], hd, hn, nz(np.cross(hd, hn)), (.034, .030, .022), .86, 4, .22, (.25, .75, .75), 6, True, (), .052, .9, NAILS); out['collar'] = F
    return out
def folds(F, seed, amp, along=2, size=.05):                   # cloth: long soft creases
    st = [1., 1., 1.]; st[along] = 2.6; F.noise(size, amp, seed, st); st[along] = .45; F.noise(size * 1.5, amp * .8, seed + 1, st)
def shirt():
    out = {}; F = Field(V(-.60, -.28, 1.02), V(.68, .28, 2.36), .0062)
    for s in (-1, 1):
        F.cone(V(s * .060, .01, 1.40), V(s * .055, .015, 1.60), .112, .108, .05, flat=(V(0, 1, 0), 1.08)); F.cone(V(s * .055, .015, 1.60), V(s * .100, .005, 1.95), .112, .132, .06, flat=(V(0, 1, 0), 1.06)); F.cone(V(s * .10, .005, 1.95), V(s * .215, .012, 2.085), .125, .080, .07)
        F.cone(V(s * .215, .012, 2.085), V(s * .05, .012, 2.17), .070, .095, .06); F.ball(V(s * .085, .075, 1.98), (.09, .05, .13), .05)                                  # shoulder, shoulder blade
    F.ball(V(0, -.095, 1.70), (.10, .06, .12), .05, True)                                                                                                       # thin: the belly goes in
    F.cone(V(0, .012, 1.42), V(0, .012, 1.475), .160, .146, .03, flat=(V(0, 1, 0), 1.30))                                                                                # where it hangs over the belt
    # the sleeves: the left one is torn off above its first elbow, the right one is rolled up
    u = nz(ARML[1] - ARML[0]); F.line([ARML[0] - u * .03, ARML[0] + u * .12, ARML[0] + u * .37], [.080, .074, .071], .05); u2 = nz(ARMR[1] - ARMR[0]); u3 = nz(ARMR[2] - ARMR[1]); e = ARMR[1]
    F.line([ARMR[0] - u2 * .03, ARMR[0] + u2 * .15, e - u2 * .02], [.080, .074, .064], .05); F.line([e, e + u3 * .10], [.064, .058], .03); F.cone(e + u3 * .095, e + u3 * .145, .0645, .063, .008)
    F.cone(V(0, .012, 1.50), V(0, .018, 1.10), .150, .190, .04, flat=(V(0, 1, 0), 1.22)); F.cone(V(.0, -.30, 1.22), V(0, -.24, .98), .015, .10, .03, True); F.cone(V(0, .02, 1.06), V(0, .02, .98), .22, .22, .01, True)                   # the skirt of the jacket, open in front
    folds(F, 11, .0011, 2, .085)
    x, y, z = [(F.ax[i]).reshape([-1 if j == i else 1 for j in range(3)]) for i in range(3)]; F.D += .0014 * np.sin((z - 1.42) * 78 + 9 * x + 2 * np.sin(x * 21)) * np.exp(-((z - 1.52) / .07) ** 2) + .0016 * np.sin((z * .8 + np.abs(x) * .9) * 70 + 3 * np.sin(y * 20)) * np.exp(-((np.abs(x) - .24) / .07) ** 2) * (z > 1.8)
    F.D = F.D.astype(np.float32)
    # hollow where a sleeve ends, and torn open where the others come out
    F.cone(ARML[0] + u * .28, ARML[0] + u * .55, .060, .082, .004, True); F.cone(e + u3 * .10, e + u3 * .20, .052, .052, .004, True)
    rg = np.random.default_rng(4)
    for k in range(13): a = k * 2 * np.pi / 13; v = V(0, 1, 0) * np.cos(a) + np.cross(u, V(0, 1, 0)) * np.sin(a); c = ARML[0] + u * (.385 + rg.uniform(-.045, .01)) + v * .074; F.cone(c, c + u * .09, .004, .020, .006, True)                # rags
    d = nz(RIB[1] - RIB[0]); F.ball(RIB[0] + d * .05, (.050, .050, .058), .012, True); d = nz(EXTRA[1] - EXTRA[0]); F.ball(EXTRA[0] + d * .06, (.046, .05, .046), .01, True)
    # the neck hole, and the collar round it
    F.cone(V(0, .012, 2.262), V(0, .0, 2.46), .070, .085, .01, True)
    for k in range(90):
        a = -np.pi / 2 + .16 + k / 89 * (2 * np.pi - .32); p = V(np.cos(a) * .084, np.sin(a) * .082 + .006, 2.222 + .018 * np.sin(a)); F.cone(p, p + V(np.cos(a) * -.004, np.sin(a) * -.004, .052), .0066, .0056, .006); F.cone(p + V(0, 0, .05), p + V(np.cos(a) * .022, np.sin(a) * .022, .004), .005, .005, .004)
    for s in (-1, 1):
        for q in np.linspace(0, 1, 16): F.cone(V(s * (.018 + .055 * q), -.083 + .016 * q * q, 2.272), V(s * (.046 + .050 * q), -.118 + .030 * q, 2.165 + .045 * q), .0052, .0045, .004)     # its points
    out['shirt'] = F
    # one side of it hangs out of the trousers
    F = Field(V(-.02, -.24, 1.10), V(.28, .26, 1.50), .0062)
    for k in range(64): a = -1.9 + k / 63 * 2.75; c, s_ = np.cos(a), np.sin(a); low = 1.20 + .035 * np.sin(k * .17) + .012 * np.cos(k * .6); F.cone(V(c * .168 + .0, s_ * .132 + .01, 1.43), V(c * .205, s_ * .165 + .01, low), .0085, .0065, .012)
    folds(F, 31, .0030, 2, .03); out['tail'] = F
    return out
def trousers():
    F = Field(V(-.40, -.25, .03), V(.40, .28, 1.50), .0066)
    for s, L in ((1, LEGL), (-1, LEGR)):
        h, k, a = L[0], L[1], L[2]; F.line([h + V(-s * .02, 0, .04), lerp(h, k, .35), k + V(0, .006, .03)], [.104, .088, .068], .05); F.line([k + V(0, .006, .03), lerp(k, a, .4), a + (k - a) * .10 + V(0, 0, 0)], [.068, .066, .072], .04)
        f = -1 if s > 0 else 1; c = a + V(0, .0, .03); F.cone(lerp(k, a, .78), c, .072, .080, .02)
        for q, w in ((lerp(h, k, .5), .010), (lerp(k, a, .45), .010)): F.cone(lerp(h, k, .25) + V(0, -.095, 0), k + V(0, -.072, 0), .006, .006, .012); F.cone(k + V(0, -.072, 0), a + V(0, -.072, .08), .006, .006, .012)                              # the crease
    F.cone(V(0, .015, 1.26), V(0, .015, 1.395), .160, .150, .05, flat=(V(0, 1, 0), 1.28)); F.cone(V(0, .015, 1.39), V(0, .015, 1.422), .158, .156, .01, flat=(V(0, 1, 0), 1.25)); F.cone(V(0, .03, 1.17), V(0, .03, 1.24), .10, .12, .05)
    folds(F, 41, .0011, 2, .09); x, y, z = [(F.ax[i]).reshape([-1 if j == i else 1 for j in range(3)]) for i in range(3)]
    F.D += (.0016 * np.sin(z * 95 + 5 * x + 3 * np.sin(y * 24 + x * 9)) * (np.exp(-((z - .72) / .08) ** 2) + 1.25 * np.exp(-((z - .19) / .09) ** 2)) + .0016 * np.sin((z + np.abs(x) * 1.1) * 85) * np.exp(-((z - 1.19) / .06) ** 2)).astype(np.float32)
    for L in (LEGL, LEGR): a = L[2]; F.cone(a + V(0, 0, -.10), a + V(0, 0, .035), .063, .060, .006, True)
    G = Field(V(-.22, -.20, 1.36), V(.22, .20, 1.47), .004); G.cone(V(0, .013, 1.404), V(0, .013, 1.428), .168, .168, .004, flat=(V(0, 1, 0), 1.235)); x, y, z = [(G.ax[i]).reshape([-1 if j == i else 1 for j in range(3)]) for i in range(3)]; G.D = np.maximum(G.D, np.abs(z - 1.416).astype(np.float32) - .018); G.box(V(.004, -.130, 1.416), (.027, .008, .022), .004, .002); G.box(V(.004, -.138, 1.416), (.017, .008, .012), .003, .002, True)
    return {'trousers': F, 'belt': G}
def shoes():
    out = {}
    for s, L, n in ((1, LEGL, 'shoeL'), (-1, LEGR, 'shoeR')):
        a, t = L[2], L[3]; d = nz(V(t[0] - a[0], t[1] - a[1], 0)); q = V(-d[1], d[0], 0); g = lambda x, y, z: V(a[0], a[1], 0) + d * x + q * y + V(0, 0, z); F = Field(V(a[0] - .17, min(a[1], t[1]) - .17, -.005), V(a[0] + .17, max(a[1], t[1]) + .17, .22), .0046)
        F.cone(g(-.045, 0, .060), g(.06, 0, .058), .050, .050, .03); F.cone(g(.06, 0, .052), g(.175, .004, .042), .049, .050, .03, flat=(V(0, 0, 1), 1.15)); F.ball(g(.225, .003, .038), (.055, .047, .036), .02); F.cone(g(-.02, 0, .07), a + V(0, 0, .06), .046, .047, .03); F.cone(g(.02, 0, .10), g(.10, 0, .085), .030, .026, .02)
        R = np.stack([d, q, V(0, 0, 1)], 1); F.box(g(.085, .002, .012), (.185, .049, .012), .010, .006, R=R); F.box(g(-.055, 0, .016), (.045, .046, .017), .008, .004, R=R)                          # the sole, the heel
        for j in range(4): F.cone(g(.045 + .022 * j, -.026, .104 - .006 * j), g(.045 + .022 * j, .026, .104 - .006 * j), .0035, .0035, .002)
        x, y, z = [(F.ax[i]).reshape([-1 if j == i else 1 for j in range(3)]) for i in range(3)]; F.D = np.maximum(F.D, (.002 - z).astype(np.float32)); F.noise(.03, .0008, 8); out[n] = F
    return out
def tie():
    F = Field(V(-.07, -.30, .90), V(.08, -.09, 2.24), .0044); w = [.019, .024, .029, .034, .036]; p = [V(0, -.126, 2.155), V(0, -.158, 2.08)] + TIE[1:]
    # in front of the shirt: how far that sticks out is measured in build.py
    for a, b, r0, r1 in zip(p, p[1:], [.014, .020, .026, .031, .036], [.020, .026, .031, .036, .038]): F.cone(a, b, r0, r1, .004, flat=(V(0, 1, 0), 5.))
    F.cone(p[-1], p[-1] + V(0, 0, -.045), .038, .004, .004, flat=(V(0, 1, 0), 5.)); F.cone(V(0, -.118, 2.20), V(0, -.120, 2.160), .021, .013, .004, flat=(V(0, 1, 0), 1.3)); F.noise(.05, .0012, 5, (1, 1, .5)); return {'tie': F}
