# the shapes of the places to find (src/shared/Finds.luau): walls with windows, a doorway with a round top, a picket fence, the wall with the arches, a trash can and
# a paint bucket, and the furniture of the pile.  All of it worked out here, nothing bought or borrowed.
# python finds_shapes.py OUT.glb OUT.json   Studs; up is Y, and everything stands on y = 0 unless it says otherwise.  The json is the same shapes for the page (web/)
import os; from shapes import *
rnd = np.random.default_rng(11); S = {}
def shape(k): s = S[k] = Shape(); return s
# a board: like box, with the grain of the wood running along one of its sides (0 x, 1 y, 2 z).  W: studs to one picture
W = 6.
def board(s, mid, size, grain, r=.03, turn=np.eye(3)):
    a = len(s.p); box(s, mid, size, r, turn); q = rnd.random(2)
    for i in range(a, len(s.p)):
        p, n = turn.T @ (A(s.p[i]) - A(mid, float)), np.abs(turn.T @ A(s.n[i])); k = int(np.argmax(n)); o = [x for x in (0, 1, 2) if x != k and x != grain]
        s.t[i] = [p[grain] / W + q[0], p[o[0]] / W + q[1]] if k != grain else [p[o[0]] / W * .3 + q[0], p[o[-1]] / W + q[1]]
    return s
def rod(s, pts, ra, n=10, **o):                                  # the same for something round
    a = len(s.p); tube(s, pts, ra, n, **o); m = float(np.max(ra)); q = rnd.random(2)
    for i in range(a, len(s.p)): u, v = s.t[i]; s.t[i] = [v / W + q[0], u * 2 * pi * m / W + q[1]]
    return s
# a cushion: a ball blown up into a box.  e: how square it is (small: very), T: studs to one picture of the cloth
def puff(s, mid, size, e=.32, n=12, turn=np.eye(3), T=2.4):
    f = lambda c: math.copysign(abs(c) ** e, c); h = A(size, float) / 2; mid = A(mid, float); q = rnd.random(2); rows = []
    g = lambda c, x: math.copysign(abs(c) ** (2 - e), c) / h[x]
    for i in range(n + 1):
        a = -pi / 2 + pi * i / n; row = []
        for j in range(2 * n + 1):
            b = 2 * pi * j / (2 * n); ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
            row.append((A([f(ca) * f(cb) * h[0], f(sa) * h[1], f(ca) * f(sb) * h[2]]), unit([g(ca, 0) * math.copysign(abs(cb) ** (2 - e), cb), g(sa, 1), g(ca, 2) * math.copysign(abs(sb) ** (2 - e), sb)])))
        rows.append(row)
    for i in range(n):
        for j in range(2 * n):
            c = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]; m = np.abs(sum(v[1] for v in c)); k = int(np.argmax(m)); o = [x for x in (0, 1, 2) if x != k]
            s.add([turn @ v[0] + mid for v in c], [turn @ v[1] for v in c], [[v[0][o[0]] / T + q[0], v[0][o[1]] / T + q[1]] for v in c], [0, 1, 2, 0, 2, 3])
    return s
rx, ry, rz = (lambda d: turned('x', math.radians(d))), (lambda d: turned('y', math.radians(d))), (lambda d: turned('z', math.radians(d)))

# THE COURTYARD.  A wall with windows in it, 12 wide, each storey 10.5 high, looking to -z: real holes, a stud deep; what is behind them is black (Finds).
# The wallpaper is 3 studs to a picture and runs on from one to the next.  The top is at y = 10.5 * n
WIDE, HIGH, DEEP = 12., 10.5, 1.; hw, h0, h1 = 2.5, 2.1, 8.1
def flatwall(s, x0, x1, y0, y1, top, nx=1, ny=1):
    if x1 - x0 < 1e-6 or y1 - y0 < 1e-6: return
    for i in range(nx):
        for j in range(ny):
            a, b, c, d = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx, y0 + (y1 - y0) * j / ny, y0 + (y1 - y0) * (j + 1) / ny
            s.add([(a, c, 0), (b, c, 0), (b, d, 0), (a, d, 0)], [(0, 0, -1)] * 4, [(-x / 3, (top - y) / 3) for x, y in ((a, c), (b, c), (b, d), (a, d))], [0, 1, 2, 0, 2, 3])
