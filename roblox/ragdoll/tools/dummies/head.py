"""The dummies' head: a smooth moulded head with big eyes, turning lids, stick-on brows and a hinged talking jaw."""
import numpy as np, sys
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from field import *; from rig import V
EYE, EYE_R = V(.164, 1.935, -.318), .148
JAW = V(0, 1.70, .06)                       # where the jaw turns
MOUTH = lambda x: 1.592 + .95 * x * x        # a slight smile
LID = dict(up=(33, 128), low=(-46, -128))     # the lids' edges at rest, degrees above straight ahead
class Mir:
    def __init__(s, g): s.x, s.y, s.z, s.h, s.lo, s.n = np.abs(g.x), g.y, g.z, g.h, g.lo, g.n
def grid(h=.0115): return Grid((-.68, 1.14, -.74), (.68, 2.80, .72), h)
def skull(g, M):
    H = smin(ellip(g, (0, 1.985, .045), (.440, .462, .492)), ellip(g, (0, 1.715, -.090), (.378, .340, .378)), .20)
    H = smin(H, ellip(M, (.270, 1.930, -.200), (.140, .170, .120)), .10)             # temples
    H = smin(H, ellip(g, (0, 1.480, -.275), (.205, .100, .135)), .15)               # chin
    H = smin(H, ellip(M, (.215, 1.700, -.275), (.135, .115, .130)), .13)             # cheeks
    H = smin(H, ellip(M, (.150, 2.100, -.355), (.170, .050, .085)), .10)             # brow
    n = smin(ellip(g, (0, 1.805, -.475), (.046, .120, .080)), ball(g, (0, 1.752, -.548), .060), .06)
    n = smin(n, ball(M, (.048, 1.733, -.500), .036), .045); H = smin(H, n, .05)
    for y, r, z in ((1.625, .021, .002), (1.560, .024, -.004)): H = smin(H, np.where(g.z < -.2, np.sqrt((np.maximum(M.x - .095, 0)) ** 2 + (g.y - y - .9 * g.x ** 2) ** 2 + (H - z) ** 2) - r, 1), .03)   # lips
    return H
def head_fields(g, ears=True):
    M = Mir(g); H = skull(g, M); base = H.copy()
    rim = np.sqrt((ball(M, EYE, EYE_R + .030)) ** 2 + (base + .006) ** 2) - .022
    H = smin(H, np.where(g.z < EYE[2] + .10, rim, 1), .035); H = smax(H, -ball(M, EYE, EYE_R + .021), .021)
    out = {}
    if ears:
        c = V(.415, 1.895, .070); cap = smax(disc(M, c, (1, 0, .0), .150, .062, .022), -disc(M, c + V(.07, 0, 0), (1, 0, 0), .112, .024, .008), .006)
        out['cap'] = np.minimum(cap, disc(M, c + V(.035, 0, 0), (1, 0, 0), .040, .040, .012))
    my = MOUTH(g.x); jx = .190
    block = smax(smax(M.x - jx, g.y - my, .010), g.z - .02, .010)                      # everything that swings with the jaw
    deep = smax(M.x - .152, base + .058, .012); cav = smax(smax(deep, np.abs(g.y - 1.62) - .125, .012), g.z + .05, .012)   # the hollow mouth
    q = np.sqrt(g.x ** 2 + (g.z - .035) ** 2); shell = smax(H, -cav, .008); shell = smax(shell, -smax(q - .262, g.y - 1.62, .02), .02)   # room for the neck
    out['head'] = smax(smax(shell, -block, .010), 1.400 - g.y, .02); out['jaw'] = smax(shell, block + .009, .012)
    xc = np.clip(M.x, .070, .300); u = (xc - .070) / .23; yb = 2.168 + .030 * np.sin(u * np.pi * .85) - .012 * u; w = .038 - .014 * u
    stroke = np.sqrt((M.x - xc) ** 2 + (g.y - yb) ** 2) - w; out['brow'] = np.where(g.z < 0, smax(np.abs(base - .014) - .024, stroke, .014), 1); out['base'] = base
    return out
