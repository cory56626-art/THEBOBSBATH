# how it ends when the Still Life has you: metres and seconds, he stands at (0,0,0) and looks along -y, you stood 1.53 m in front of him.
# The hand closes over your face, you go up to his; he screams at you; then over and round with you, and into the floor; and he bends down to look at what is left.
import numpy as np, gait, bones as Bn
from field import V, nz, rot
from gait import X, Y, Z, r, aim, ss, mix, turned, world, place, leg, ID, P0, REST
from scipy.interpolate import PchipInterpolator as Pc
LIFT, FACE, SWING, SLAM, OFF, END = .12, .62, 2.55, 2.92, 4.1, 5.0; HZ = 60
def keys(*K):                                                 # a number (or three) that goes smoothly from one key to the next
    t = [k[0] for k in K]; v = np.array([k[1] for k in K], float); f = Pc(t, v, axis=0); return lambda u: f(np.clip(u, t[0], t[-1]))
def noise(u, f, seed):                                        # smooth, never the same twice, -1 .. 1
    q = np.random.default_rng(seed).uniform(-1, 1, 4096); x = u * f + 7; i = int(np.floor(x)); w = ss(x - i); return mix(q[i % 4096], q[(i + 1) % 4096], w)
held = lambda u: float(ss((u - .30) / .35) * (1 - ss((u - SLAM + .03) / .05)))
shout = lambda u: float(ss((u - .16) / .22))
# ---- where you are: your eyes
EYE = keys((0, (0, -1.53, 1.50)), (.10, (0, -1.50, 1.50)), (.22, (.01, -1.38, 1.66)), (.42, (.02, -1.26, 2.24)), (FACE, (.01, -1.20, 2.47)), (1.0, (0, -1.12, 2.44)), (2.28, (0, -.955, 2.42)), (SWING - .10, (.03, -1.03, 2.53)),
           (SWING + .06, (.10, -1.02, 2.74)), (SWING + .17, (.10, -1.30, 2.55)), (SWING + .27, (.06, -1.56, 1.45)), (SLAM, (.02, -1.56, .17)), (SLAM + .09, (.0, -1.60, .25)), (SLAM + .2, (-.01, -1.61, .17)), (END, (-.01, -1.61, .17)))
