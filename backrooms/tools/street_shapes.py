# every shape of the street and the house front: street lamp, fridge, sign, garden chair, lantern, door, fence posts and the lawns.  All of it worked out here, nothing bought or borrowed.
# python street_shapes.py OUT.glb OUT.json   Studs; up is Y.  The json is the same shapes for the page (web/)
import sys; from shapes import *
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

write(S, sys.argv[1], sys.argv[2])
print('middles of the lawns in the yard, for Street.luau:', {k: [round(v, 3) for v in w[:2]] for k, w in where.items()})
