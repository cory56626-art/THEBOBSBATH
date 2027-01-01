# What he does when he reaches you, asked for on 2027-01-01: no dropped camera.  He hits you at full sprint, his long hand closes over your head, the other one has you by
# the collar, and you hang in front of a face with nothing in it.  Two short pulls.  Then the head comes off, and you are in it: it looks down at what it was on.
from kill6 import keys, two_ik, nv, arm; from gait5 import *; from shots5 import RUN_T, RUN_L
UP, PULL, PULL2, RIP, LET, FACE, OFF, END = .50, 1.12, 1.42, 1.78, 2.10, 2.62, 3.45, 4.60       # seconds after the touch: at his face / he pulls / again / it is off / he lets the rest drop / he turns you to him / nothing more / he stands there
# where your eyes are, from where he stands: ahead, left, up
LENS = [(-.10, (1.42, .10, 1.52)), (0, (1.42, .10, 1.52)), (.08, (1.52, .08, 1.47)), (.28, (1.26, .03, 1.90)), (UP, (1.12, .0, 2.27)), (.72, (1.10, .0, 2.24)), (PULL, (1.03, .0, 2.23)),
        (PULL + .07, (1.02, -.01, 2.30)), (PULL + .17, (1.03, .0, 2.265)), (PULL2, (1.03, .01, 2.27)), (PULL2 + .07, (1.02, -.01, 2.345)), (PULL2 + .17, (1.03, -.01, 2.30)), (RIP - .09, (1.06, .0, 2.24)), (RIP, (1.00, -.02, 2.34)),
        (RIP + .09, (.80, -.16, 2.58)), (RIP + .20, (.80, -.20, 2.66)), (RIP + .34, (.82, -.20, 2.63)), (FACE, (.84, -.19, 2.63)), (FACE + .36, (1.02, .0, 2.50)), (OFF, (.93, .0, 2.49)), (OFF + .5, (.93, -.03, 2.46)), (9, (.93, -.03, 2.46))]
lens = lambda u: keys(u, LENS)
# the rest of you: the middle of your chest, until he lets go
BODY = lambda u: lens(np.minimum(u, RIP - .09)) + np.array([.06, 0, -.70])
def facing(r, sg, want, start):                               # how far to turn the hand so that its palm faces that way
    sh, e, cu, tw = r.arm[sg]; rd = nz(chain_loc(sg)); o = np.zeros(len(r.t)); last = start
    for i in range(len(o)):
        e1, e2, e3 = e[0][i], e[1][i], e[2][i]; R1 = mr(rd, e1); R2 = mr(R1 @ rd, e2) @ R1; R3 = mr(R2 @ rd, e3) @ R2; a = R3 @ PALM[sg]; w = want[i] - e3 * (want[i] @ e3); a = a - e3 * (a @ e3); g = np.arctan2(np.cross(a, w) @ e3, a @ w) * sg; last = last + (g - last + np.pi) % PI2 - np.pi; o[i] = last
    return o
