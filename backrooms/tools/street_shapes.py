# every shape of the street and the house front: street lamp, fridge, sign, garden chair, lantern, door, fence posts and the lawns.  All of it worked out here, nothing bought or borrowed.
# python street_shapes.py OUT.glb OUT.json   Studs; up is Y.  The json is the same shapes for the page (web/)
import sys, json, struct, math, numpy as np
A = np.array; pi = math.pi
class Shape:
    def __init__(s): s.p, s.n, s.t, s.i = [], [], [], []
    def add(s, p, n, t, i): k = len(s.p); s.p += [list(map(float, v)) for v in p]; s.n += [list(map(float, v)) for v in n]; s.t += [list(map(float, v)) for v in t]; s.i += [k + int(q) for q in i]; return s
def unit(v): v = np.asarray(v, float); return v / max(1e-9, np.linalg.norm(v))
# a box with its edges taken off by r.  turn: a 3 by 3 matrix
def box(s, mid, size, r=.04, turn=np.eye(3)):
    h = A(size, float) / 2; r = min(r, h.min() * .98); mid = A(mid, float)
    q = lambda x, y, z: turn @ (A([x, y, z]))
    def face(c, n):
        c = [A(v, float) for v in c]; m = np.cross(c[1] - c[0], c[2] - c[0]); idx = [0, 1, 2, 0, 2, 3][:3 * (len(c) - 2)] if len(c) < 5 else None
        if m @ A(n) < 0: idx = [i for k in range(0, len(idx), 3) for i in (idx[k], idx[k + 2], idx[k + 1])]
        k = max(range(3), key=lambda a: abs(n[a])); uv = [[v[(k + 1) % 3], v[(k + 2) % 3]] for v in c]
        s.add([turn @ v + mid for v in c], [turn @ unit(n)] * len(c), uv, idx)
    for a in range(3):
        b, c = (a + 1) % 3, (a + 2) % 3
        for g in (-1, 1):
            def P(u, v, w): o = [0, 0, 0]; o[a], o[b], o[c] = w, u, v; return o
            face([P(-h[b] + r, -h[c] + r, g * h[a]), P(h[b] - r, -h[c] + r, g * h[a]), P(h[b] - r, h[c] - r, g * h[a]), P(-h[b] + r, h[c] - r, g * h[a])], P(0, 0, g))
            for g2 in (-1, 1):                                    # the slope between this side and the next
                face([P(g2 * (h[b] - r), -h[c] + r, g * h[a]), P(g2 * (h[b] - r), h[c] - r, g * h[a]), P(g2 * h[b], h[c] - r, g * (h[a] - r)), P(g2 * h[b], -h[c] + r, g * (h[a] - r))], P(g2, 0, g))
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1): face([[x * (h[0] - r), y * (h[1] - r), z * h[2]], [x * h[0], y * (h[1] - r), z * (h[2] - r)], [x * (h[0] - r), y * h[1], z * (h[2] - r)]], [x, y, z])
    return s
# something with a round (or flat: a, b) section drawn along points; ra: how thick at each of them
def tube(s, pts, ra, n=12, flat=1., up=(0, 1, 0), caps=True):
    pts = [A(p, float) for p in pts]; ra = list(ra) if np.iterable(ra) else [ra] * len(pts); rows = []; far = 0
    for k, p in enumerate(pts):
        d = unit(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]); u = A(up, float); u = u if abs(u @ d) < .95 else A([1., 0, 0]); x = unit(np.cross(u, d)); y = np.cross(d, x)
        if k: far += np.linalg.norm(p - pts[k - 1])
        c = [(math.cos(2 * pi * i / n), math.sin(2 * pi * i / n)) for i in range(n + 1)]
        rows.append(([p + x * a * ra[k] + y * b * ra[k] * flat for a, b in c], [unit(x * a * flat + y * b) for a, b in c], [[i / n, far] for i in range(n + 1)], d))
    P = [v for r in rows for v in r[0]]; N = [v for r in rows for v in r[1]]; T = [v for r in rows for v in r[2]]; I = []
    for k in range(len(rows) - 1):
        for i in range(n): a, b = k * (n + 1) + i, (k + 1) * (n + 1) + i; I += [a, a + 1, b, b, a + 1, b + 1]
    s.add(P, N, T, I)
    if caps:
        for k, g in ((0, -1), (-1, 1)): r = rows[k]; s.add([pts[k]] + r[0][:-1], [r[3] * g] * (n + 1), [[0, 0]] * (n + 1), [q for i in range(n) for q in ((0, 1 + (i + 1) % n, 1 + i) if g < 0 else (0, 1 + i, 1 + (i + 1) % n))])
    return s