for n in (1, 2, 3, 4):
    s = shape('Windows%d' % n); top = HIGH * n
    for k in range(n):
        y = HIGH * k; x = WIDE / 2
        flatwall(s, -x, x, y, y + h0, top, 4); flatwall(s, -x, x, y + h1, y + HIGH, top, 4); flatwall(s, -x, -hw, y + h0, y + h1, top, 1, 2); flatwall(s, hw, x, y + h0, y + h1, top, 1, 2)
        for a, b, no in (((-hw, y + h0), (hw, y + h0), (0, 1, 0)), ((-hw, y + h1), (hw, y + h1), (0, -1, 0)), ((-hw, y + h0), (-hw, y + h1), (1, 0, 0)), ((hw, y + h0), (hw, y + h1), (-1, 0, 0))):
            l = abs(b[0] - a[0]) + abs(b[1] - a[1]); s.add([(*a, 0), (*b, 0), (*b, DEEP), (*a, DEEP)], [no] * 4, [(0, 0), (l / 3, 0), (l / 3, DEEP / 3), (0, DEEP / 3)], [0, 1, 2, 0, 2, 3])
# the same wall with a doorway that is round at the top
s = shape('Portal'); r, y0 = 2.85, 5.65; n = 16; x = WIDE / 2; top = HIGH
flatwall(s, -x, -r, 0, y0, top, 1, 2); flatwall(s, r, x, 0, y0, top, 1, 2)
a = [pi * i / n for i in range(n + 1)]; rim = [(-math.cos(q) * r, y0 + math.sin(q) * r) for q in a]
out = []
for (X, Y) in rim:                                                # from the round edge straight out to the square one
    dx, dy = X, Y - y0; k = min(x / abs(dx) if abs(dx) > 1e-9 else 9e9, (top - y0) / dy if dy > 1e-9 else 9e9); out.append((dx * k, y0 + dy * k))
def tri(*v): s.add([(p[0], p[1], 0) for p in v], [(0, 0, -1)] * len(v), [(-p[0] / 3, (top - p[1]) / 3) for p in v], [0, 1, 2] if len(v) == 3 else [0, 1, 2, 0, 2, 3])
for i in range(n):
    tri(rim[i], out[i], out[i + 1], rim[i + 1])
    for c in ((-x, top), (x, top)):
        if (abs(abs(out[i][0]) - x) < 1e-6) != (abs(abs(out[i + 1][0]) - x) < 1e-6) and (c[0] < 0) == (out[i][0] + out[i + 1][0] < 0): tri(out[i], c, out[i + 1])
for i in range(n): p, q = rim[i], rim[i + 1]; no = lambda w: (math.cos(w), -math.sin(w), 0); s.add([(*p, 0), (*q, 0), (*q, DEEP), (*p, DEEP)], [no(a[i]), no(a[i + 1]), no(a[i + 1]), no(a[i])], [(a[i] * r / 3, 0), (a[i + 1] * r / 3, 0), (a[i + 1] * r / 3, DEEP / 3), (a[i] * r / 3, DEEP / 3)], [0, 1, 2, 0, 2, 3])
for g in (-1, 1): s.add([(g * r, 0, 0), (g * r, y0, 0), (g * r, y0, DEEP), (g * r, 0, DEEP)], [(-g, 0, 0)] * 4, [(0, 0), (y0 / 3, 0), (y0 / 3, DEEP / 3), (0, DEEP / 3)], [0, 1, 2, 0, 2, 3])
# PICKETS: 6 studs of a white garden fence, 3.6 high, pointed boards on two rails.  It looks to -z
s = shape('Pickets')
for k in range(7):
    x = -3 + 6 * (k + .5) / 7; w, h, t = .31, 3.6 + rnd.normal(0, .025), .075; lean = rz(rnd.normal(0, .45)); P = [(-w, 0), (w, 0), (w, h - .52), (0, h), (-w, h - .52)]
    for z, g in ((-t, -1), (t, 1)): s.add([lean @ A([a, b, z]) + A([x, .1, 0]) for a, b in P], [(0, 0, g)] * 5, [(b / W + k * .13, a / W + k * .31) for a, b in P], [0, 1, 2, 0, 2, 4, 4, 2, 3])
    for i in range(5): (a, b), (c, d) = P[i], P[(i + 1) % 5]; no = unit((d - b, a - c, 0)); s.add([lean @ A(v) + A([x, .1, 0]) for v in ((a, b, -t), (c, d, -t), (c, d, t), (a, b, t))], [no] * 4, [(b / W, 0), (d / W, 0), (d / W, .03), (b / W, .03)], [0, 1, 2, 0, 2, 3])