def sphere_cap(c, r, el, az=80, nu=20, nv=7, edge=0.0):
    """part of a ball between two heights (degrees above straight ahead), as turned about the ball's left-right axis"""
    u, w = np.meshgrid(np.linspace(-1, 1, nu + 1) * np.radians(az), np.linspace(*np.radians(el), nv + 1)); rr = r + 0 * u
    v = np.stack([np.sin(u), np.cos(u) * np.sin(w), -np.cos(u) * np.cos(w)], -1).reshape(-1, 3) * r + c
    f = [(a * (nu + 1) + b, a * (nu + 1) + b + 1, (a + 1) * (nu + 1) + b + 1, (a + 1) * (nu + 1) + b) for a in range(nv) for b in range(nu)]
    f = np.array(f); f = f if el[1] > el[0] else f[:, ::-1]; return v, tris(f)[:, ::-1]
def lid(c, r, t, el, nu=16, nv=6):
    """a lid: a thin shell with a rounded front edge"""
    a, fa = sphere_cap(c, r + t, el, 89.6, nu, nv); b, _ = sphere_cap(c, r, el, 89.6, nu, nv); k = nu + 1
    rim = [(i, i + 1, i + 1 + len(a), i + len(a)) for i in range(nu)]; rf = tris(np.array(rim)); up = el[1] > el[0]
    return np.concatenate([a, b[:k]]), np.concatenate([fa, rf if up else rf[:, ::-1]])
def eye(c, r=EYE_R, nu=18, nv=12):
    v, f = sphere_cap(c, r, (-88, 88), 88, nu, nv); return v, f
def teeth(y0, y1, z0=-.375, half=.135, bulge=.050, n=12, t=.03):
    x = np.linspace(-half, half, n + 1); z = z0 + bulge * (x / half) ** 2
    ring = [np.c_[x, 0 * x + yy, z + dz] for yy, dz in ((y1, 0), ((y0 + y1) / 2, -.006), (y0, 0), (y0, t))]; k = n + 1
    f = tris(np.array([(a * k + b, a * k + b + 1, (a + 1) * k + b + 1, (a + 1) * k + b) for a in range(3) for b in range(n)])); return np.concatenate(ring), f
def fix(v, f, out):
    """turn faces so they look away from the point `out`"""
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]; s = np.einsum('ij,ij->i', np.cross(b - a, c - a), (a + b + c) / 3 - out); return f if np.median(s) > 0 else f[:, ::-1]
if __name__ == '__main__':
    import time; t = time.time(); g = grid(); F = head_fields(g); out = {}
    for k, nm in (('h', 'head'), ('j', 'jaw'), ('w', 'brow'), ('b', 'cap')): v, f = mesh(g, F[nm]); out[k + 'v'], out[k + 'f'], out[k + 'n'] = v, f, grad(g, F[nm], v)
    def add(k, items):
        n = 0; V_, F_ = [], []
        for v, f in items: V_.append(v); F_.append(f + n); n += len(v)
        out[k + 'v'], out[k + 'f'] = np.concatenate(V_), np.concatenate(F_)
    ES = [EYE, EYE * [-1, 1, 1]]; add('e', [(v, fix(v, f, c)) for c in ES for v, f in [eye(c)]])
    add('lu', [(v, fix(v, f, c)) for c in ES for v, f in [lid(c, EYE_R + .004, .013, LID['up'])]]); add('ll', [(v, fix(v, f, c)) for c in ES for v, f in [lid(c, EYE_R + .004, .013, LID['low'])]])
    tv, tf = teeth(1.585, 1.665); add('t', [(tv, fix(tv, tf, V(0, 1.62, 0)))])
    ir = sphere_cap(ES[0], EYE_R + .001, (-24, 24), 24, 12, 12); r = lambda v, c: np.linalg.norm((v - c)[:, :2], axis=1)
    np.savez('w/h.npz', **out); print(round(time.time() - t, 1), {k: len(out[k]) for k in out if k.endswith('f')})