class Rip(Run):
    def __init__(s, X, v, after=1.2):
        T = np.concatenate([RUN_T + RUN_L * k for k in (-1, 0, 1)]) - 1.69; T = T[T > -1.7]; k = int(np.searchsorted(T, 2.6)); T = T[:k + 2] / X
        super().__init__(T, -.2, T[k] + END + after, stop=k, v=v, seed=8, first=1); s.t0 = T[k]; P = s.P; u = s.u = s.t - s.t0; xs = s.xs
        b = lambda n, K, a=.0, c=.30: P.__setitem__(n, P[n] + (np.radians(keys(u, K)[:, 0]) - P[n]) * ss((u - a) / c))
        P['z'] = P['z'] + (keys(u, [(0, 1.40), (.10, 1.28), (.28, 1.30), (UP, 1.34), (PULL, 1.31), (PULL + .07, 1.35), (PULL2, 1.31), (PULL2 + .07, 1.35), (RIP - .09, 1.28), (RIP + .09, 1.56), (RIP + .3, 1.50), (FACE, 1.47), (OFF, 1.44), (END, 1.49), (9, 1.49)])[:, 0] - P['z']) * ss(u / .15)
        P['x'] = P['x'] + keys(u, [(0, 0.), (UP, -.02), (RIP - .09, .03), (RIP + .1, -.09), (FACE, -.05), (END, 0.), (9, 0.)])[:, 0] * ss(u / .3)
        b('p0', [(0, 24), (.12, 30), (UP, 14), (PULL, 16), (PULL + .07, 10), (PULL2, 16), (PULL2 + .07, 9), (RIP - .09, 21), (RIP + .08, -6), (RIP + .3, 2), (FACE, 7), (OFF, 9), (END, 3), (9, 3)])
        b('p1', [(0, 40), (.12, 46), (UP, 34), (PULL, 37), (PULL + .07, 29), (PULL2, 37), (PULL2 + .07, 28), (RIP - .09, 42), (RIP + .08, -4), (RIP + .3, 9), (FACE, 18), (OFF, 24), (END, 8), (9, 7)])
        b('p2', [(0, 55), (.12, 58), (UP, 50), (PULL, 58), (PULL + .07, 44), (PULL2, 58), (PULL2 + .07, 40), (RIP - .09, 66), (RIP + .08, 6), (RIP + .3, 22), (FACE, 36), (OFF, 44), (END, 19), (9, 18)])
        b('np', [(0, 64), (UP, 62), (PULL, 72), (PULL + .07, 60), (PULL2, 70), (RIP - .09, 78), (RIP + .1, 30), (FACE, 48), (OFF, 58), (END, 26), (9, 25)])
        b('nr', [(0, 24), (UP, 26), (.80, 10), (PULL, -18), (RIP - .09, -24), (RIP + .1, 20), (FACE, 30), (OFF, -16), (END, 44), (9, 46)])
        b('syaw', [(0, -5), (UP, -4), (PULL, -6), (PULL + .07, 4), (PULL2, -6), (PULL2 + .07, 6), (RIP - .09, -12), (RIP + .09, 24), (RIP + .3, 15), (FACE, 9), (OFF, 2), (END, -3), (9, -3)]); b('pyaw', [(0, 0), (RIP - .09, -3), (RIP + .1, 8), (FACE, 2), (9, 0)]); b('proll', [(0, 0), (9, 0)])
        for q, k_ in (('r0', 1), ('r1', 1.6), ('r2', 2.2)): b(q, [(0, 0), (RIP - .09, -1.5 * k_), (RIP + .09, 4.5 * k_), (RIP + .34, 2.5 * k_), (FACE, 1.5 * k_), (OFF, 0), (9, 0)])
        # feet: he braces himself for it, one behind
        for sg in (1, -1):
            a = s.an[sg]; pt = s.pit[sg]; f0 = np.array([xs + (.10 if sg > 0 else 0.), .16 if sg > 0 else -.115]); wide = np.array([xs + (.24 if sg > 0 else -.34), .24 if sg > 0 else -.24]); c0 = PULL - .34 if sg < 0 else PULL - .16
            w = ss((u - c0) / .20); m = u > c0 - .05; pos = f0 + (wide - f0) * w[:, None]; pit = D(20) * w * (sg < 0) * (1 - .6 * ss((u - FACE) / .5)); g_ = lay(pos[:, 0], pos[:, 1], pit); g_[:, 2] += .12 * np.sin(np.pi * np.clip((u - c0) / .20, 0, 1)); a[m] = g_[m]; pt[m] = pit[m]; s.an[sg], s.pit[sg] = a, pt
        s.build(); o = np.array([xs, 0, 0]); c = lens(u); n = len(u); cst = lambda *v: np.tile(np.array(v, float), (n, 1)); mixv = lambda a, b_, w: a * (1 - w)[:, None] + b_ * w[:, None]
        # the long hand: flat on your face as he hits you, then over the top of your head, seven fingers down the side of it
        top = ss((u - .20) / .34); drop = ss((u - OFF - .25) / .22)
        hr = mixv(c + cst(-.44, -.16, .02), c + cst(-.15, -.235, .265), top) + np.stack([-.10, -.34, .02], -1) * np.sin(np.pi * np.clip((u - .20) / .34, 0, 1))[:, None]; dr = mixv(nv(cst(.95, .22, .16)), nv(cst(.16, .93, .10)), top); cr = D(8) * (1 - top) + D(47) * top; tr = D(60) * (1 - top)
        end = keys(u, [(0, (.50, -.50, 1.30)), (9, (.50, -.50, 1.30))]); w = ss((u - OFF - .32) / .75); hr = mixv(hr, end, w); dr = nv(mixv(dr, nv(cst(.25, -.05, -.97)), w)); cr = cr * (1 - drop) + D(8) * drop; tr = tr * (1 - w) + D(20) * w
        arm(s, -1, ss((u + .02) / .15), hr + o, dr, nv(mixv(mixv(cst(-.30, -.90, -.55), cst(-.15, -1., .62), top), cst(-.30, -1., -.45), ss((u - RIP) / .2))), cr, tr)
        sh, e, cu, tw = s.arm[-1]; q = facing(s, -1, cst(.22, .10, -.97), D(30)); s.arm[-1] = (sh, e, cu, tw * (1 - top * (1 - w)) + q * top * (1 - w))
        # the other one has you by the collar, and pushes down while this one pulls up
        q = BODY(u); col = ss((u - .12) / .30); let = ss((u - LET) / .13); push = np.exp(-((u - PULL - .07) / .06) ** 2) + np.exp(-((u - PULL2 - .07) / .06) ** 2) + 2.2 * ss((u - RIP + .02) / .09)
        hl = mixv(c + cst(-.44, .30, -.10), q + cst(-.34, .10, .33), col); hl[:, 2] -= .03 * push; dl = mixv(nv(cst(.93, -.28, .24)), nv(cst(.96, -.20, -.10)), col); w = ss((u - LET - .10) / .55); hl = mixv(hl, cst(.34, .50, 1.42), w); dl = nv(mixv(dl, nv(cst(.35, .05, -.93)), w))
        arm(s, 1, ss((u + .02) / .15), hl + o, dl, nv(cst(-.30, .8, -.75)), D(12) * (1 - col) + D(42) * col * (1 - let) + D(10) * let, D(50) * (1 - col) + D(64) * col * (1 - w) + D(14) * w); s.L = lens
    def look(s, u):                                            # he looks at you, and after that at nothing
        L = lens(np.array([u]))[0]; w = float(ss((u - OFF - .2) / .7)); return V(s.xs, 0, 0) + L * (1 - w) + V(20, 3., 1.4) * w