for y in (.95, 2.55): board(s, (0, y, .15), (6, .42, .15), 0, .02)

# THE ARCHES: 9 studs of the wall in the photo, looking to -x and +x.  Half a wall, then nothing, then a beam with a round bite taken out of it; over that you see the ceiling
BAY, T, HALF, LOW, UP, R, RISE = 9., .9, 3.6, 6.1, 8.45, 2.5, 1.55
def bay(s, half):
    n, z0, z1 = 14, -BAY / 2, BAY / 2; uv = lambda z, y: (z / 6, (9.15 - y) / 6)
    def q(pts, no, u): s.add(pts, [no] * len(pts), u, [0, 1, 2, 0, 2, 3][:3 * (len(pts) - 2)])
    for g in (-1, 1):
        x = g * T / 2
        if half:
            for i in range(3): a, b = z0 + BAY * i / 3, z0 + BAY * (i + 1) / 3; q([(x, 0, a), (x, 0, b), (x, HALF, b), (x, HALF, a)], (g, 0, 0), [uv(a, 0), uv(b, 0), uv(b, HALF), uv(a, HALF)])
        for a, b in ((z0, -R), (R, z1)): q([(x, LOW, a), (x, LOW, b), (x, UP, b), (x, UP, a)], (g, 0, 0), [uv(a, LOW), uv(b, LOW), uv(b, UP), uv(a, UP)])
        for i in range(n):
            a, b = pi * i / n, pi * (i + 1) / n; p = [(-math.cos(w) * R, LOW + math.sin(w) * RISE) for w in (a, b)]
            q([(x, p[0][1], p[0][0]), (x, p[1][1], p[1][0]), (x, UP, p[1][0]), (x, UP, p[0][0])], (g, 0, 0), [uv(p[0][0], p[0][1]), uv(p[1][0], p[1][1]), uv(p[1][0], UP), uv(p[0][0], UP)])
    for i in range(n):
        a, b = pi * i / n, pi * (i + 1) / n; f = lambda w: (-math.cos(w) * R, LOW + math.sin(w) * RISE); no = lambda w: unit((0, -math.sin(w) / RISE, math.cos(w) / R)); p, r_ = f(a), f(b)
        s.add([(-T / 2, p[1], p[0]), (T / 2, p[1], p[0]), (T / 2, r_[1], r_[0]), (-T / 2, r_[1], r_[0])], [no(a), no(a), no(b), no(b)], [(0, a / 3), (T / 6, a / 3), (T / 6, b / 3), (0, b / 3)], [0, 1, 2, 0, 2, 3])
    for a, b in ((z0, -R), (R, z1)): q([(-T / 2, LOW, a), (T / 2, LOW, a), (T / 2, LOW, b), (-T / 2, LOW, b)], (0, -1, 0), [(0, a / 6), (T / 6, a / 6), (T / 6, b / 6), (0, b / 6)])
    for y in ((UP, HALF) if half else (UP,)): q([(-T / 2, y, z0), (T / 2, y, z0), (T / 2, y, z1), (-T / 2, y, z1)], (0, 1, 0), [(0, z0 / 6), (T / 6, z0 / 6), (T / 6, z1 / 6), (0, z1 / 6)])