ROLL = keys((0, 0.), (.2, 5.), (FACE, -4.), (1.2, 3.), (2.2, -5.), (SWING, -9.), (SWING + .2, 30.), (SLAM, 71.), (SLAM + .1, 88.), (SLAM + .28, 78.), (END, 80.))
# ---- the rest of him
HIPS = keys((0, (0, -.10, -.16)), (.16, (0, -.12, -.14)), (FACE, (0, .02, -.03)), (2.25, (0, .0, -.05)), (SWING - .05, (0, .05, .0)), (SWING + .1, (0, .05, .02)), (SLAM, (0, -.16, -.50)), (SLAM + .12, (0, -.18, -.56)), (3.45, (0, -.18, -.52)), (3.78, (0, -.24, -.62)), (4.08, (0, -.40, -.70)), (END, (0, -.40, -.70)))
BEND = keys((0, 24.), (.16, 20.), (FACE, 3.), (2.25, 8.), (SWING - .05, -4.), (SWING + .1, -7.), (SLAM, 62.), (SLAM + .12, 72.), (3.4, 62.), (3.78, 78.), (4.08, 104.), (END, 104.))
SIDE = keys((0, 0.), (FACE, -4.), (1.5, 3.), (2.3, -3.), (SWING, 5.), (SLAM, -4.), (3.5, 3.), (4.1, 9.), (END, 9.))
TWIST = keys((0, 14.), (.2, 20.), (FACE, 6.), (2.3, 4.), (SWING + .05, -10.), (SWING + .25, 12.), (SLAM, 10.), (3.4, 4.), (END, 2.))
TILT = keys((0, -6.), (.4, 4.), (1.0, -12.), (1.15, -12.), (1.24, 13.), (1.9, 16.), (2.0, -9.), (2.45, -12.), (SLAM, 0.), (3.28, -10.), (3.36, 20.), (3.8, 24.), (4.1, 10.), (END, 10.))
# the hand that has you, seen from your eyes: right, up, ahead; then which way it points and which way its palm looks
HAND = keys((0, (.18, .24, .62)), (.07, (.05, .05, .30)), (.15, (.03, .0, .235)), (.27, (.05, .12, .26)), (.46, (.14, .46, .37)), (1.2, (.15, .485, .37)), (2.3, (.15, .47, .36)), (SWING + .05, (.13, .44, .36)), (SLAM, (.12, .41, .36)))
AIMS = keys((0, (-.15, .55, -.60)), (.10, (-.22, .78, -.18)), (.18, (-.30, .60, -.12)), (.32, (-.62, .05, -.10)), (.5, (-.62, -.76, .0)), (SLAM, (-.62, -.76, .0)))
CURL = keys((0, (-10., -6.)), (.09, (2., 6.)), (.2, (6., 12.)), (.5, (10., 17.)), (1.2, (14., 20.)), (1.3, (5., 12.)), (1.5, (15., 21.)), (2.4, (12., 19.)), (SLAM, (14., 22.)))
DOWN = keys((SLAM - .02, (.0, -1.56, .44)), (SLAM + .16, (.05, -1.52, .46)), (3.3, (.30, -1.44, .48)), (3.55, (.44, -1.38, .16)), (3.62, (.44, -1.38, .145)), (END, (.44, -1.38, .145)))           # afterwards: off you, and down beside your head
# nothing of his hands comes closer to your eyes than the camera can see (half a stud): how far each one is pushed away from you, every twentieth of a second (push.py works it out)
import json, os
PUSH = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'push.json'))) if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'push.json')) else {'long': [0.] * 101, 'right': [0.] * 101}
push = lambda k, u: float(Pc(np.arange(101) / 20, PUSH[k])(min(max(u, 0), 5)))
def cam(u, face):                                             # your eyes look at him, whatever happens
    e = EYE(u) + V(0, 0, 0); k = held(u)
    e = e + k * V(.012 * noise(u, 11, 1) + .016 * noise(u, 3, 2), .012 * noise(u, 9, 3), .014 * noise(u, 12, 4) + .018 * noise(u, 2.3, 5)) * mix(1., 1.7, ss((u - 1.) / 1.3)); q = u - SLAM
    if q > 0: e = e + V(0, 0, .012 * np.exp(-q * 7) * np.sin(q * 55))
    at = face + V(0, 0, -.045 * k) + k * V(.02 * noise(u, 5, 6), 0, .02 * noise(u, 6, 7)); w = ss((u - .05) / .25); at = mix(V(0, 0, 1.9), at, w); f = nz(at - e); up = Z if abs(f[2]) < .95 else V(0, -1, 0); s = nz(np.cross(f, up)); t = np.cross(s, f); a = np.radians(ROLL(u) + 2.5 * k * noise(u, 7, 8))
    return e, f, s * np.cos(a) + t * np.sin(a), t * np.cos(a) - s * np.sin(a)
UP, MI, LO = [np.linalg.norm(Bn.B[ID[n]]['b'] - Bn.B[ID[n]]['a']) for n in ('LongUpper', 'LongMiddle', 'LongLower')]
def chain(S, T, pole):                                        # the long arm in an even curve from the shoulder to the wrist
    d = T - S; l = min(np.linalg.norm(d), (UP + MI + LO) * .996); f = lambda a: abs(UP + MI * np.exp(1j * a) + LO * np.exp(2j * a)); a, b = 0., 2.25
    for _ in range(40): m = (a + b) / 2; a, b = (m, b) if f(m) > l else (a, m)
    c = np.cumsum([0, UP, MI * np.exp(1j * a), LO * np.exp(2j * a)]); c = c * np.exp(-1j * np.angle(c[-1])); u = nz(d); p = nz(pole - u * (pole @ u)); return [S + u * q.real - p * q.imag for q in c]      # the curve goes out to the pole
