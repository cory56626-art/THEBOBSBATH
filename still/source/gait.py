# how the Still Life walks, and how the walk turns into a run.  One set of rules for every speed, so nothing has to be cut from one movement to another.
# metres and seconds, -y is forward, +x its left.  Rotations like in pose(): in the world's directions, on top of what the bone hangs on.
import numpy as np
from field import V, nz, rot
import bones as Bn
X, Y, Z = V(1, 0, 0), V(0, 1, 0), V(0, 0, 1); r = lambda a, d: rot(a, np.radians(d)); TAU = 2 * np.pi
SLOW, FAST = 1.45, 8.0                                        # m/s: the first steps (4.3 studs/s) and as fast as it gets (24 studs/s)
P0, ID, PAR = Bn.P0, Bn.ID, Bn.PARENT
ss = lambda x: (lambda q: q * q * (3 - 2 * q))(np.clip(x, 0, 1)); mix = lambda a, b, w: a + (b - a) * w
def how(v): return float(np.clip((v - SLOW) / (FAST - SLOW), 0, 1))
def step(v): s = how(v); return float(np.interp(s, [0, .25, .5, 1], [1.06, 1.46, 1.94, 2.70]))                          # how far one step goes
def duty(v): s = how(v); return float(np.interp(s, [0, .25, .5, 1], [.585, .43, .325, .225]))                              # how much of the time a foot is on the floor
def slerp(A, B, w):
    R = A.T @ B; c = np.clip((np.trace(R) - 1) / 2, -1, 1); a = np.arccos(c)
    if a < 1e-6: return A
    k = V(R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]); n = np.linalg.norm(k)
    return A @ rot(k / n, a * w) if n > 1e-9 else A
def frame(d, f): return Bn.frame(d, f)
R0 = [frame(b['b'] - b['a'], b['f']) for b in Bn.B]
def aim(n, d, f): return frame(np.array(d, float), np.array(f, float)) @ R0[ID[n]].T       # the turn in the world that points a bone that way, its front that way
def thud(p, at=.0, top=.16):                                   # the weight coming down: quick down, slow back up; p = part of the step since the landing
    o = 0.
    for k in range(3): q = p - at + k; o += (q / top) * np.exp(1 - q / top) if q > 0 else 0.
    return o
TH, SH = np.linalg.norm(Bn.LEGL[1] - Bn.LEGL[0]), np.linalg.norm(Bn.LEGL[2] - Bn.LEGL[1])
BALL = .165; HEEL = .07; SOLE = .095
def foot(v, p, back):                                         # p: part of the cycle since this foot came down -> ankle (forward of the hips, up), how far the heel is up (degrees), on the floor?
    s = how(v); S = step(v); T = 2 * S / v; D = duty(v) * (.90 if back else 1); off = mix(46, 60, s) * (.45 if back else 1); up0 = mix(-9, 2, s) * (0 if back else 1)
    reach = D * 2 * S; a = reach * (mix(.415, .36, s) if not back else mix(.47, .45, s)) ; sgn = -1 if back else 1
    def planted(t, th):                                       # the ball (or the heel) stays where it is, the foot rolls over it
        f = a - v * t; q = np.radians(th)
        if th >= 0: bf = f + sgn * BALL; return bf - sgn * (BALL * np.cos(q) - .0 * np.sin(q)) + sgn * (SOLE - .03) * np.sin(q), .03 + (SOLE - .03) * np.cos(q) + BALL * np.sin(q)
        q = -q; hf = f - HEEL; return hf + HEEL * np.cos(q) - SOLE * np.sin(q), SOLE * np.cos(q) + HEEL * np.sin(q)
    def roll(u): return up0 * (1 - ss(u / .16)) + off * ss((u - .50) / .50) ** 1.25
    if p < D: u = p / D; th = roll(u); f, z = planted(p * T, th); return f, z, th, True
    u = (p - D) / (1 - D); Ts = (1 - D) * T; f0, z0 = planted(D * T, off); f1, z1 = planted(0, up0)
    h00, h10, h01, h11 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u, -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
    f = h00 * f0 + h10 * Ts * (-v * mix(.55, .8, s)) + h01 * f1 + h11 * Ts * (-v * mix(.35, .9, s))
    w = u ** mix(1.42, .86, s); H = mix(.215, .50, s) * (.9 if back else 1); z = mix(z0, z1, ss(u * mix(1.5, 1.2, s))) + H * np.sin(np.pi * w) ** mix(1.15, 1.3, s)
    th = mix(off, up0 + mix(6, -4, s), ss(u / mix(.62, .72, s))); th = mix(th, up0, ss((u - .8) / .2)) + mix(0, 34, s) * np.sin(np.pi * np.clip(u / .7, 0, 1)) * (0 if back else 1)
    return f, z, th, False