bay(shape('Arches'), True); bay(shape('Archway'), False)
board(shape('Post'), (0, 9.15 / 2, 0), (1.25, 9.15, 1.25), 1, .05)
# a big dark red trash can, open, and a paint bucket with a label
s = shape('Can'); lathe(s, (0, 0, 0), [(0, .02), (1.12, .02), (1.18, .12), (1.44, 2.86), (1.52, 2.90), (1.62, 2.92), (1.64, 3.0), (1.62, 3.12), (1.54, 3.14), (1.46, 3.06), (1.40, 2.9), (1.12, .3), (0, .28)], 28)
for a in range(4):
    c = turned('y', a * pi / 2 + .4)
    for d in (-.5, -.25, 0, .25, .5): q = turned('y', d * .62) @ A([1., 0, 0]); tube(s, [c @ (q * 1.19 + A([0, .2, 0])), c @ (q * 1.42 + A([0, 2.55, 0]))], .035, 5)
    if a % 2: q = c @ A([1., 0, 0]); p = c @ A([0, 0, 1.]); tube(s, curve([q * 1.5 + p * .5 + A([0, 2.62, 0]), q * 1.92 + p * .42 + A([0, 2.7, 0]), q * 1.92 - p * .42 + A([0, 2.7, 0]), q * 1.5 - p * .5 + A([0, 2.62, 0])], 5), .09, 7)
s = shape('Bucket'); lathe(s, (0, 0, 0), [(0, .03), (.70, .03), (.72, 0), (.74, .06), (.79, 1.72), (.83, 1.74), (.84, 1.79), (.81, 1.82), (.74, 1.78), (.70, .1), (0, .08)], 24)
tube(s, curve([(.82, 1.6, 0), (.80, 1.2, -.55), (0, .82, -.92), (-.80, 1.2, -.55), (-.82, 1.6, 0)], 6), .025, 5)
lathe(shape('Label'), (0, 0, 0), [(.762, .32), (.80, 1.42)], 24)

# THE FURNITURE.  LADDER: a dining chair with a ladder for a back.  It looks to -z
def ladder(s, seat, high, w0, w1, d, slats):
    for g in (-1, 1):
        rod(s, curve([(g * w1, 0, d + .16), (g * (w1 - .01), seat, d), (g * (w1 - .02), (seat + high) / 2, d + .10), (g * (w1 - .02), high, d + .36)], 6), [.085] * 18 + [.06], 9); rod(s, [(g * w0, 0, -d - .04), (g * w0, seat - .02, -d)], [.062, .085], 9)
        for y in (.32, .60): rod(s, [(g * w0, seat * y, -d), (g * w1, seat * y, d + .04)], .042, 7)
    for y in (.38, .66): rod(s, [(-w0, seat * y, -d), (w0, seat * y, -d)], .045, 7)
    rod(s, [(-w1, seat * .5, d + .06), (w1, seat * .5, d + .06)], .042, 7)
    board(s, (0, seat, 0), (2 * w0 + .24, .13, 2 * d + .22), 0, .05)
    for k in range(slats):
        y = seat + (high - seat) * (k + 1.05) / (slats + .35); z = d + .10 + .26 * max(0, (y - (seat + high) / 2) / ((high - seat) / 2)) - (.05 if y < (seat + high) / 2 else 0)
        for i in range(4): x0, x1 = -w1 + 2 * w1 * i / 4, -w1 + 2 * w1 * (i + 1) / 4; b = lambda x: .10 * (1 - (x / w1) ** 2); board(s, ((x0 + x1) / 2, y, z + (b(x0) + b(x1)) / 2), (w1 / 2 + .01, .26, .05), 0, .012, turned('y', -math.atan2(b(x1) - b(x0), w1 / 2)))