# turned on a lathe: (radius, height) from bottom to top.  n = 4: a pyramid
def lathe(s, mid, prof, n=16, off=0.):
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        for i in range(n):
            a, b = off + 2 * pi * i / n, off + 2 * pi * (i + 1) / n; q = [[r0 * math.cos(a), y0, r0 * math.sin(a)], [r1 * math.cos(a), y1, r1 * math.sin(a)], [r1 * math.cos(b), y1, r1 * math.sin(b)], [r0 * math.cos(b), y0, r0 * math.sin(b)]]
            k = (r0 - r1); f = lambda w: unit([math.cos(w) * (y1 - y0), k, math.sin(w) * (y1 - y0)]) if abs(y1 - y0) > 1e-6 else A([0, 1. if r0 > r1 else -1., 0]); m = (a + b) / 2
            no = [f(a), f(a), f(b), f(b)] if n > 8 else [f(m)] * 4
            s.add([A(v) + A(mid) for v in q], no, [[i / n, y0], [i / n, y1], [(i + 1) / n, y1], [(i + 1) / n, y0]], [0, 1, 2, 0, 2, 3])
    return s
def curve(P, n=10, close=False):                                  # smooth through all points
    P = [A(p, float) for p in P]; m = len(P); out = []
    g = (lambda i: P[i % m]) if close else (lambda i: P[min(max(i, 0), m - 1)])
    for i in range(m if close else m - 1):
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        for k in range(n): t = k / n; out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t ** 3))
    return out if close else out + [P[-1]]
def turned(ax, a): c, q = math.cos(a), math.sin(a); return {'x': A([[1, 0, 0], [0, c, -q], [0, q, c]]), 'y': A([[c, 0, q], [0, 1, 0], [-q, 0, c]]), 'z': A([[c, -q, 0], [q, c, 0], [0, 0, 1]])}[ax]
S = {}

# STREET LAMP: stands at 0, its arm goes out along +x, rising, and carries a flat head.  15 studs up
s = S['Post'] = Shape()
lathe(s, (0, 0, 0), [(.62, 0), (.62, .10), (.34, .34), (.27, .9), (.235, 1.0), (.21, 8), (.165, 15.0), (.10, 15.12), (0, 15.14)], 14)
arm = curve([(-1.7, 13.35, 0), (0, 14.05, 0), (3.4, 15.35, 0), (6.2, 16.15, 0), (7.6, 16.3, 0)], 6); tube(s, arm, [.10 + .03 * (1 - k / len(arm)) for k in range(len(arm))], 9)
tube(s, [(0, 12.55, 0), (1.9, 14.72, 0)], .055, 7)                 # the strut
tube(s, [(-.0, 13.7, 0), (0, 14.4, 0)], .27, 12)                    # the clamp
box(s, (8.75, 16.34, 0), (2.7, .34, .98), .10); box(s, (7.62, 16.33, 0), (.5, .24, .4), .06)