def leg(hip, ank, out, pole):                                 # where the knee goes
    d = ank - hip; l = np.linalg.norm(d); m = (TH + SH) * .994; q = l if l < m * .93 else m * .93 + m * .07 * (1 - np.exp(-(l - m * .93) / (m * .07))); u = d / l; l = q
    c = (TH * TH + l * l - SH * SH) / (2 * TH * l); p = nz(pole - u * (pole @ u)); k = hip + u * TH * c + p * TH * np.sqrt(max(0, 1 - c * c)); return k, hip + u * l, np.linalg.norm(d) - l
# ---- how it stands
REST = dict(Waist=(5, 0, 0), Chest=(14, 4, 0), Neck=(16, 0, 0), LongUpper=(6, 30, 0), LongMiddle=(-12, 4, 0), LongLower=(-16, 0, 0), LongPalm=(-10, 0, 0), RightUpper=(4, -27, 0), RightLower=(-16, 0, 0), ExtraLower=(24, 0, 0), RibUpper=(30, 0, 0), RibLower=(20, 0, 0))
turned = lambda x=0, y=0, z=0: r(Y, y) @ r(X, x) @ r(Z, z)
HEADUP = r(Y, -13) @ r(X, 9)                                   # the way the head is held: to one side, the face at you
def world(L):                                                 # what hangs on what -> every bone's turn in the world
    W = [None] * Bn.NB
    for i, b in enumerate(Bn.B): q = L.get(b['n'], np.eye(3)); W[i] = q if PAR[i] < 0 else W[PAR[i]] @ q
    return W
def place(L, move):
    G = [None] * Bn.NB
    for i, b in enumerate(Bn.B):
        R = L.get(b['n'], np.eye(3)); A = np.eye(4); A[:3, :3] = R; A[:3, 3] = b['a'] - R @ b['a'] + move.get(b['n'], 0); G[i] = A if PAR[i] < 0 else G[PAR[i]] @ A
    return np.array(G)