ladder(shape('Ladder'), 1.52, 3.45, .68, .62, .62, 4); ladder(shape('Stool'), 2.45, 4.0, .60, .56, .56, 3)
# RECLINER: a fat old one.  CLUB: a low leather one.  SOFA
s = shape('Recliner'); puff(s, (0, .62, .2), (2.5, 1.0, 2.5), .2); puff(s, (0, 2.1, 1.42), (2.5, 3.0, .6), .3, turn=rx(12))
for g in (-1, 1): puff(s, (g * 1.45, 1.0, -.10), (.56, 1.5, 2.6), .3)
# CUSHIONS: what lies on it, a little paler, and CORD: a seam round the headrest
s = shape('Cushions'); puff(s, (0, 1.42, -.42), (1.86, .85, 2.35), .5); puff(s, (0, 2.12, .92), (1.8, 1.15, 1.0), .55, turn=rx(12)); puff(s, (0, 3.12, 1.05), (2.3, 1.2, 1.25), .55, turn=rx(12))
puff(s, (0, .66, -1.36), (2.1, 1.15, .42), .3)
for g in (-1, 1): puff(s, (g * 1.55, 2.0, -.35), (.9, .72, 2.9), .6)
s = shape('Cord'); t = rx(12); tube(s, [t @ A([math.copysign(abs(math.cos(a)) ** .4, math.cos(a)) * 1.0, math.copysign(abs(math.sin(a)) ** .4, math.sin(a)) * .46, -.56]) + A([0, 3.12, 1.05]) for a in np.linspace(0, 2 * pi, 29)], .024, 5)
s = shape('Club'); puff(s, (0, .55, .05), (3.1, .8, 2.7), .2); puff(s, (0, 1.12, -.25), (1.9, .62, 2.1), .3); puff(s, (0, 1.72, 1.0), (2.2, 1.7, .72), .3, turn=rx(10))
for g in (-1, 1): puff(s, (g * 1.3, 1.02, .0), (.66, 1.65, 2.75), .26)
for x in (-1.25, 1.25):
    for z in (-1.05, 1.1): rod(s, [(x, 0, z), (x, .22, z)], [.07, .1], 8)
s = shape('Sofa'); puff(s, (0, .6, .05), (6.2, .95, 2.7), .16); puff(s, (0, 1.95, 1.05), (5.4, 1.9, .8), .22, turn=rx(10))
for g in (-1, 1): puff(s, (g * 1.32, 1.28, -.2), (2.6, .66, 2.2), .3); puff(s, (g * 1.32, 2.15, .82), (2.6, 1.5, .7), .36, turn=rx(12)); puff(s, (g * 2.9, 1.2, .02), (.8, 1.75, 2.75), .28)
# CASE: a bookcase with nothing in it, open to -z.  CUPBOARD: with a door that hangs open.  CHEST: drawers.  CRATE: a big box of boards on a pallet
def case(s, w, h, d, shelves):
    for g in (-1, 1): board(s, (g * (w / 2 - .06), h / 2, 0), (.12, h, d), 1, .015)
    for y in [.06, h - .06] + shelves: board(s, (0, y, 0), (w - .24, .12, d - .04), 0, .015)
    board(s, (0, h / 2, d / 2 - .03), (w - .2, h - .1, .05), 1, .01)