# FRIDGE: 2.9 wide, 6 high, 2.7 deep, door to -z, middle at 0
s = S['Fridge'] = Shape(); w, h, d = 2.9, 6., 2.7
box(s, (0, 0, .16), (w, h, d - .32), .07); split = h / 2 - 1.75
for lo, hi in ((-h / 2 + .24, split - .035), (split + .035, h / 2 - .01)): box(s, (0, (lo + hi) / 2, -d / 2 + .15), (w - .02, hi - lo, .30), .075)
for lo, hi in ((split - 1.75, split - .28), (split + .28, split + 1.05)):
    x = w / 2 - .30; tube(s, curve([(x, lo, -d / 2 - .02), (x, lo + .05, -d / 2 - .20), (x, (lo + hi) / 2, -d / 2 - .24), (x, hi - .05, -d / 2 - .20), (x, hi, -d / 2 - .02)], 4), .055, 7, 1.5)
box(s, (0, -h / 2 + .12, -d / 2 + .34), (w - .2, .22, .1), .02)
for x in (-1.15, 1.15): tube(s, [(x, -h / 2 - .06, -.9), (x, -h / 2 + .06, -.9)], .1, 8)
for y in range(9): box(s, (0, -h / 2 + .7 + y * .22, d / 2 + .02), (w - .5, .05, .05), .01)   # the grille on its back

s.t = [[u / 3 + .37, v / 3 + .21] for u, v in s.t]                # the enamel is a picture of 3 studs

# BLOCK: a plain black box with soft edges, 1 by 1 by 1 (made as long as it has to be) -- its edge stays thin on a big one
S['Block'] = box(Shape(), (0, 0, 0), (3, 4.2, 3), .07)

# SIGN: eight sides, nothing written on it.  The plate faces -z, its middle at 0
def octagon(s, R, z0, z1):
    a = [pi / 8 + i * pi / 4 for i in range(8)]; v = [(R * math.cos(q), R * math.sin(q)) for q in a]
    for z, g in ((z0, -1), (z1, 1)): s.add([(x, y, z) for x, y in v], [(0, 0, g)] * 8, [(x, y) for x, y in v], [q for i in range(1, 7) for q in ((0, i + 1, i) if g < 0 else (0, i, i + 1))])
    for i in range(8):
        (x, y), (X, Y) = v[i], v[(i + 1) % 8]; no = unit((x + X, y + Y, 0)); s.add([(x, y, z0), (X, Y, z0), (X, Y, z1), (x, y, z1)], [no] * 4, [(0, 0)] * 4, [0, 1, 2, 0, 2, 3])
S['Rim'] = Shape(); octagon(S['Rim'], 1.36, -.03, .03); S['Plate'] = Shape(); octagon(S['Plate'], 1.24, -.05, -.02)
s = S['Pole'] = Shape(); box(s, (0, 3.9, 0), (.17, 7.8, .09), .02)
for y in (6.2, 7.3): tube(s, [(0, y, -.16), (0, y, .09)], .05, 8)

# GARDEN CHAIR: one piece of white plastic.  Stands on y = 0, looks to -z
s = S['Chair'] = Shape(); W = .86
rows = []                                                         # the seat, a little hollow
for z in np.linspace(-.82, .72, 9):
    for x in np.linspace(-W + .02, W - .02, 9): u, v = x / W, (z + .05) / .8; rows.append((x * (1 - .06 * (v + 1)), 1.36 - .075 * (1 - u * u) - .05 * v + (.0 if z > -.75 else -.07), z))
