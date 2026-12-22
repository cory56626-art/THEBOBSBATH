"""The fitted body as a volume, its joints as measuring planes, and which body part owns what."""
import numpy as np, os, sys
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from field import *; from rig import J, V, SOLE; from scipy.ndimage import gaussian_filter
R = {k[5:]: J[k] for k in J if k.startswith('Right')}
unit = lambda a: np.asarray(a, float) / np.linalg.norm(a)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
dUA, dLA = unit(R['Elbow'] - R['Shoulder']), unit(R['Wrist'] - R['Elbow']); dE = unit(dUA + dLA)
nS, nH = unit(V(1, -.11, 0)), unit(V(.46, -.89, 0))
HIPP = V(.345, -1.06, 0)
def along(x, y, z, p, d): return (x - p[0]) * d[0] + (y - p[1]) * d[1] + (z - p[2]) * d[2]
def joints(x, y, z):
    """how far past each joint a place is, along the limb (x folded onto the right side)"""
    return dict(E=along(x, y, z, R['Elbow'], dE), W=along(x, y, z, R['Wrist'], dLA), S=along(x, y, z, V(.80, 1.0, 0), nS), K=R['Knee'][1] - y + 0 * x, A=R['Ankle'][1] + .06 - y + 0 * x,
                H=along(x, y, z, HIPP, nH), Y=y + .585, N=y - 1.30)
def armx(y):
    """the middle of the space between arm and body; beside the thigh it moves out to make room for trousers, below the hand all is leg"""
    y = np.asarray(y); return .76 - .015 * np.clip((y - .2) / .3, 0, 1) + .055 * ss(-.62, -.95, y) + 9. * (y < -1.66)
RIG = ["Head", "UpperTorso", "LowerTorso"] + [s + p for s in ("Left", "Right") for p in ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]
STIFF = dict(E=.165, W=.06, S=.075, K=.175, A=.08, H=.20, Y=.19, N=.24)      # vinyl shells: only the rubber between them bends
SOFT = dict(E=.24, W=.10, S=.20, K=.26, A=.12, H=.20, Y=.26, N=.24)           # cloth and skin bend over a longer stretch
def weights(p, b=STIFF):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]; c = joints(x, y, z); s = lambda k: ss(-b[k], b[k], c[k])
    q = b['S'] * ss(.36, .80, y) + .012; arm = np.where(y > .40, ss(-q, q, c['S']), (x > armx(y)) * 1.) * (y < 1.75); leg = s('H') * (y < -.40) * (1 - arm); m = .012 + .078 * ss(-1.62, -1.38, y); r = ss(-m, m, p[:, 0]); r = np.where(arm > 0, p[:, 0] > 0, r)
    e, w, k, a = s('E'), s('W'), s('K'), s('A'); t = np.clip(1 - arm - leg, 0, 1); up, hd = s('Y'), s('N'); o = {}
    for sd, m in (('Right', r), ('Left', 1 - r)):
        o[sd + 'UpperArm'], o[sd + 'LowerArm'], o[sd + 'Hand'] = arm * m * (1 - e), arm * m * e * (1 - w), arm * m * e * w
        o[sd + 'UpperLeg'], o[sd + 'LowerLeg'], o[sd + 'Foot'] = leg * m * (1 - k), leg * m * k * (1 - a), leg * m * k * a
    o['LowerTorso'], o['UpperTorso'], o['Head'] = t * (1 - up), t * up * (1 - hd), t * up * hd
    return np.stack([o[q] for q in RIG], 1)
class Mir:
    def __init__(s, g): s.x, s.y, s.z, s.h, s.lo, s.n = np.abs(g.x), g.y, g.z, g.h, g.lo, g.n
class Kit:
    """S = the smoothed bare body with closed, shoe-shaped feet; everything else is built from it"""
    def __init__(s, h=.017, path='w/kit.npz'):
        g = s.g = Grid((-1.42, SOLE - .07, -.95), (1.42, 1.62, .72), h); s.M = Mir(g)
        if not os.path.exists(path): s.make(path)
        d = np.load(path); S = d['S']; w = np.exp(-((g.y + 1.02) / .26) ** 2) * ss(.52, .30, s.M.x) * ss(.20, -.05, g.z); s.S, s.arm = (S * (1 - w) + gaussian_filter(S, 4.) * w).astype(np.float32), d['arm'] > .5; s.far = np.full(g.n, 9., np.float32); s.c = {k: np.asarray(v, np.float32) for k, v in joints(s.M.x, s.M.y, s.M.z).items()}
    def make(s, path):
        import body as B; g = s.g; X, W = B.fit(); Y = X.copy(); ear = B.verts(29); fix = ~ear
        for c in range(3): Y[ear, c] = B.sla.spsolve(B.L[ear][:, ear].tocsc(), -(B.L[ear][:, fix] @ X[fix, c]))
        k = np.exp(-((np.abs(X[:, 0]) - .80) / .16) ** 2 - ((X[:, 1] - .78) / .40) ** 2)[:, None]; deg = np.asarray(B.A.sum(1)).ravel()[:, None]
        for _ in range(40): Y = Y + k * .6 * ((B.A @ Y) / deg - Y)
        S0, near, (wa,) = from_mesh(g, Y, B.F, extra=(W['arm'],)); S = gaussian_filter(S0, .9)
        iy = int((-3.0 - g.lo[1]) / g.h); F0 = S0[:, :iy]; r = .125; up = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
        grown = distance_transform_edt(F0 > 0) * g.h > r; shut = gaussian_filter((r - distance_transform_edt(~grown) * g.h).astype(np.float32), 1.5)
        foot = up(-g.y[:, :iy], 3.08, 3.22); S[:, :iy] = S[:, :iy] * (1 - foot) + np.minimum(S[:, :iy], shut) * foot
        S = smin(S, ellip(g, (0, -1.13, .04), (.22, .19, .34)), .10); arm = (wa > .5) & (s.M.x > armx(g.y))
        np.savez(path, S=S.astype(np.float32), arm=arm)
    def near(s, p, r): return ball(s.M, p, r) < 0
    def zone(s, k, gap):
        """distance out of the open band round a joint (negative = in the gap)"""
        M, c = s.M, s.c[k]; where = {'E': s.near(R['Elbow'], .55) & s.arm, 'W': s.near(R['Wrist'], .42) & s.arm, 'S': (M.x > .45) & (M.y > .36) & (M.y < 1.6), 'K': s.near(R['Knee'], .62), 'A': s.near(R['Ankle'], .5),
                                 'H': (M.y > -1.75) & (M.y < -.50) & (M.x < .95) & ~s.arm, 'Y': (M.x < .85) & ~s.arm & (np.abs(c) < .6)}[k]
        return np.where(where, np.abs(c) - gap, s.far)
    def sole(s, grow=.045, top=.115):
        g = s.g; iy = int((-3.36 - g.lo[1]) / g.h); f2 = gaussian_filter(s.S[:, :iy].min(1), 1.2)[:, None, :]; return smax(f2 - grow, np.abs(g.y - (SOLE + top / 2)) - top / 2, .02)
    def shoe(s, high=-3.20, thick=.035):
        """a trainer over the closed foot: upper with a padded collar"""
        g = s.g; up = smax(s.S - thick - .012 * np.exp(-((g.y - high + .04) / .035) ** 2), g.y - high, .03); return smax(np.where(g.y < -2.6, up, 9), SOLE + .05 - g.y, .02)