case(shape('Case'), 2.5, 5.0, 1.35, [1.7, 3.3])
s = shape('Inside'); box(s, (0, 2.5, .60), (2.24, 4.76, .02), .004)
for g in (-1, 1): box(s, (g * 1.125, 2.5, .20), (.02, 4.76, .80), .004)
for y in (.13, 1.63, 1.77, 3.23, 3.37, 4.87): box(s, (0, y, .20), (2.24, .02, .80), .004)
s = shape('Cupboard'); case(s, 2.8, 3.5, 1.5, [1.8]); t = turned('y', math.radians(-105)); board(s, A([1.38, 1.75, -.76]) + t @ A([-.68, 0, -.04]), (1.36, 3.36, .10), 1, .02, t); board(s, (-.7, 1.75, -.79), (1.36, 3.36, .10), 1, .02)
s = shape('Chest'); board(s, (0, 1.35, 0), (3.5, 2.5, 1.5), 0, .03); board(s, (0, 2.64, -.02), (3.7, .12, 1.64), 0, .03)
for k in range(3):
    for g in (-1, 1): board(s, (g * .86, .55 + k * .78, -.77), (1.62, .70, .08), 0, .03); rod(s, [(g * .86 - .2, .58 + k * .78, -.86), (g * .86 + .2, .58 + k * .78, -.86)], .04, 7)
for x in (-1.6, 1.6):
    for z in (-.6, .6): board(s, (x, .06, z), (.16, .16, .16), 1, .02)
s = shape('Crate')
for z in (-1.35, 0, 1.35): board(s, (0, .22, z), (4.4, .28, .28), 0, .02)
for x in np.linspace(-1.95, 1.95, 6): board(s, (x, .42, 0), (.6, .10, 3.0), 2, .01); board(s, (x, .05, 0), (.6, .10, 3.0), 2, .01)
for k, y in enumerate((1.02, 2.12, 3.22)):
    for z in (-1.44, 1.44): board(s, (0, y, z), (4.3, 1.08, .10), 0, .012)
    for x in (-2.1, 2.1): board(s, (x, y, 0), (.10, 1.08, 2.78), 2, .012)
for x in (-2.02, 0, 2.02): board(s, (x, 2.12, -1.53), (.34, 3.3, .09), 1, .012); board(s, (x, 2.12, 1.53), (.34, 3.3, .09), 1, .012)
board(s, (0, 3.82, 0), (4.4, .10, 3.1), 0, .012)
# STRAP: two steel bands round it
s = shape('Strap')
for y in (1.02, 3.22):
    for z in (-1.60, 1.60): box(s, (0, y, z), (4.42, .15, .03), .008)
    for x in (-2.17, 2.17): box(s, (x, y, 0), (.03, .15, 3.2), .008)
# TELLY and its TUBE: a television of 1990.  TORCH and its BOWL: a lamp that lights the ceiling
s = shape('Telly'); w, h = 2.5, 2.1; box(s, (0, h / 2, .1), (w, h, 1.0), .07); box(s, (0, h / 2 + .02, .85), (w * .78, h * .8, .9), .2)
for a, b in (((0, h - .12, -.44), (w, .24, .14)), ((0, .17, -.44), (w, .34, .14)), ((-w / 2 + .11, h / 2, -.44), (.22, h, .14)), ((w / 2 - .11, h / 2, -.44), (.22, h, .14))): box(s, a, b, .04)
for x in (.55, .75, .95): box(s, (x, .17, -.53), (.10, .07, .04), .01)
s = shape('Tube'); m = 8; X, Y = 1.03, .77; P = [(X * (i / m * 2 - 1), Y * (j / m * 2 - 1) + 1.16, -.40 - .10 * (1 - (i / m * 2 - 1) ** 2) * (1 - (j / m * 2 - 1) ** 2)) for i in range(m + 1) for j in range(m + 1)]
s.add(P, [unit((p[0] * .12, (p[1] - 1.16) * .12, -1)) for p in P], [(0, 0)] * len(P), [q for i in range(m) for j in range(m) for q in (i * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j + 1, (i + 1) * (m + 1) + j)])
lathe(shape('Torch'), (0, 0, 0), [(0, 0), (.62, 0), (.64, .08), (.3, .16), (.07, .22), (.05, .3), (.045, 5.1), (.12, 5.14), (.14, 5.3), (0, 5.31)], 18); tube(S['Torch'], [(math.cos(a) * .75, 5.70, math.sin(a) * .75) for a in np.linspace(0, 2 * pi, 25)], .035, 5)
lathe(shape('Bowl'), (0, 5.3, 0), [(0, -.02), (.14, 0), (.42, .12), (.72, .38), (.74, .40), (.70, .39), (.40, .16), (0, .06)], 22)
# the door of the pit room: a frame for a hole 3.5 wide and 7.4 high, and the door itself, hinge at x = 0, 3.44 wide
s = shape('Frame')
for g in (-1, 1): board(s, (g * 1.9, 3.85, 0), (.34, 7.7, .9), 1, .03)
board(s, (0, 7.56, 0), (3.46, .34, .9), 0, .03)
s = shape('Leaf'); w, h = 3.44, 7.36; board(s, (w / 2, h / 2, 0), (w, h, .16), 1, .02)
tube(s, [(w - .3, 3.35, -.24), (w - .3, 3.35, .24)], .05, 8)
for z in (-.24, .24): lathe(s, (w - .3, 3.35, z), [(0, -.11), (.09, -.08), (.12, 0), (.09, .08), (0, .11)], 10)