P = A(rows).reshape(9, 9, 3); gz, gx = np.gradient(P, axis=0), np.gradient(P, axis=1); N = np.cross(gz, gx); N /= np.linalg.norm(N, axis=2, keepdims=True)
idx = [q for j in range(8) for i in range(8) for q in (j * 9 + i, (j + 1) * 9 + i, j * 9 + i + 1, j * 9 + i + 1, (j + 1) * 9 + i, (j + 1) * 9 + i + 1)]
s.add(P.reshape(-1, 3), N.reshape(-1, 3), [(0, 0)] * 81, idx); s.add(P.reshape(-1, 3) - A([0, .06, 0]), -N.reshape(-1, 3), [(0, 0)] * 81, [q for k in range(0, len(idx), 3) for q in (idx[k], idx[k + 2], idx[k + 1])])
rim = curve([(-W, 1.33, -.78), (0, 1.27, -.87), (W, 1.33, -.78), (W * .97, 1.30, 0), (W * .88, 1.27, .72), (0, 1.25, .78), (-W * .88, 1.27, .72), (-W * .97, 1.30, 0)], 5, True); tube(s, rim + [rim[0]], .055, 6, 1.5, caps=False)
for g in (-1, 1):
    tube(s, curve([(g * 1.02, 0, -.98), (g * .97, .7, -.90), (g * .95, 1.4, -.84), (g * 1.0, 2.02, -.74), (g * 1.05, 2.16, -.42), (g * 1.04, 2.14, .25), (g * .93, 2.16, .74), (g * .86, 2.3, .95)], 5), [.15 if k < 6 else .125 if k < 14 else .13 for k in range(36)], 8, .62, (1, 0, 0))
    tube(s, curve([(g * .98, 0, 1.06), (g * .90, .7, .90), (g * .84, 1.4, .78), (g * .86, 2.3, .95), (g * .74, 2.95, 1.12), (g * .42, 3.24, 1.2), (0, 3.33, 1.22)], 5), .12, 8, .62, (1, 0, 0))
for k in range(-3, 4): x = k / 3; tube(s, curve([(x * .50, 1.30, .74), (x * .60, 1.95, .86), (x * .66, 2.6, 1.0), (x * .60, 3.29 - .30 * x * x - .10 * abs(x) ** 3, 1.2 - .05 * x * x)], 4), .098, 7, .36, (0, 0, 1))

# LANTERN by the door: hangs on the wall at z = 0, comes out to -z.  Its light (Flame) is a shape of its own
s = S['Lantern'] = Shape(); box(s, (0, 0, -.04), (.34, .85, .08), .03); tube(s, curve([(0, .30, -.05), (0, .52, -.26), (0, .56, -.42)], 5), .035, 7)
c = (0, 0, -.42); q = pi / 4
lathe(s, c, [(.06, .62), (.03, .56)], 8); lathe(s, c, [(.0, -.62), (.05, -.60), (.05, -.54), (.22, -.44), (.24, -.40), (.0, -.399)], 4, q); lathe(s, c, [(.0, .279), (.36, .28), (.33, .32), (.10, .54), (.0, .56)], 4, q)
for a in range(4): x, z = math.cos(q + a * pi / 2), math.sin(q + a * pi / 2); tube(s, [(x * .215 + c[0], -.42, z * .215 + c[2]), (x * .30 + c[0], .30, z * .30 + c[2])], .022, 6)
lathe(S.setdefault('Flame', Shape()), c, [(.17, -.39), (.255, .275)], 4, q)

# DOOR: a dark storm door, 4.1 wide and 8.2 high, hinge at x = 0, stands on y = 0, looks to -z
s = S['Door'] = Shape(); w, h = 4.1, 8.2
for x in (.22, w - .22): box(s, (x, h / 2, 0), (.44, h, .15), .02)
for y, k in ((.42, .84), (3.55, .42), (h - .22, .44)): box(s, (w / 2, y, 0), (w - .8, k, .14), .02)
tube(s, curve([(w - .22, 3.1, -.07), (w - .22, 3.15, -.24), (w - .22, 3.55, -.26), (w - .22, 3.95, -.24), (w - .22, 4.0, -.07)], 4), .05, 7)
s = S['Pane'] = Shape(); box(s, (w / 2, 2.09, 0), (w - .84, 2.52, .03), .005); box(s, (w / 2, 5.87, 0), (w - .84, 4.24, .03), .005)

