# the television in the training room of the office, on the kind of cart they wheel into a classroom, with the recorder under it (src/shared/Telly.luau).  All of it worked out here, nothing bought or borrowed.
# python telly_shapes.py OUT.glb OUT.json   Studs; up is Y, it stands on y = 0 and looks to -z.  It wears the same picture as the rest of the office (office_textures.py)
import os; from shapes import *; from office_textures import NAMES, N
rnd = np.random.default_rng(31); S = {}
def shape(k): s = S[k] = Shape(); return s
def paint(s, what):
    k = NAMES.index(what); x, y = k % 8 * 128 + 64, k // 8 * 128 + 64; o = rnd.random(2) * 30 - 15
    for i in range(getattr(s, 'done', 0), len(s.t)):
        u, v = s.t[i]; f = lambda q: 42 * math.sin(q * .55); s.t[i] = [(x + o[0] + f(u)) / N, (y + o[1] + f(v)) / N]
    s.done = len(s.t); return s
rx, ry = (lambda d: turned('x', math.radians(d))), (lambda d: turned('y', math.radians(d)))
TOP, MID, LOW = 3.30, 1.75, .52                                   # the three shelves
SCREEN = (.42, TOP + 1.62, 2.96, 2.22)                             # the middle of the glass, how wide and how high.  Telly.luau has the same numbers
GLASS = -1.02
# THE CART: black steel, four wheels
s = shape('Cart')
for x in (-2.05, 2.05):
    for z in (-1.15, 1.15):
        tube(s, [(x, .30, z), (x, TOP, z)], .075, 10)
        tube(s, [(x - .07, .17, z), (x + .07, .17, z)], .17, 14); box(s, (x, .30, z), (.16, .16, .16), .03)
paint(s, 'plastic')
for y in (TOP, MID, LOW):
    box(s, (0, y, 0), (4.1, .09, 2.3), .02)
    for z in (-1.17, 1.17): box(s, (0, y + .05, z), (4.16, .2, .05), .015)
    for x in (-2.07, 2.07): box(s, (x, y + .05, 0), (.05, .2, 2.34), .015)
paint(s, 'steel')
tube(s, curve([(-2.05, TOP, 1.15), (-2.08, TOP + .5, 1.25), (-2.02, TOP + .62, 1.3)], 4), .06, 8); tube(s, curve([(2.05, TOP, 1.15), (2.08, TOP + .5, 1.25), (2.02, TOP + .62, 1.3)], 4), .06, 8); tube(s, [(-2.02, TOP + .62, 1.3), (2.02, TOP + .62, 1.3)], .06, 8)
# the cable: down the back, and across the carpet to the wall
tube(s, curve([(1.2, TOP + .9, 1.2), (1.5, TOP - .2, 1.45), (1.3, 1.2, 1.4), (1.5, .05, 1.5), (.6, .04, 1.9), (1.1, .04, 2.5)], 6), .035, 6); paint(s, 'black')
# THE SET
s = shape('Telly'); cx, cy, w, h = SCREEN; X0, X1, Y0, Y1 = -2.06, 2.06, TOP + .05, TOP + 3.06; F, B = -1.18, -.62
l, r, b, t = cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2
def bar(x0, y0, x1, y1, z0=F, z1=B, e=.05): box(s, ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), e)
bar(X0, t - .02, X1, Y1); bar(X0, Y0, X1, b + .02); bar(r - .02, b - .1, X1, t + .1); bar(X0, b - .1, l + .02, t + .1)
box(s, (0, (Y0 + Y1) / 2, .02), (3.98, 2.86, 1.35), .08)
paint(s, 'plastic')
# slanted in towards the glass
for (a, c, n) in (((l, b), (r, b), (0, 1)), ((r, b), (r, t), (-1, 0)), ((r, t), (l, t), (0, -1)), ((l, t), (l, b), (1, 0))):
    d = .13; p = A([a[0], a[1], F + .03]); q = A([c[0], c[1], F + .03]); u = unit(A([c[0] - a[0], c[1] - a[1], 0.])); m = A([n[0], n[1], 0.]) * d + A([0, 0, GLASS - F - .02]); no = unit(np.cross(u, m)); no = no if no @ A([n[0], n[1], -1.]) > 0 else -no
    P = [p, q, q + m - u * d, p + m + u * d]; s.add(P, [no] * 4, [(v[0], v[1]) for v in P], [0, 1, 2, 0, 2, 3]); s.add(P, [no] * 4, [(v[0], v[1]) for v in P], [0, 2, 1, 0, 3, 2])
paint(s, 'black')
# the back of it gets narrower
P = lambda w_, h_, z: [(-w_, -h_, z), (w_, -h_, z), (w_, h_, z), (-w_, h_, z)]
a, c = [A(v) + A([0, (Y0 + Y1) / 2, 0]) for v in P(1.9, 1.36, .66)], [A(v) + A([0, (Y0 + Y1) / 2 - .1, 0]) for v in P(1.05, .8, 1.35)]
for k in range(4):
    q = [a[k], a[(k + 1) % 4], c[(k + 1) % 4], c[k]]; no = unit(np.cross(q[1] - q[0], q[2] - q[0])); no = no if no @ (q[0] + q[1] - A([0, Y0 + Y1, 0])) > 0 else -no
    s.add(q, [no] * 4, [(v[0], v[1] + v[2]) for v in q], [0, 1, 2, 0, 2, 3]); s.add(q, [no] * 4, [(v[0], v[1] + v[2]) for v in q], [0, 2, 1, 0, 3, 2])
