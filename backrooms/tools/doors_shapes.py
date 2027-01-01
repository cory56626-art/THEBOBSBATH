# the doors of the yellow rooms: a leaf with six panels and no hole anywhere, its knobs and hinges, the frame round it, and what is left when he has been
# through it.  All of it worked out here, nothing bought or borrowed.   python doors_shapes.py OUT.glb OUT.json   Studs
import os; from shapes import *
W, H, D, WALL = 3.72, 8.42, .17, .6                                # the leaf, and how thick a wall is
S = {}; LOOK = {}
def shape(k, color, pic=''): s = S[k] = Shape(); LOOK[k] = (color, pic); return s
# THE LEAF stands in the middle of the wall, its foot at 0.  First a board from edge to edge, so nothing ever shows through it, then the wood on both faces of it
s = shape('Leaf', (176, 140, 98), 'wood'); box(s, (0, H / 2, 0), (W, H, .09), .004)
SIDE, MID = .50, .40; rails = [(0, .98), (3.5, 4.22), (6.45, 6.88), (7.96, H)]
for g in (-1, 1):
    z = g * (.045 + .02); t = .04
    for x in (-(W - SIDE) / 2, (W - SIDE) / 2): box(s, (x, H / 2, z), (SIDE, H, t), .012)
    box(s, (0, H / 2, z), (MID, H, t), .012)
    for a, b in rails: box(s, (0, (a + b) / 2, z - g * .001), (W - .02, b - a, t), .012)
    for (_, a), (b, _) in zip(rails, rails[1:]):                    # the panels lie back a little, with a step round each
        w = (W - 2 * SIDE - MID) / 2
        for x in (-(MID + w) / 2, (MID + w) / 2):
            box(s, (x, (a + b) / 2, g * .052), (w - .07, b - a - .07, .022), .008)
            box(s, (x, (a + b) / 2, g * .062), (w - .34, b - a - .34, .03), .014)
# KNOBS AND HINGES.  The hinges are at -x
s = shape('Brass', (150, 118, 58))
def knob(g):
    k = lathe(Shape(), (0, 0, 0), [(.0, 0), (.2, 0), (.215, .02), (.2, .045), (.075, .055), (.066, .17), (.10, .20), (.165, .235), (.19, .29), (.175, .345), (.12, .38), (.0, .392)], 20)
    f = lambda v: [v[0] * g, v[2], v[1] * g]
    s.add([A(f(p)) + A((W / 2 - .3, 3.86, g * D / 2)) for p in k.p], [f(n) for n in k.n], k.t, k.i)
knob(1); knob(-1)
for y in (.9, 4.3, 7.6):
    for g in (-1, 1): box(s, (-W / 2 + .1, y, g * (D / 2 + .004)), (.2, .5, .016), .004)
    for q in range(3): lathe(s, (-W / 2 - .0, y - .25 + q * .17, D / 2 + .03), [(.0, 0), (.042, 0), (.042, .155), (.0, .155)], 10)
# THE FRAME: boards that line the wall, and a flat moulding round both sides
s = shape('Frame', (206, 190, 146)); IN = W / 2 - .01; L = .07; C = .44; top = H - .01; deep = WALL + .04
for g in (-1, 1): box(s, (g * (IN + L / 2), (top + L) / 2, 0), (L, top + L, deep), .006)
box(s, (0, top + L / 2, 0), (2 * IN + 2 * L, L, deep), .006)
for g in (-1, 1):
    z = g * (WALL / 2 + .035)
    for x in (-1, 1): box(s, (x * (IN + .035 + C / 2), (top + .035 + C) / 2, z), (C, top + .035 + C, .07), .018); box(s, (x * (IN + .035 + C - .06), (top + .035 + C) / 2, z + g * .03), (.11, top + .035 + C, .05), .016)
    box(s, (0, top + .035 + C / 2, z), (2 * IN + .07, C, .07), .018); box(s, (0, top + .035 + C - .06, z + g * .03), (2 * IN + .07 + 2 * C - .02, .11, .05), .016)