# FENCE: a post with a ball on it, 4.4 high
s = S['Stake'] = Shape(); lathe(s, (0, 0, 0), [(.13, 0), (.13, 4.42), (.165, 4.43), (.165, 4.55), (.10, 4.68), (0, 4.72)], 12)
for y in (.35, 2.1, 3.9): lathe(s, (0, y, 0), [(.13, -.06), (.158, -.055), (.158, .055), (.13, .06)], 12)

# THE LAWNS: flat, a hand high, round where the path goes by.  x, z in studs from the corner of the yard; the middle of each is what street.json says
def ear(P):                                                       # cuts any outline into triangles
    P = [A(p, float) for p in P]; idx = list(range(len(P))); area = sum(P[i][0] * P[(i + 1) % len(P)][1] - P[(i + 1) % len(P)][0] * P[i][1] for i in range(len(P)))
    if area < 0: idx.reverse()
    cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]); out = []
    while len(idx) > 3:
        for k in range(len(idx)):
            i, j, l = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]; a, b, c = P[i], P[j], P[l]
            if cr(a, b, c) <= 1e-9: continue
            if any(cr(a, b, P[m]) >= -1e-9 and cr(b, c, P[m]) >= -1e-9 and cr(c, a, P[m]) >= -1e-9 for m in idx if m not in (i, j, l)): continue
            out.append((i, j, l)); idx.pop(k); break
        else: raise SystemExit('no ear')
    return out + [tuple(idx)]
LAWN = dict(LawnA=[(.3, 59.7), (93.5, 59.7)] + [tuple(p) for p in curve([(93.5, 59.7), (92, 51), (85, 42), (72, 34.5), (54, 29.5), (34, 27), (15, 26), (.3, 25.7)], 8)][1:],
    LawnB=[(143.7, .8), (101, .8)] + [tuple(p) for p in curve([(101, .8), (99.5, 8), (101, 18), (107, 27), (118, 33.5), (131, 36.5), (143.7, 37)], 8)][1:],
    LawnC=[(.3, .8), (46, .8)] + [tuple(p) for p in curve([(46, .8), (44.5, 5), (37, 9.5), (24, 12.3), (10, 13.3), (.3, 13.5)], 8)][1:])
TALL, where = .16, {}
for k, P in LAWN.items():
    s = S[k] = Shape(); lo, hi = A(P).min(0), A(P).max(0); m = (lo + hi) / 2; where[k] = [float(m[0]), float(m[1]), float(hi[0] - lo[0]), float(hi[1] - lo[1])]
    # squares of 6 studs, so that light worked out corner by corner (web/) has corners to work with
    T = [[tuple(P[i]) for i in t] for t in ear(P)]
    def cut(poly, ax, v):
        a, b = [], []
        for i in range(len(poly)):
            p, q = poly[i], poly[(i + 1) % len(poly)]
            if p[ax] <= v + 1e-9: a.append(p)
            if p[ax] >= v - 1e-9: b.append(p)
            if (p[ax] < v - 1e-9) != (q[ax] < v - 1e-9) and abs(p[ax] - q[ax]) > 1e-9 and abs(p[ax] - v) > 1e-9 and abs(q[ax] - v) > 1e-9: t = (v - p[ax]) / (q[ax] - p[ax]); c = tuple(p[e] + (q[e] - p[e]) * t for e in (0, 1)); a.append(c); b.append(c)
        return a, b
    for t in T:
        parts = [t]
        for ax in (0, 1):
            for v in np.arange(math.ceil(lo[ax] / 6) * 6, hi[ax], 6): parts = [q for p in parts for q in cut(p, ax, v) if len(q) > 2]
        for p in parts: n = len(p); s.add([(x - m[0], TALL / 2, z - m[1]) for x, z in p], [(0, 1, 0)] * n, [(x / 4, z / 4) for x, z in p], [q for i in range(1, n - 1) for q in (0, i + 1, i)])
    n = len(P); far = 0; sign = 1 if sum(P[i][0] * P[(i + 1) % n][1] - P[(i + 1) % n][0] * P[i][1] for i in range(n)) > 0 else -1
    for i in range(n):
        a, b = A(P[i]), A(P[(i + 1) % n]); d = b - a; l = float(np.linalg.norm(d)); no = (sign * d[1] / l, .4, -sign * d[0] / l)
        s.add([(a[0] - m[0], TALL / 2, a[1] - m[1]), (b[0] - m[0], TALL / 2, b[1] - m[1]), (b[0] - m[0], -TALL / 2, b[1] - m[1]), (a[0] - m[0], -TALL / 2, a[1] - m[1])], [unit(no)] * 4, [(far / 4, 0), ((far + l) / 4, 0), ((far + l) / 4, .04), (far / 4, .04)], [0, 1, 2, 0, 2, 3]); far += l