# what they wear: a picture (finds_textures.py) and what colour it is there.  A second one of the same shape has a name of its own
OAK, PINE, BROWN, DARK, CHAIR = (198, 152, 104), (214, 170, 116), (122, 80, 52), (84, 57, 43), (150, 98, 60)
WEARS = dict(Windows1=('olive', (206, 204, 198)), Windows2=('olive',), Windows3=('olive',), Windows4=('olive',), Portal=('olive', (206, 204, 198)), Pickets=('wood', (168, 160, 146)), Arches=('plaster',),
    Crate=('wood', PINE), Case=('wood', BROWN), Cupboard=('wood', OAK), Chest=('wood', DARK), Trunk=('wood', (116, 108, 78), 'Chest'), Ladder=('wood', CHAIR), Stool=('wood', (132, 86, 54)), Frame=('wood', (104, 66, 42)), Leaf=('wood', (120, 76, 48)),
    Recliner=('cloth', (176, 138, 74)), Cushions=('cloth', (244, 210, 134)), Club=('cloth', (156, 168, 154)), Cord=(None, (120, 94, 50)), Strap=(None, (42, 38, 34)), Inside=(None, (52, 33, 22)), Sofa=('cloth', (82, 84, 88)),
    Can=(None, (46, 22, 27)), Bucket=(None, (158, 156, 148)), Label=(None, (62, 86, 94)), Telly=(None, (44, 41, 39)), Tube=(None, (30, 36, 34)), Torch=(None, (28, 26, 25)), Bowl=(None, (206, 218, 224)))
S = {k: s for k, s in S.items() if k in WEARS}
for s in S.values():                                             # corners that are the same become one
    v = np.round(np.hstack([A(s.p, float), A(s.n, float), A(s.t, float)]), 4); _, first, to = np.unique(v, axis=0, return_index=True, return_inverse=True)
    s.p, s.n, s.t, s.i = [[a[i] for i in first] for a in (s.p, s.n, s.t)] + [to.reshape(-1)[A(s.i)].tolist()]
write(S, sys.argv[1], sys.argv[2]); J = json.load(open(sys.argv[2]))
for k, w in WEARS.items():
    if len(w) > 2: J[k] = dict(of=w[2])
    J[k]['pic'], J[k]['color'] = w[0] or '', list(w[1] if len(w) > 1 else (255, 255, 255))
json.dump(J, open(sys.argv[2], 'w'), separators=(',', ':'))
# where the middle of each lies from the spot it stands on: Roblox puts a shape by its middle
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../src/shared/Middles.luau'), 'w').write('--!strict\n-- made by tools/finds_shapes.py: from the spot a shape stands on to its middle\nreturn {\n' + ''.join('\t%s = { %s },\n' % (k, ', '.join('%.4f' % v for v in s.mid)) for k, s in [(k, S[w[2] if len(w) > 2 else k]) for k, w in WEARS.items()]) + '} :: { [string]: { number } }\n')
print(sum(len(s.I) for s in S.values()), 'triangles in all')
