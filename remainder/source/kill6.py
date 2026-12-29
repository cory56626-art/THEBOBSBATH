# What he does when he reaches you.  Hits you at full sprint, rips you off the floor up to his face, holds you there without a sound,
# drives you into the floor, finds the camera with his head, takes your leg, turns round.  Then the drag: his run with one arm behind him.
from gait5 import *; from gait7 import Run7; from shots5 import RUN_T, RUN_L; from scipy.interpolate import PchipInterpolator
UP, STILL, SLAM, TURN, GO = .72, 1.62, 2.00, 3.22, 3.62       # seconds after the touch: at his face / the wind-up / the floor / he turns / he runs
def keys(u, K):                                               # through these moments, no overshoot
    t = [k[0] for k in K]; return np.stack([PchipInterpolator(t, [np.atleast_1d(k[1])[i] for k in K])(np.clip(u, t[0], t[-1])) for i in range(len(np.atleast_1d(K[0][1])))], -1)
# where the camera is, from where he stands: ahead, left, up
LENS = [(-.10, (1.42, .10, 1.52)), (0, (1.42, .10, 1.52)), (.09, (1.56, .08, 1.47)), (.34, (1.34, .04, 1.78)), (.62, (1.06, .0, 2.44)), (UP, (1.02, .0, 2.53)), (.95, (1.05, .0, 2.48)), (1.45, (.93, .0, 2.50)), (STILL, (.88, .0, 2.50)), (1.80, (.84, .0, 2.76)), (1.87, (1.20, .0, 2.60)), (1.935, (1.62, .0, 1.62)), (SLAM, (1.28, .0, .12)), (9, (1.28, .0, .12))]
lens = lambda u: keys(u, LENS)
def two_ik(sh, w, l1, l2, pole):                              # many moments at once
    d = w - sh; L = np.linalg.norm(d, axis=1, keepdims=True); m = (l1 + l2) * .995; w = np.where(L > m, sh + d * (m / np.maximum(L, 1e-6)), w); d = w - sh; L = np.minimum(L, m); u = d / L; x = (l1 * l1 - l2 * l2 + L * L) / (2 * L); h = np.sqrt(np.maximum(1e-6, l1 * l1 - x * x)); po = pole - u * (pole * u).sum(1, keepdims=True); po /= np.linalg.norm(po, axis=1, keepdims=True); el = sh + u * x + po * h; return el, w
nv = lambda v: v / np.linalg.norm(v, axis=-1, keepdims=True)
def arm(r, sg, on, w, hand, pole, curl, twist):               # takes one arm over: on 0..1, wrist, which way the hand points, elbow, how closed, how turned
    sh, e, cu, tw = r.arm[sg]; La = LEN['al' if sg > 0 else 'ar']; el, w = two_ik(sh, w, La[0], La[1], pole); k = on[:, None]; f = [nv(el - sh), nv(w - el), nv(hand)]
    r.arm[sg] = (sh, [nv(a * (1 - k) + b * k) for a, b in zip(e, f)], cu * (1 - on) + curl * on, tw * (1 - on) + twist * on)