# WHAT IS LEFT.  Long splinters of it, torn along the grain, and the strip that still hangs on the hinges
rng = np.random.default_rng(5)
def torn(s, w, h, cut, thick=.13):                                  # a board w wide and h high with ragged ends.  cut: how ragged
    n = max(4, int(w / .16)); xs = np.linspace(-w / 2, w / 2, n + 1); up = [(x, h / 2 - rng.uniform(0, cut) * (1 if i % 2 else .25)) for i, x in enumerate(xs)]; dn = [(x, -h / 2 + rng.uniform(0, cut) * (.25 if i % 2 else 1)) for i, x in enumerate(xs)]
    P = [(float(x + (rng.uniform(-.03, .03) if 0 < i % (n + 1) < n else 0)), float(y)) for i, (x, y) in enumerate(up + dn[::-1])]
    tri = ear(P); k = len(P)
    for g in (-1, 1): s.add([(x, y, g * thick / 2) for x, y in P], [(0, 0, g)] * k, [(x, y) for x, y in P], [q for t in tri for q in t])
    for i in range(k):
        a, b = P[i], P[(i + 1) % k]; d = A(b) - A(a); c = sum(P[q][0] * P[(q + 1) % k][1] - P[(q + 1) % k][0] * P[q][1] for q in range(k)); nn = unit([d[1], -d[0], 0]) * (1 if c > 0 else -1)
        s.add([(a[0], a[1], -thick / 2), (b[0], b[1], -thick / 2), (b[0], b[1], thick / 2), (a[0], a[1], thick / 2)], [nn] * 4, [(0, a[1]), (0, b[1]), (.13, b[1]), (.13, a[1])], [0, 1, 2, 0, 2, 3])
    return s
for i, (w, h, c) in enumerate([(1.1, 3.3, .9), (.7, 2.4, .8), (1.4, 1.9, .6), (.42, 2.9, .7), (.3, 1.3, .5)]): torn(shape('Splinter%d' % (i + 1), (176, 140, 98), 'wood'), w, h, c)
s = shape('Stump', (176, 140, 98), 'wood'); ys = np.sort(np.r_[0, H, rng.uniform(.1, H - .1, 24)]); P = [(-W / 2, 0.), *[(-W / 2 + .16 + .75 * float(rng.uniform(0, 1)) ** 2.2 + .16 * math.sin(y * 1.1), float(y)) for y in ys], (-W / 2, H)]
tri = ear(P); k = len(P)
for g in (-1, 1): s.add([(x, y, g * D / 2 * .8) for x, y in P], [(0, 0, g)] * k, [(x, y) for x, y in P], [q for t in tri for q in t])
for i in range(k):
    a, b = P[i], P[(i + 1) % k]; d = A(b) - A(a); c = sum(P[q][0] * P[(q + 1) % k][1] - P[(q + 1) % k][0] * P[q][1] for q in range(k)); nn = unit([d[1], -d[0], 0]) * (1 if c > 0 else -1); z = D / 2 * .8
    s.add([(a[0], a[1], -z), (b[0], b[1], -z), (b[0], b[1], z), (a[0], a[1], z)], [nn] * 4, [(0, a[1]), (0, b[1]), (.13, b[1]), (.13, a[1])], [0, 1, 2, 0, 2, 3])
for k in S:
    if LOOK[k][1]: S[k].t = [[v, u] for u, v in S[k].t]                # the grain runs up and down
if __name__ == '__main__':
    write(S, sys.argv[1], sys.argv[2]); d = json.load(open(sys.argv[2]))
    json.dump({k: dict(size=v['size'], mid=v['mid'], color=LOOK[k][0], pic=LOOK[k][1]) for k, v in d.items()}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/doors.json'), 'w'))
    # a ray through every spot of the shut leaf and the frame: not one may get through
    P, I = S['Leaf'].P, S['Leaf'].I; holes = 0; n = 0
    for x in np.arange(-W / 2 + .005, W / 2, .041):
        for y in np.arange(.005, H, .057):
            a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]; cr = lambda p, q: (q[:, 0] - p[:, 0]) * (y - p[:, 1]) - (q[:, 1] - p[:, 1]) * (x - p[:, 0]); u, v, w = cr(a, b), cr(b, c), cr(c, a); n += 1
            if not (((u >= 0) & (v >= 0) & (w >= 0)) | ((u <= 0) & (v <= 0) & (w <= 0))).any(): holes += 1
    print(n, 'rays through the shut door,', holes, 'get through'); assert holes == 0