def two(S, T, A, B_, pole):
    d = T - S; l = np.clip(np.linalg.norm(d), abs(A - B_) + .01, (A + B_) * .998); u = nz(d); c = (A * A + l * l - B_ * B_) / (2 * A * l); p = nz(pole - u * (pole @ u)); return S + u * A * c + p * A * np.sqrt(max(0, 1 - c * c)), S + u * l
LN = lambda n: np.linalg.norm(Bn.B[ID[n]]['b'] - Bn.B[ID[n]]['a'])
def body(u, lens=None, tie=None):
    L = {k: turned(*q) for k, q in REST.items()}; b, sd, tw = BEND(u), SIDE(u), TWIST(u); hv = held(u) * ss((u - .6) / .3); br = noise(u, 8, 11) * hv
    h = HIPS(u) + V(.006 * noise(u, 6, 12), 0, .006 * br); L['Hips'] = r(Z, tw * .3) @ r(Y, sd * .3) @ r(X, b * .42 + 2); L['Waist'] = r(Z, tw * .35) @ turned(5 + b * .30 + 1.2 * br, sd * .35); L['Chest'] = r(Z, tw * .35) @ turned(10 + b * .28 + 1.6 * br, sd * .35 + 1.2 * noise(u, 7, 13) * hv); L['Neck'] = turned(10 + .1 * b - 4 * ss((u - 3.3) / .6), 0)
    move = dict(Hips=h); hp = P0[ID['Hips']] + h
    # the feet stay where they are; while he turns, first the one is off the floor and then the other (the turning itself is up to the game)
    for back in (False, True):
        n = 'Back' if back else 'Left'; a0 = Bn.LEGR[2] if back else Bn.LEGL[2]; w = np.clip((u - SWING - (.0 if not back else .14)) / .21, 0, 1); A = V(a0[0] * 1.15, a0[1] + (.16 if back else -.16), a0[2] + .13 * np.sin(np.pi * w)); H = hp + L['Hips'] @ (P0[ID[n + 'Thigh']] - P0[ID['Hips']])
        K, A2, _ = leg(H, A, None, L['Hips'] @ V((-.30 if back else .30), -1, 0)); fr = V((-.12 if back else .12), -1, 0); q = np.cross(K - H, A2 - K); sx = nz(np.cross(fr, V(0, 0, -1))); WT = aim(n + 'Thigh', K - H, np.cross(K - H, sx)); WS = aim(n + 'Shin', A2 - K, np.cross(A2 - K, sx)); WF = np.eye(3); L[n + 'Thigh'] = L['Hips'].T @ WT; L[n + 'Shin'] = WT.T @ WS; L[n + 'Foot'] = WS.T @ WF
    G = place(L, move); W = world(L); neck = W[ID['Neck']]; top = (G[ID['Neck']] @ np.r_[Bn.B[ID['Neck']]['b'], 1])[:3]
    eye = lens[0] if lens is not None else EYE(u); d = eye - top - V(0, 0, .12); a = np.degrees(np.arctan2(d[0], -d[1])); e = np.degrees(np.arctan2(-d[2], np.hypot(d[0], d[1]))); j = shout(u) * (.90 + .10 * noise(u, 13, 14)) * (1 - .25 * ss((u - 3.05) / .2) * (1 - ss((u - 3.5) / .2)))
    hd = r(Z, np.clip(a, -70, 70) + 2.2 * noise(u, 14, 15) * hv) @ r(X, np.clip(e, -50, 80) - 9 * j + 2.6 * noise(u, 15, 16) * hv) @ r(Y, TILT(u) + 2.5 * noise(u, 12, 17) * hv); L['Head'] = neck.T @ hd; L['Jaw'] = r(X, 18 * j); move['Jaw'] = V(0, -.018 * j, -.150 * j)
    for i, n in enumerate(('EyeA', 'EyeB', 'EyeC', 'EyeD')): L[n] = turned(5 * noise(u, 6, 20 + i), 5 * noise(u, 5, 30 + i))
    return L, move