# every triangle turned so that its front is where its corners look
for k, s in S.items():
    P, N, I = A(s.p), A(s.n), A(s.i).reshape(-1, 3); e = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); size = np.linalg.norm(e, axis=1); back = (e * N[I].sum(1)).sum(1) < 0
    I[back] = I[back][:, [0, 2, 1]]; I = I[size > 1e-9]; s.P, s.N, s.T, s.I = P.astype('f4'), N.astype('f4'), A(s.t).astype('f4'), I.astype('u4')
    # Roblox holds a shape by the middle of the box round it
    lo, hi = P.min(0), P.max(0); s.mid, s.size = (lo + hi) / 2, hi - lo
raw = b''; views, acc, meshes, nodes = [], [], [], []
def put(a, kind, target, **o):
    global raw
    raw += b'\0' * (-len(raw) % 4); views.append(dict(buffer=0, byteOffset=len(raw), byteLength=a.nbytes, target=target)); raw += a.tobytes(); acc.append(dict(bufferView=len(views) - 1, componentType=5125 if a.dtype == np.uint32 else 5126, count=len(a) if a.ndim > 1 else a.size, type=kind, **o)); return len(acc) - 1
for k, s in S.items():
    q = s.P - s.mid.astype('f4'); at = dict(POSITION=put(q, 'VEC3', 34962, min=q.min(0).tolist(), max=q.max(0).tolist()), NORMAL=put(s.N, 'VEC3', 34962), TEXCOORD_0=put(s.T, 'VEC2', 34962))
    meshes.append(dict(name=k, primitives=[dict(attributes=at, indices=put(s.I.reshape(-1), 'SCALAR', 34963))])); nodes.append(dict(name=k, mesh=len(meshes) - 1))
g = json.dumps(dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(raw))])).encode(); g += b' ' * (-len(g) % 4); raw += b'\0' * (-len(raw) % 4)
open(sys.argv[1], 'wb').write(struct.pack('<4sIII4s', b'glTF', 2, 28 + len(g) + len(raw), len(g), b'JSON') + g + struct.pack('<I4s', len(raw), b'BIN\0') + raw)
r = lambda a, k: [round(float(v), k) for v in a.reshape(-1)]
json.dump({k: dict(size=r(s.size, 4), mid=r(s.mid, 4), p=r(s.P - s.mid.astype('f4'), 3), n=r(s.N, 2), t=r(s.T, 3), i=s.I.reshape(-1).tolist()) for k, s in S.items()}, open(sys.argv[2], 'w'), separators=(',', ':'))
for k, s in S.items(): print('%-8s size %s  middle %s  %d triangles' % (k, [round(float(v), 3) for v in s.size], [round(float(v), 3) for v in s.mid], len(s.I)))
print('middles of the lawns in the yard, for Street.luau:', {k: [round(v, 3) for v in w[:2]] for k, w in where.items()})