REACH = [('Upper', (.20, -.86, -.20), (-1, 0, .1)), ('Middle', (-.16, -.98, .06), (-1, .1, 0)), ('Lower', (-.22, -.93, .22), (-1, .2, 0)), ('Palm', (-.06, -.62, .78), (-1, 0, .05)), ('Fingers', (-.05, -.86, .46), (-1, 0, .1)), ('Tips', (-.02, -.96, -.18), (-1, 0, .1))]
def state(v, ph, go=1., grab=0., jaw=0., look=None, t=0., tie=None):
    # jaw: 0 shut, 1 as far as it drops when it screams
    # v: how fast, ph: part of the cycle since its left foot came down, go: 0 standing .. 1 on its way, grab: the long arm comes up, look: where your eyes are (from under it, metres)
    s = how(v) ; c = lambda a=0., k=1: np.cos(TAU * k * (ph - a)); st = (2 * ph) % 1.; S = step(v)
    wt = thud(st, .0, mix(.17, .22, s)); late = thud(st, .07, mix(.19, .22, s))
    L = {k: turned(*q) for k, q in REST.items()}; lean = mix(0, 21, ss(s * 1.1)) * go
    yaw, sway, drop = -mix(6.5, 10, s) * c(-.01) * go, mix(.060, .030, s) * c(mix(.28, .16, s)) * go, mix(3.2, 3.6, s) * c(mix(.22, .12, s)) * go
    L['Hips'] = r(Z, yaw) @ r(X, lean * .45 + mix(1.5, 2.5, s) * wt * go) @ r(Y, -drop)
    fly = mix(0, .055, ss((s - .15) / .5)); bob = -mix(.050, .085, s) * wt + mix(.018, .05, s)
    h = mix(-.045, -.085, ss(s * 1.3)) * go + bob * go
    F, legs = [], []
    for back, p in ((False, ph % 1.), (True, (ph + .5) % 1.)):
        f, z, th, on = foot(v, p, back); x = (-1 if back else 1) * mix(.205, .105, ss(s * 1.3) * go + .35 * go * (1 - s)); a0 = Bn.LEGR[2] if back else Bn.LEGL[2]
        sd = V(a0[0], a0[1] + (-.10 if back else .07), a0[2]); A = mix(sd, V(x, -f, z), go) if go < 1 else V(x, -f, z); q = (p - duty(v) * (.90 if back else 1)) / (1 - duty(v) * (.90 if back else 1)); F.append((back, A, th * go, on, 0. if on else ss(q / .30) * ss((1 - q) / .42)))      # the last: how free the leg is
    hipj = lambda i: P0[ID[i]] - P0[ID['Hips']]
    lim = []                                                  # the hips come down when a leg that stands would be too short
    for back, A, th, on, free in F:
        j = L['Hips'] @ hipj('BackThigh' if back else 'LeftThigh') + V(sway, 0, 0); d = A - (P0[ID['Hips']] + j); m = (TH + SH) * mix(.985, 1.10, free); hz2 = d[0] ** 2 + d[1] ** 2; lim.append(d[2] + np.sqrt(max(.05, m * m - hz2)))
    k = 60.; h = -np.log(np.exp(-k * h) + sum(np.exp(-k * q) for q in lim)) / k
    move = dict(Hips=V(sway, mix(0, .0, s), h)); hp = P0[ID['Hips']] + move['Hips']; miss = 0.
    for back, A, th, on, free in F:
        n = 'Back' if back else 'Left'; H = hp + L['Hips'] @ hipj(n + 'Thigh'); K, A2, e = leg(H, A, None, L['Hips'] @ V((-.10 if back else .10), -1, 0)); miss = max(miss, abs(e) if on else 0)
        rk, ra = (Bn.LEGR if back else Bn.LEGL)[1:3]; pole = nz(np.cross(np.cross(K - H, A2 - K), K - H)) if np.linalg.norm(np.cross(K - H, A2 - K)) > 1e-4 else V(0, -1, 0); fr = V((-.10 if back else .10), -1, 0)
        sx = nz(np.cross(fr, V(0, 0, -1))); WT = aim(n + 'Thigh', K - H, np.cross(K - H, sx)); WS = aim(n + 'Shin', A2 - K, np.cross(A2 - K, sx)); WF = r(Z, 0) @ r(X, -th if back else th); L[n + 'Thigh'] = L['Hips'].T @ WT; L[n + 'Shin'] = WT.T @ WS; L[n + 'Foot'] = WS.T @ WF
    # the back: what the hips do, the other way round and later; the weight goes through it like a wave
    L['Waist'] = r(Z, -yaw * .75) @ turned(5 + lean * .28 + mix(2.2, 2.6, s) * late * go, drop * .55) ; L['Chest'] = r(Z, -yaw * mix(.55, .95, s)) @ turned(14 + lean * .22 + mix(3.4, 3.0, s) * thud(st, .11, .2) * go, 4 + drop * .5 - mix(2.5, 1.5, s) * c(.30) * go)
    L['Neck'] = turned(16 - lean * .30 + mix(1.6, 1.2, s) * thud(st, .15, .2) * go, 0)
    # the head stays at you, whatever the rest of it does
    W = world(L); neck = W[ID['Neck']]; to = HEADUP @ r(X, mix(2.2, 1.6, s) * thud(st, .19, .17) * go)
    if look is not None:
        e = np.array(look, float) - V(0, -.1, 2.5); a = np.degrees(np.arctan2(e[0], -e[1])); b = np.degrees(np.arctan2(-e[2], np.hypot(e[0], e[1]))); to = r(Z, np.clip(a, -75, 75)) @ r(X, np.clip(b, -12, 34) * .8) @ to
    L['Head'] = neck.T @ slerp(neck @ turned(-24, -13), to, .93); L['Jaw'] = r(X, 18 * jaw); move['Jaw'] = V(0, -.018 * jaw, -.150 * jaw)      # it doesn't swing open on a hinge (then it goes into the neck and nobody sees it): it comes off and drops
    # the long arm: every joint later than the one before, so it swings like something heavy on a rope
    A1, A2, A3 = mix(7, 20, s), mix(6, 15, s), mix(6, 13, s); q = lambda a: c(.0 + a); sw = lambda d: np.cos(TAU * (ph - d))
    L['LongUpper'] = turned(6 + lean * .10 + A1 * sw(.03) * go - 2 * late * go, 30 - 3 * c(.3) * go); L['LongMiddle'] = turned(-12 - mix(0, 22, s) * go + A2 * sw(.14) * go, 4); L['LongLower'] = turned(-16 - mix(0, 18, s) * go + A3 * sw(.24) * go, 0, 0); L['LongPalm'] = turned(-10 + mix(7, 12, s) * sw(.34) * go); L['LongFingers'] = turned(mix(5, 9, s) * sw(.42) * go); L['LongTips'] = turned(mix(5, 9, s) * sw(.50) * go)
    B1, B2 = mix(9, 40, s), mix(5, 16, s)
    L['RightUpper'] = turned(4 + lean * .25 - B1 * sw(.02) * go, -27 + 2.5 * c(.25) * go); L['RightLower'] = turned(-16 - mix(0, 52, ss(s * 1.2)) * go - B2 * sw(.10) * go); L['RightPalm'] = turned(mix(4, 10, s) * sw(.2) * go); L['RightFingers'] = turned(-mix(0, 20, s) * go + 4 * sw(.28) * go)
    if go < 1:                                                # standing there: it breathes, its weight goes from one leg to the other, the fingers don't keep still, and now and then the head gives a tick
        k = 1 - go; w = lambda f, o=0.: np.sin(TAU * (f * t + o)); tick = lambda e, o: max(0., 1 - abs((t + o) % e - .05) / .05); hang = {'LongUpper': (1.0, .0), 'LongMiddle': (1.3, .10), 'LongLower': (1.5, .20), 'LongPalm': (2.2, .30), 'RightUpper': (.8, .1), 'RightLower': (1.2, .2), 'ExtraLower': (1.8, .15), 'RibUpper': (1.4, .2), 'RibLower': (2.0, .3)}
        L['Chest'] = L['Chest'] @ turned(1.3 * w(.23) * k, .7 * w(.09, .3) * k); L['Waist'] = L['Waist'] @ turned(0, .9 * w(.09) * k)
        L['Head'] = L['Head'] @ turned(-.9 * w(.23, -.06) * k, (.8 * w(.11, .2) + 7.5 * tick(5.3, 2.6) - 4 * tick(3.9, .7)) * k, 3 * tick(5.3, 2.52) * k)
        for n, (q, o) in hang.items(): L[n] = L[n] @ turned(q * w(.17, -o) * k, .5 * q * w(.12, -o) * k)
        for i, n in enumerate(('LongFingers', 'LongTips', 'RightFingers', 'ExtraFingers', 'RibFingers', 'CollarFingers')): L[n] = L.get(n, np.eye(3)) @ turned((4.0 * w(.31 + .05 * i, .17 * i) - 11 * tick(3.1 + .7 * i, .9 * i)) * k)
    if grab > 0:
        W = world(L); up = W[ID['Chest']]; on = up
        for n, d, f in REACH:
            n = 'Long' + n; g = ss(grab * 1.25 - .05 * REACH.index([w for w in REACH if 'Long' + w[0] == n][0])); d = np.array(d) + V(.02 * c(.1), 0, .035 * c(.1, 2) - .03 * late); T = aim(n, d, f); T = r(Z, 0) @ T; L[n] = slerp(L[n], on.T @ T, g); on = on @ L[n]
    # the ones that don't belong hang on and shake
    L['ExtraLower'] = turned(24 + mix(3, 11, s) * sw(.2) * go + 3 * late * go, mix(2, 6, s) * sw(.33) * go); L['ExtraPalm'] = turned(mix(3, 12, s) * sw(.32) * go); L['ExtraFingers'] = turned(-8 + mix(4, 14, s) * sw(.42) * go)
    L['RibUpper'] = turned(30 + 5 * late * go - mix(0, 24, s) * go, mix(2, 5, s) * sw(.4) * go); L['RibLower'] = turned(20 + mix(3, 9, s) * c(.2, 2) * go); L['RibPalm'] = turned(mix(2, 8, s) * c(.3, 2) * go); L['RibFingers'] = turned(-6 + mix(3, 9, s) * c(.4, 2) * go); L['CollarFingers'] = turned(mix(1, 4, s) * late * go)
    if tie is not None:
        W = world(L); on = W[ID['Chest']]
        for n, d in zip(('TieOne', 'TieTwo', 'TieThree', 'TieFour'), tie): T = aim(n, d, np.cross(nz(d), X)); L[n] = on.T @ T; on = T
    else: L['TieOne'] = r(X, -14)
    return L, move, miss