def long(L, move, u, lens):
    G = place(L, move); W = world(L); ch = W[ID['Chest']]; S = (G[ID['Chest']] @ np.r_[Bn.B[ID['LongUpper']]['a'], 1])[:3]; e, f, s, t = lens; w = ss((u - SLAM - .04) / .26); q = HAND(u); P = e + s * q[0] + t * q[1] + f * q[2]; a = AIMS(u); D = nz(s * a[0] + t * a[1] + f * a[2]); N = nz(-f + t * -.18 * ss((u - .25) / .2)); N = nz(N - D * (N @ D)); c = CURL(u) + 3 * np.array([noise(u, 9, 41), noise(u, 10, 42)]) * held(u)
    if w > 0:                                                 # it lets go of you, and he leans on it
        def three(d, n): d = nz(d); n = nz(n - d * (n @ d)); return np.stack([d, n, np.cross(d, n)], 1)
        P2 = DOWN(u); lay = ss((u - 3.26) / .32); F2 = gait.slerp(three(V(-.15, -.35, -.9), V(0, -.9, .3)), three(V(.35, -.93, -.06), V(0, 0, -1)), lay); P = mix(P, P2, w); R = gait.slerp(three(D, N), F2, w); D, N = R[:, 0], R[:, 1]
        c = mix(c, np.array([mix(10., 3., lay), mix(14., -4., lay)]), w)
    P = P + f * push('long', u); wr = P - D * LN('LongPalm') * .55; pole = nz(mix(V(1, -.1, .95), V(1, .25, .55), ss((u - SLAM + .1) / .2))); J = chain(S, wr, pole); F = lambda d: np.cross(N, d); on = ch; flat = nz(np.cross(wr - S, pole))
    for n, d in (('LongUpper', J[1] - J[0]), ('LongMiddle', J[2] - J[1]), ('LongLower', J[3] - J[2])): d = nz(d); T = aim(n, d, flat); L[n] = on.T @ T; on = T
    ax = nz(np.cross(D, N)); T = aim('LongPalm', D, F(D)); L['LongPalm'] = on.T @ T; A = np.radians(c[0]); B_ = A + np.radians(c[1]); d1 = rot(ax, A) @ D; d2 = rot(ax, B_) @ D; n1 = rot(ax, A) @ N; n2 = rot(ax, B_) @ N; T1 = aim('LongFingers', d1, np.cross(n1, d1)); T2 = aim('LongTips', d2, np.cross(n2, d2)); L['LongFingers'] = T.T @ T1; L['LongTips'] = T1.T @ T2; L['LongThumb'] = turned(0, 0, -14 * held(u))
    return J