def spun(a, v): c, s = np.cos(a), np.sin(a); return np.stack([c * v[:, 0] + s * v[:, 1], -s * v[:, 0] + c * v[:, 1], v[:, 2]], -1)   # a point on the floor, as he sees it once he has turned by a
turned = lambda u: np.pi * ss((u - TURN) / (GO + .02 - TURN))
class Kill(Run):
    def __init__(s, X, v, after=.5):
        T = np.concatenate([RUN_T + RUN_L * k for k in (-1, 0, 1)]) - 1.69; T = T[T > -1.7]; k = int(np.searchsorted(T, 2.6)); T = T[:k + 2] / X
        super().__init__(T, -.2, T[k] + GO + after, stop=k, v=v, seed=8, first=1); s.t0 = T[k]; P = s.P; u = s.u = s.t - s.t0; xs = s.xs
        b = lambda n, K, a=.0, c=.30: P.__setitem__(n, P[n] + (np.radians(keys(u, K)[:, 0]) - P[n]) * ss((u - a) / c))
        P['z'] = P['z'] + (keys(u, [(0, 1.40), (.12, 1.30), (.30, 1.33), (UP, 1.60), (STILL, 1.58), (1.80, 1.63), (SLAM, 1.02), (SLAM + .10, .90), (2.5, .98), (TURN, .98), (GO, 1.36), (5, 1.36)])[:, 0] - P['z']) * ss(u / .15)
        P['x'] = P['x'] + keys(u, [(0, 0.), (.6, -.02), (STILL, -.03), (1.80, -.10), (SLAM, .10), (2.5, .12), (TURN, .06), (GO, 0.), (5, 0.)])[:, 0] * ss(u / .3)
        b('p0', [(0, 24), (.15, 30), (UP, 0), (STILL, 3), (1.80, -9), (SLAM, 48), (2.12, 56), (2.6, 48), (TURN, 46), (GO, 27), (5, 27)])
        b('p1', [(0, 40), (.15, 46), (UP, 3), (STILL, 9), (1.80, -13), (SLAM, 74), (2.12, 82), (2.6, 74), (TURN, 72), (GO, 43), (5, 43)])
        b('p2', [(0, 55), (.15, 58), (UP, 10), (.95, 14), (STILL, 27), (1.80, -4), (SLAM, 98), (2.12, 104), (2.6, 92), (TURN, 90), (GO, 57), (5, 57)])
        b('np', [(0, 64), (UP, 26), (.95, 30), (STILL, 50), (1.80, 30), (SLAM, 92), (2.4, 80), (2.7, 48), (TURN, 46), (GO, 64), (5, 64)])
        b('nr', [(0, 24), (UP, 40), (.95, 38), (1.30, -14), (STILL, -26), (1.80, -8), (SLAM, 0), (2.7, 30), (TURN, 34), (GO, 24), (5, 24)])        # the slow tilt
        b('syaw', [(0, -5), (UP, 0), (1.80, 0), (SLAM, 0), (2.7, 10), (TURN, 16), (GO, -9), (5, -9)]); b('pyaw', [(0, 0), (5, 0)]); b('proll', [(0, 0), (2.7, 4), (GO, 0), (5, 0)])
        for q in ('r0', 'r1', 'r2'): b(q, [(0, 0), (2.2, 0), (2.8, 5), (GO, 0), (5, 0)])
        # feet: he stands where he stopped, drops into a wide crouch, and steps round when he turns
        for sg in (1, -1):
            a = s.an[sg]; pt = s.pit[sg]; f0 = np.array([xs + (.10 if sg > 0 else 0.), .16 if sg > 0 else -.115]); wide = np.array([xs + (.30 if sg > 0 else -.12), .27 if sg > 0 else -.24]); end = np.array([xs + (.20 if sg > 0 else -.25), .13 * sg])
            q = ss((u - (1.80 if sg > 0 else 1.86)) / .20); m = u > 1.75; pos = f0 + (wide - f0) * q[:, None]; lift = .16 * np.sin(np.pi * np.clip((u - (1.80 if sg > 0 else 1.86)) / .20, 0, 1))
            c0 = TURN + (.0 if sg < 0 else .16); w2 = ss((u - c0) / .22); own = spun(turned(u), np.c_[pos - [xs, 0], 0 * u])[:, :2] + [xs, 0]; pos = own * (1 - w2)[:, None] + end * w2[:, None]; lift = lift + .20 * np.sin(np.pi * np.clip((u - c0) / .22, 0, 1))
            pit = D(14) * ss((u - SLAM + .1) / .15) * (1 - ss((u - TURN) / .3)) * (1 if sg < 0 else .3); g_ = lay(pos[:, 0], pos[:, 1], pit); g_[:, 2] += lift; a[m] = g_[m]; pt[m] = pit[m]; s.an[sg], s.pit[sg] = a, pt
        s.build(); o = np.array([xs, 0, 0]); c = lens(u); n = len(u); on = ss((u + .02) / .16); cst = lambda *v: np.tile(np.array(v, float), (n, 1))
        # both hands on you: they come round the camera from both sides, and close in while he looks
        close = ss((u - .95) / .65); ins = 1 - ss((u - 1.62) / .2); near = close * ins; out = ss((u - STILL - .15) / .3)[:, None]; anch = ss((u - SLAM - .30) / .55); go = ss((u - GO + .02) / .2)
        hr = c + np.stack([-.40 + .02 * near, -.31 + .085 * near, -.06 + .02 * near], -1); hl = c + np.stack([-.38 + .02 * near, .30 - .085 * near, -.16 + .10 * near], -1)
        ank = np.array([.50, -.10, .19]); lift = keys(u, [(0, 0), (TURN - .12, 0), (GO, .50), (5, .60)])[:, 0]; wr = (ank + np.array([-.06, 0, .13])) + np.stack([0 * u, 0 * u, lift], -1); w_ = np.r_[0]
        hr = hr * (1 - anch)[:, None] + wr * anch[:, None]; hr = spun(turned(u), hr); hr = hr * (1 - go)[:, None] + cst(*BACK) * go[:, None]
        back = c + np.array([-.20, .22, .20]); la = ss((u - SLAM - .02) / .2); hl = hl * (1 - la)[:, None] + back * la[:, None]; hl = spun(turned(u), hl)
        dr = nv(cst(.93, .26, .22) * (1 - anch)[:, None] + cst(.80, .06, -.50) * anch[:, None]); dl = nv(cst(.93, -.28, .24) * (1 - la)[:, None] + cst(.95, -.10, -.14) * la[:, None]); dr = nv(spun(turned(u), dr) * (1 - go)[:, None] + cst(*HAND) * go[:, None])
        hr[:, 2] = np.maximum(hr[:, 2], .20); hl[:, 2] = np.maximum(hl[:, 2], .20); arm(s, -1, on, hr + o, dr, nv(cst(-.30, -.42, -.95) * (1 - out) + cst(-.25, -1., -.30) * out), D(10) + D(16) * near + D(30) * anch, D(60) * (1 - anch))
        arm(s, 1, on * (1 - ss((u - TURN) / .35)), hl + o, dl, nv(cst(-.30, .42, -.95) * (1 - out) + cst(-.25, 1., -.30) * out), D(12) + D(16) * near, D(50) * (1 - la)); s.L = lens
BACK, HAND = (-.42, -.34, .74), (-.80, -.05, -.60)            # where the hand with your ankle in it is while he runs, and which way it points
class Drag(Run7):
    def __init__(s, X, v, secs):
        T = np.concatenate([RUN_T + RUN_L * k for k in range(-1, 4)]) / X; super().__init__(T, -.2, 2.6 * RUN_L / X, v=v, seed=8, first=1); P = s.P; ph = s.ph; P['syaw'] = P['syaw'] * .55 + D(-20); P['r2'] = P['r2'] + D(3); s.build(); n = len(s.t); c = lambda d: np.cos(PI2 * (ph - d)); base = np.stack([P['x'], 0 * ph, 0 * ph], -1)
        w = base + np.array(BACK) + np.stack([.05 * c(.3), .03 * c(.1), .05 * np.cos(2 * PI2 * (ph - .2))], -1); cst = lambda *v: np.tile(np.array(v, float), (n, 1)); arm(s, -1, np.ones(n), w, nv(cst(*HAND)), nv(cst(-.4, -1., .1)), np.full(n, D(40)), np.zeros(n))