HAND = [ID[n] for n in ('LongPalm', 'LongFingers', 'LongTips', 'LongThumb')]; ENDS = [np.array([Bn.B[i]['b'] + q for q in (V(0, 0, 0), V(.05, 0, 0), V(-.05, 0, 0))]) for i in HAND]
def turn(a, b):                                               # the shortest turn from one direction to another
    a, b = nz(a), nz(b); k = np.cross(a, b); n = np.linalg.norm(k); return np.eye(3) if n < 1e-9 else rot(k / n, np.arctan2(n, a @ b))
def drag(L, move, clear=.05):                                 # the long hand doesn't go through the floor: the fingers trail behind it, and the elbow gives just enough
    low = lambda G: min((G[i][:3, :3] @ e.T).T[:, 2].min() + G[i][2, 3] for i, e in zip(HAND, ENDS)); G = place(L, move); soft = lambda q: 0. if q < -.05 else (q + .05) ** 2 / .2 if q < .05 else q      # a little before it touches, so nothing jerks
    need = soft(clear - low(G))
    if need <= 0: return G
    for n, k in (('LongPalm', .5), ('LongFingers', .35), ('LongTips', .15)): L[n] = r(X, k * 62 * (1 - np.exp(-need / .16))) @ L[n]
    G = place(L, move); need = max(soft(clear - low(G)), 0.); U, M_, O, P = (ID[n] for n in ('LongUpper', 'LongMiddle', 'LongLower', 'LongPalm')); at = lambda i: G[i][:3, :3] @ Bn.B[i]['a'] + G[i][:3, 3]; S, E, K = at(U), at(M_), at(P); T = K + V(0, 0, need); u, f = np.linalg.norm(E - S), np.linalg.norm(K - E)
    l = np.clip(np.linalg.norm(T - S), abs(u - f) + .02, (u + f) * .999); d = nz(T - S); c = (u * u + l * l - f * f) / (2 * u * l); pole = (E - S) - d * ((E - S) @ d); pole = nz(pole + V(.004, .004, 0)); E2 = S + d * u * c + pole * u * np.sqrt(max(0., 1 - c * c)); a, b = turn(E - S, E2 - S), turn(K - E, T - E2)
    W = world(L); up = W[PAR[U]]; L['LongUpper'] = up.T @ a @ W[U]; L['LongMiddle'] = (a @ W[U]).T @ b @ W[M_]; L['LongPalm'] = (b @ W[O]).T @ W[P]
    return place(L, move)
