# shapes out of numbers: boxes with soft edges, tubes, things turned on a lathe, and the file Roblox takes (glb).  Used by street_shapes.py and finds_shapes.py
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

def write(S, glb, js):
    # every triangle turned so that its front is where its corners look
    for k, s in S.items():
        P, N, I = A(s.p), A(s.n), A(s.i).reshape(-1, 3); e = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); size = np.linalg.norm(e, axis=1); back = (e * N[I].sum(1)).sum(1) < 0
        I[back] = I[back][:, [0, 2, 1]]; I = I[size > 1e-9]; s.P, s.N, s.T, s.I = P.astype('f4'), N.astype('f4'), A(s.t).astype('f4'), I.astype('u4')
        # Roblox holds a shape by the middle of the box round it
        lo, hi = P.min(0), P.max(0); s.mid, s.size = (lo + hi) / 2, hi - lo
    raw = b''; views, acc, meshes, nodes = [], [], [], []
    def put(a, kind, target, **o):
        nonlocal raw
        raw += b'\0' * (-len(raw) % 4); views.append(dict(buffer=0, byteOffset=len(raw), byteLength=a.nbytes, target=target)); raw += a.tobytes(); acc.append(dict(bufferView=len(views) - 1, componentType=5125 if a.dtype == np.uint32 else 5126, count=len(a) if a.ndim > 1 else a.size, type=kind, **o)); return len(acc) - 1
    # Roblox turns whatever it is given half round, so that its front is at -z: it gets them turned half round already (tests/way.py)
    TURN = np.array([-1, 1, -1], 'f4')
    for k, s in S.items():
        q = (s.P - s.mid.astype('f4')) * TURN; at = dict(POSITION=put(q, 'VEC3', 34962, min=q.min(0).tolist(), max=q.max(0).tolist()), NORMAL=put(s.N * TURN, 'VEC3', 34962), TEXCOORD_0=put(s.T, 'VEC2', 34962))
        meshes.append(dict(name=k, primitives=[dict(attributes=at, indices=put(s.I.reshape(-1), 'SCALAR', 34963))])); nodes.append(dict(name=k, mesh=len(meshes) - 1))
    g = json.dumps(dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(raw))])).encode(); g += b' ' * (-len(g) % 4); raw += b'\0' * (-len(raw) % 4)
    open(glb, 'wb').write(struct.pack('<4sIII4s', b'glTF', 2, 28 + len(g) + len(raw), len(g), b'JSON') + g + struct.pack('<I4s', len(raw), b'BIN\0') + raw)
    r = lambda a, k: [round(float(v), k) for v in a.reshape(-1)]
    json.dump({k: dict(size=r(s.size, 4), mid=r(s.mid, 4), p=r(s.P - s.mid.astype('f4'), 3), n=r(s.N, 2), t=r(s.T, 3), i=s.I.reshape(-1).tolist()) for k, s in S.items()}, open(js, 'w'), separators=(',', ':'))
    for k, s in S.items(): print('%-8s size %s  middle %s  %d triangles' % (k, [round(float(v), 3) for v in s.size], [round(float(v), 3) for v in s.mid], len(s.I)))