s.add(c, [(0, 0, 1)] * 4, [(v[0], v[1]) for v in c], [0, 1, 2, 0, 2, 3]); s.add(c, [(0, 0, 1)] * 4, [(v[0], v[1]) for v in c], [0, 2, 1, 0, 3, 2]); paint(s, 'plastic')
# to the right of the glass as you look at it: a panel, two knobs, four buttons, and the slits of the loudspeaker
px = (X0 + l) / 2 + .02; box(s, (px, cy + .02, F - .005), (.74, 2.42, .05), .015); paint(s, 'steel')
for k, y in enumerate((cy + .86, cy + .36)):
    tube(s, [(px, y, F), (px, y, F - .16)], .18, 20); tube(s, [(px, y, F - .15), (px, y, F - .2)], [.15, .13], 20); box(s, (px, y, F - .205), (.05, .26, .05), .012, turned('z', math.radians((35, -60)[k])))
paint(s, 'black')
for k in range(4): box(s, (px - .225 + .15 * k, cy - .02, F - .04), (.11, .11, .06), .015)
paint(s, 'chrome')
for k in range(9): box(s, (px, cy - .27 - k * .095, F - .03), (.56, .035, .03), .008)
paint(s, 'black')
# its aerial
tube(s, [(.5, Y1, .2), (.5, Y1 + .12, .2)], .2, 14); paint(s, 'plastic')
for g, a_, le in ((-1, 34, 1.75), (1, 46, 1.5)): d = A([g * math.sin(math.radians(a_)), math.cos(math.radians(a_)), .1]); tube(s, [A([.5, Y1 + .1, .2]), A([.5, Y1 + .1, .2]) + d * le], .018, 6); lathe(s, A([.5, Y1 + .1, .2]) + d * le, [(0, -.03), (.035, 0), (0, .03)], 8)
paint(s, 'chrome')
# THE RECORDER, and the tapes somebody left lying on the lowest shelf
s = shape('Recorder'); y = MID + .05; box(s, (.15, y + .34, -.05), (3.0, .58, 2.0), .03); paint(s, 'black')
box(s, (.15, y + .34, -1.06), (2.96, .54, .05), .015); paint(s, 'plastic')
box(s, (.72, y + .42, -1.09), (1.36, .25, .03), .008); paint(s, 'black')
box(s, (.72, y + .45, -1.108), (1.28, .17, .012), .003); box(s, (-.62, y + .42, -1.09), (.86, .25, .02), .006); paint(s, 'glass')
for k in range(6): box(s, (.15 + 1.22 - k * .2, y + .16, -1.10), (.15, .08, .04), .01)
for k in range(3): box(s, (-.36 - k * .28, y + .16, -1.10), (.22, .1, .04), .012)
paint(s, 'chrome')
for x in (-1.1, 1.4):
    for z in (-.8, .7): box(s, (x, y + .03, z), (.16, .06, .16), .01)
paint(s, 'black')
for k, (x, z, a, n) in enumerate(((-.9, -.1, 8, 4), (.55, .1, -14, 2), (1.35, -.25, 31, 1))):
    for i in range(n):
        T = ry(a + rnd.normal(0, 7)); c_ = A([x, LOW + .13 + i * .165, z]); box(s, c_, (1.12, .15, .62), .02, T); paint(s, 'black'); box(s, c_ + T @ A([0, 0, -.312]), (.86, .1, .008), .002, T); paint(s, ('white', 'beige', 'card', 'white')[(k + i) % 4])
# ONE TAPE, on its own: it goes into the slot
s = shape('Cassette'); box(s, (0, 0, 0), (1.12, .15, .62), .02); paint(s, 'black'); box(s, (0, .0765, .04), (.7, .004, .36), .001); box(s, (0, 0, -.312), (.86, .1, .008), .002); paint(s, 'white')
for s in S.values():                                             # corners that are the same become one
    v = np.round(np.hstack([A(s.p, float), A(s.n, float), A(s.t, float)]), 4); _, first, to = np.unique(v, axis=0, return_index=True, return_inverse=True)
    s.p, s.n, s.t, s.i = [[a[i] for i in first] for a in (s.p, s.n, s.t)] + [to.reshape(-1)[A(s.i)].tolist()]
write(S, sys.argv[1], sys.argv[2]); J = json.load(open(sys.argv[2]))
for k in J: J[k]['pic'], J[k]['color'] = 'office', [255, 255, 255]
json.dump(J, open(sys.argv[2], 'w'), separators=(',', ':'))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../src/shared/TellyMiddles.luau'), 'w').write('--!strict\n-- made by tools/telly_shapes.py: from the spot a shape stands on to its middle\nreturn {\n' + ''.join('\t%s = { %s },\n' % (k, ', '.join('%.4f' % v for v in s.mid)) for k, s in S.items()) + '} :: { [string]: { number } }\n')
print(sum(len(s.I) for s in S.values()), 'triangles in all')