def pose(*a, **k): L, m, e = state(*a, **k); return drag(L, m)
class Tie:                                                    # the tie: four pieces of string, with its own weight, the wind of the run, and the chest behind it
    def __init__(s): s.q = None
    def step(s, G, v, dt, n=6):
        i = ID['TieOne']; c = G[ID['Chest']]; rest = [b for b in Bn.TIE]; top = (c @ np.r_[rest[0], 1])[:3]; ln = [np.linalg.norm(rest[k + 1] - rest[k]) for k in range(4)]; N = c[:3, :3] @ V(0, -1, 0)
        if s.q is None: s.q = [(c @ np.r_[p, 1])[:3] for p in rest]; s.p = [q.copy() for q in s.q]
        h = dt / n; t0 = s.q[0].copy(); k = h / getattr(s, 'h', h); s.p = [q - (q - p) * k for q, p in zip(s.q, s.p)]; s.h = h      # when time runs slower, so does the tie
        for a in range(n):
            s.q[0] = mix(t0, top, (a + 1) / n)
            for k in range(1, 5): vel = (s.q[k] - s.p[k]) * (1 - 1.7 * h); w = V(0, v, 0) - vel / h; s.p[k] = s.q[k]; s.q[k] = s.q[k] + vel + h * h * (V(0, 0, -9.8) + w * np.linalg.norm(w) * .30 * (.55 + .2 * k))
            for _ in range(8):
                for k in range(4): d = s.q[k + 1] - s.q[k]; l = np.linalg.norm(d); e = d * (1 - ln[k] / l); s.q[k + 1] = s.q[k + 1] - e * (1. if k == 0 else .5); s.q[k] = s.q[k] + (0 if k == 0 else e * .5)
                for k in range(1, 5):
                    o = (s.q[k] - (c @ np.r_[0, 0, 1.75, 1])[:3]); b = o @ N; hh = o @ (c[:3, :3] @ V(0, 0, 1)); m = .165 if hh > -.5 else .165 + .0 * hh
                    if b < m and hh < .44: s.q[k] = s.q[k] + N * (m - b) * .8
        return [s.q[k + 1] - s.q[k] for k in range(4)]