RIGHT = keys((0, (-.55, -.55, 1.5)), (FACE, (-.62, -.45, 1.75)), (1.25, (-.52, -.60, 2.02)), (1.9, (-.26, -.66, 2.30)), (2.3, (-.245, -.63, 2.33)), (SWING, (-.5, -.5, 2.1)), (SLAM, (-.62, -.95, .75)), (3.3, (-.60, -1.15, .45)), (3.7, (-.52, -1.25, .20)), (END, (-.52, -1.25, .20)))
def others(L, move, u, lens):                                 # the other arm comes up as well, slowly, to your face.  And the small ones want to
    G = place(L, move); W = world(L); ch = W[ID['Chest']]; S = (G[ID['Chest']] @ np.r_[Bn.B[ID['RightUpper']]['a'], 1])[:3]; e, f, s, t = lens; T_ = RIGHT(u) + .012 * V(noise(u, 9, 51), noise(u, 8, 52), noise(u, 10, 53)) + f * push('right', u); E, T_ = two(S, T_, LN('RightUpper'), LN('RightLower'), V(-1, .2, mix(-.5, .5, ss((u - SLAM + .2) / .2)))); g = ss((u - 1.0) / .8) * (1 - ss((u - 2.35) / .2)); lay = ss((u - 3.45) / .25)
    TU = aim('RightUpper', E - S, V(0, -1, .01)); TL = aim('RightLower', T_ - E, V(0, -1, .3)); L['RightUpper'] = ch.T @ TU; L['RightLower'] = TU.T @ TL; d = nz(mix(nz(T_ - E), V(.20, -.60, .55), g)); d = nz(mix(d, V(-.25, -.95, -.1), lay)); n = nz(mix(V(1, -.3, 0), V(0, 0, -1), lay)); n = nz(n - d * (n @ d)); fr = np.cross(d, n); TP = aim('RightPalm', d, fr); L['RightPalm'] = TL.T @ TP
    k = mix(-4, 16, g) + 9 * noise(u, 7, 55) * (1 - lay); ax = nz(np.cross(d, n)); T1 = aim('RightFingers', rot(ax, np.radians(k)) @ d, fr); T2 = aim('RightTips', rot(ax, np.radians(k * 2.1)) @ d, fr); L['RightFingers'] = TP.T @ T1; L['RightTips'] = T1.T @ T2
    L['ExtraLower'] = turned(24 + 8 * noise(u, 4, 61), 6 * noise(u, 3, 62)); L['ExtraPalm'] = turned(10 * noise(u, 5, 63)); L['ExtraFingers'] = turned(-14 + 16 * noise(u, 8, 64))
    R = (G[ID['Chest']] @ np.r_[Bn.B[ID['RibUpper']]['a'], 1])[:3]; aimed = nz(e + V(.06, 0, -.25) - R); m = ss((u - .5) / .7) * (1 - ss((u - SWING) / .2)); U0 = ch @ turned(*REST.get('RibUpper', (30, 0, 0))); rest = U0 @ (Bn.B[ID['RibUpper']]['b'] - Bn.B[ID['RibUpper']]['a']); want = nz(aimed + .14 * V(noise(u, 5, 71), 0, noise(u, 6, 72)))
    T1 = gait.slerp(U0, gait.turn(rest, want) @ U0, m); L['RibUpper'] = ch.T @ T1; l0 = np.array(REST.get('RibLower', (20, 0, 0)), float); L['RibLower'] = turned(mix(l0[0], -10, m) + 7 * noise(u, 6, 73)); L['RibPalm'] = turned(9 * noise(u, 7, 74) - 12 * m); L['RibFingers'] = turned(-8 + 22 * noise(u, 9, 75)); L['CollarPalm'] = turned(8 * noise(u, 6, 76)); L['CollarFingers'] = turned(-6 + 15 * noise(u, 9, 77))
class Kill:
    def __init__(s): s.tie = gait.Tie(); s.q = None
    def at(s, u, dt=1 / HZ):
        lens = None
        for _ in range(3):                                    # you look at his face, he looks at your eyes: round and round until both are right
            L, m = body(u, lens); G = place(L, m); face = (G[ID['Head']] @ np.r_[0, -.13, 2.56, 1])[:3]; lens = cam(u, face)
        long(L, m, u, lens); others(L, m, u, lens)
        if s.q is None:
            for _ in range(60): s.q = s.tie.step(place(L, m), 0., 1 / 30)
        s.q = s.tie.step(place(L, m), 0., max(dt, 1e-4)); W = world(L); on = W[ID['Chest']]
        for n, d in zip(('TieOne', 'TieTwo', 'TieThree', 'TieFour'), s.q): T = aim(n, d, np.cross(nz(d), X)); L[n] = on.T @ T; on = T
        return place(L, m), lens
def film():
    k = Kill(); return [k.at(i / HZ) for i in range(int(END * HZ) + 1)]