if __name__ == '__main__':                                    # does it hold up: feet where they belong, no leg too short, nothing jumps
    for v in (1.45, 2.2, 3.2, 4.5, 6., 8.):
        N = 120; G = np.array([pose(v, i / N) for i in range(N)]); T = 2 * step(v) / v; e = max(state(v, i / N)[2] for i in range(N)); low = []
        for n, b in (('LeftFoot', Bn.LEGL), ('BackFoot', Bn.LEGR)):
            for q in (b[2] + V(0, .06, -.09), b[3] + V(0, 0, -.03)): low.append((G[:, ID[n]] @ np.r_[q, 1])[:, 2])
        low = np.array(low); ends = np.array([np.r_[b['b'], 1] for b in Bn.B]); J = np.einsum('fbij,bj->fbi', G, ends)[:, :, :3]; d = np.diff(np.concatenate([J, J[:1]]), axis=0); far = np.abs(d).max((0, 2)); print('v %.2f (%4.1f studs/s): a step %.2f m every %.2f s; leg too short by %.3f m; lowest point of a shoe %.3f; hips %.3f to %.3f; fastest end of a bone %.1f m/s (%s)' % (v, v * 3, step(v), T / 2, e, low.min(), G[:, 0, 2, 3].min(), G[:, 0, 2, 3].max(), far.max() / (T / N), Bn.B[int(far.argmax())]['n']))
