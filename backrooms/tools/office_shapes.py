# the shapes of the office (src/shared/Office.luau): desks, chairs, cabinets, the blinds.  All of it worked out here, nothing bought or borrowed.
# python office_shapes.py OUT.glb OUT.json   Studs; up is Y, everything stands on y = 0 and looks to -z unless it says otherwise.
# All of them wear the same picture (office_textures.py), so a room full of them costs next to nothing.
import os; from shapes import *; from office_textures import NAMES, N
rnd = np.random.default_rng(23); S = {}
def shape(k): s = S[k] = Shape(); return s
rx, ry, rz = (lambda d: turned('x', math.radians(d))), (lambda d: turned('y', math.radians(d))), (lambda d: turned('z', math.radians(d)))
# paint: everything put on since the last time is this material
def paint(s, what):
    k = NAMES.index(what); x, y = k % 8 * 128 + 64, k // 8 * 128 + 64; o = rnd.random(2) * 30 - 15
    for i in range(getattr(s, 'done', 0), len(s.t)):
        u, v = s.t[i]; f = lambda q: 42 * math.sin(q * .55) # never out of its patch
        s.t[i] = [(x + o[0] + f(u)) / N, (y + o[1] + f(v)) / N]
    s.done = len(s.t); return s
# a flat picture: its middle, its two sides, and where on the sheet it is, in pixels.  a: to the right as you look at it, b: up
def pic(s, mid, a, b, r):
    mid, a, b = A(mid, float), A(a, float) / 2, A(b, float) / 2; n = unit(np.cross(a, b)); x0, y0, w, h = r; q = .6
    s.add([mid - a - b, mid + a - b, mid + a + b, mid - a + b], [n] * 4, [((x0 + q) / N, (y0 + h - q) / N), ((x0 + w - q) / N, (y0 + h - q) / N), ((x0 + w - q) / N, (y0 + q) / N), ((x0 + q) / N, (y0 + q) / N)], [0, 1, 2, 0, 2, 3]); s.done = len(s.t); return s
RIGHT, UP = (lambda w: (-w, 0, 0)), (lambda h: (0, h, 0)) # on something that looks to -z
# a cushion: a ball blown up into a box
def puff(s, mid, size, e=.32, n=8, turn=np.eye(3)):
    f = lambda c: math.copysign(abs(c) ** e, c); h = A(size, float) / 2; mid = A(mid, float); rows = []; g = lambda c, x: math.copysign(abs(c) ** (2 - e), c) / h[x]
    for i in range(n + 1):
        a = -pi / 2 + pi * i / n; row = []
        for j in range(2 * n + 1):
            b = 2 * pi * j / (2 * n); ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)
            row.append((A([f(ca) * f(cb) * h[0], f(sa) * h[1], f(ca) * f(sb) * h[2]]), unit([g(ca, 0) * math.copysign(abs(cb) ** (2 - e), cb), g(sa, 1), g(ca, 2) * math.copysign(abs(sb) ** (2 - e), sb)])))
        rows.append(row)
    for i in range(n):
        for j in range(2 * n): c = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]; s.add([turn @ v[0] + mid for v in c], [turn @ v[1] for v in c], [[v[0][0], v[0][2] + v[0][1]] for v in c], [0, 1, 2, 0, 2, 3])
    return s

# DESK: 5.2 by 2.5, you sit on the -z side.  Drawers under the right of it
s = shape('Desk'); box(s, (0, 2.45, 0), (5.2, .13, 2.5), .03); paint(s, 'laminate')
for x in (-2.48, 2.48): box(s, (x, 1.2, 0), (.10, 2.38, 2.2), .02)
box(s, (0, 1.55, 1.0), (4.9, 1.5, .06), .015); paint(s, 'putty')
box(s, (-1.72, 1.27, -.06), (1.36, 1.9, 2.1), .03)
for k in range(3): box(s, (-1.72, .62 + k * .62, -1.13), (1.26, .56, .07), .02)
paint(s, 'putty')
for k in range(3): box(s, (-1.72, .76 + k * .62, -1.19), (.5, .06, .06), .015)
paint(s, 'chrome')
# CHAIR: one that turns, on five wheels
s = shape('Chair'); puff(s, (0, 1.62, -.05), (1.86, .42, 1.8), .35); puff(s, (0, 2.78, .88), (1.7, 1.42, .34), .4, turn=rx(-9)); paint(s, 'cloth')
for a in range(5):
    t = ry(a * 72 + 18); d = t @ A([1., 0, 0]); tube(s, [A([0, .42, 0]), d * .55 + A([0, .36, 0]), d * 1.0 + A([0, .24, 0])], [.09, .075, .055], 7); lathe(s, d * 1.0 + A([0, .0, 0]), [(0, 0), (.09, .01), (.11, .1), (.09, .19), (0, .2)], 8)
tube(s, [(0, .36, 0), (0, 1.42, 0)], .075, 8); box(s, (0, 1.42, 0), (.9, .09, .9), .03); tube(s, curve([(0, 1.42, .5), (0, 1.5, 1.0), (0, 2.1, 1.12), (0, 2.6, 1.02)], 4), .07, 7)
for g in (-1, 1): tube(s, curve([(g * .7, 1.44, .1), (g * 1.0, 1.55, .1), (g * 1.02, 2.15, .1)], 4), .05, 6); box(s, (g * 1.02, 2.2, -.05), (.24, .12, 1.0), .05)
paint(s, 'plastic')
# SEAT: a stacking chair, steel tubes and two hard shells
s = shape('Seat')
for g in (-1, 1): tube(s, curve([(g * .78, 0, -.78), (g * .74, 1.4, -.66), (g * .74, 1.46, -.5), (g * .74, 1.5, .55), (g * .72, 2.0, .74), (g * .70, 2.8, .92)], 3), .045, 6); tube(s, [(g * .78, 0, .86), (g * .74, 1.44, .5)], .045, 6)
paint(s, 'chrome'); puff(s, (0, 1.55, -.06), (1.62, .16, 1.55), .28, 7); puff(s, (0, 2.45, .80), (1.56, .9, .13), .3, 7, rx(-12)); paint(s, 'seat')
# CABINET: four drawers.  CABINET2: one of them open
def cabinet(s, out):
    box(s, (0, 2.55, .06), (1.6, 5.1, 1.98), .03); paint(s, 'putty')
    for k in range(4):
        z = -1.5 if k == out else 0; y = .68 + k * 1.22
        box(s, (0, y, -.97 + z), (1.46, 1.14, .09), .025); paint(s, 'putty')
        if k == out:
            for g in (-1, 1): box(s, (g * .68, y - .1, -.2 + z), (.04, .8, 1.5), .01)
            box(s, (0, y - .5, -.2 + z), (1.36, .04, 1.5), .01); paint(s, 'steel')
            for q in range(5): box(s, (0, y - .05 + rnd.normal(0, .03), -.72 + z + q * .22), (1.2, .8, .035), .008, rx(rnd.normal(-6, 5)))
            paint(s, 'card')
        box(s, (0, y + .18, -1.05 + z), (.55, .07, .09), .02); paint(s, 'chrome')
        pic(s, (0, y + .38, -1.022 + z), RIGHT(.42), UP(.2), (896, 320, 128, 64))
cabinet(shape('Cabinet'), None); cabinet(shape('Cabinet2'), 2)
# SCREEN: a fat one from before.  KEYS, PHONE, PAPERS: five sheets, as they fell
s = shape('Screen'); lathe(s, (0, 0, .1), [(0, 0), (.5, .0), (.52, .08), (.2, .16), (.18, .28), (0, .28)], 14); box(s, (0, 1.0, -.1), (1.72, 1.46, .7), .07); box(s, (0, 1.0, .5), (1.3, 1.1, .8), .2); paint(s, 'beige')
m = 6; X, Y = .70, .54; P = [(X * (i / m * 2 - 1), 1.05 + Y * (j / m * 2 - 1), -.455 - .05 * (1 - (i / m * 2 - 1) ** 2) * (1 - (j / m * 2 - 1) ** 2)) for i in range(m + 1) for j in range(m + 1)]
s.add(P, [unit((p[0] * .2, (p[1] - 1.05) * .2, -1)) for p in P], [(p[0], p[1]) for p in P], [q for i in range(m) for j in range(m) for q in (i * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j, i * (m + 1) + j + 1, (i + 1) * (m + 1) + j + 1, (i + 1) * (m + 1) + j)]); paint(s, 'glass')
s = shape('Keys'); t = rx(-4); box(s, (0, .07, 0), (1.9, .10, .68), .03, t); paint(s, 'beige'); pic(s, t @ A([0, .062, 0]) + A([0, .07, 0]), (1.8, 0, 0), t @ A([0, 0, .6]), (0, 256, 512, 170))
s = shape('Phone'); t = rx(-9); box(s, (0, .13, 0), (.86, .18, .92), .05, t); paint(s, 'plastic'); pic(s, t @ A([-.14, .1, 0]) + A([0, .13, 0]), (.46, 0, 0), t @ A([0, 0, .5]), (512, 256, 128, 128))
tube(s, curve([(.3, .33, -.42), (.3, .40, -.2), (.3, .41, .2), (.3, .33, .42)], 4), [.1, .12, .1, .08, .07, .065, .07, .065, .07, .08, .1, .12, .1], 8); paint(s, 'black')
s = shape('Papers')
for k in range(5):
    t = ry(rnd.uniform(0, 360)) @ rx(rnd.normal(0, 1.2)); o = A([rnd.normal(0, .7), .012 + k * .012, rnd.normal(0, .55)]) * (1 if k else A([0, 1, 0])); pic(s, o, t @ A([.62, 0, 0]), t @ A([0, 0, .8]), (256 * (k % 2), 448, 256, 320)) # seen from above: u to +x, up to +z
    i = len(s.p) - 4; s.add(s.p[i:], [[-v for v in n] for n in s.n[i:]], s.t[i:], [0, 2, 1, 0, 3, 2])
    s.done = len(s.t)
# BIN, COPIER
s = shape('Bin'); lathe(s, (0, 0, 0), [(0, .02), (.36, .02), (.45, 1.15), (.47, 1.17), (.45, 1.2), (.42, 1.15), (.33, .08), (0, .07)], 16); paint(s, 'plastic')
s = shape('Copier'); box(s, (0, 1.5, 0), (3.1, 2.9, 2.5), .07); box(s, (0, 3.35, 0), (3.2, .75, 2.7), .08); box(s, (-.1, 3.86, .1), (2.5, .24, 2.3), .07, rx(0)); paint(s, 'beige')
for k in range(3): box(s, (0, .5 + k * .72, -1.27), (2.8, .62, .07), .02)
box(s, (1.82, 2.5, 0), (.6, .08, 1.5), .02, rz(18)); box(s, (-1.82, 2.2, 0), (.6, .08, 1.5), .02, rz(-18)); paint(s, 'putty')
t = rx(30); box(s, (.55, 3.70, -1.28), (1.7, .1, .6), .03, t); paint(s, 'plastic'); pic(s, t @ A([0, .056, 0]) + A([.55, 3.70, -1.28]), (1.4, 0, 0), t @ A([0, 0, .5]), (768, 704, 256, 128))
# TABLE: 20 studs of it.  BOARD on wheels
s = shape('Table'); box(s, (0, 2.5, 0), (20, .2, 5), .07); paint(s, 'laminate')
for x in (-7.4, 0, 7.4): box(s, (x, 1.22, 0), (.5, 2.36, 2.4), .05); box(s, (x, .08, 0), (.9, .16, 3.4), .05)
paint(s, 'plastic')
s = shape('Board'); box(s, (0, 3.9, 0), (6, 3.7, .12), .03); paint(s, 'chrome'); pic(s, (0, 3.94, -.066), RIGHT(5.7), UP(3.4), (768, 512, 256, 192))
for g in (-1, 1): tube(s, [(g * 2.9, .2, 0), (g * 2.9, 5.7, 0)], .06, 7); tube(s, [(g * 2.9, .18, -.9), (g * 2.9, .18, .9)], .06, 7)
box(s, (0, 2.0, -.16), (5.4, .07, .24), .02); paint(s, 'steel')
# COUNTER: a kitchen one with a sink.  FRIDGE2: its door is not quite shut
s = shape('Counter'); box(s, (0, 1.4, .08), (12, 2.5, 2.1), .03)
for k in range(6): box(s, (-5 + k * 2, 1.35, -1.0), (1.88, 2.2, .08), .025)
paint(s, 'putty'); box(s, (0, 2.78, 0), (12.1, .2, 2.34), .05); box(s, (0, 3.2, 1.1), (12.1, .7, .08), .02); paint(s, 'laminate')
for k in range(6): box(s, (-5 + k * 2 + (.7 if k % 2 == 0 else -.7), 2.0, -1.08), (.07, .5, .07), .02)
box(s, (2.4, 2.885, -.05), (2.3, .03, 1.4), .01); tube(s, curve([(2.4, 2.88, .78), (2.4, 3.6, .78), (2.4, 3.84, .5), (2.4, 3.7, .18)], 4), .06, 8); paint(s, 'chrome'); box(s, (2.4, 2.902, -.05), (1.9, .01, 1.1), .003); paint(s, 'black')
s = shape('Fridge2'); box(s, (0, 3.0, .15), (2.9, 5.9, 2.3), .07); paint(s, 'white'); box(s, (0, 2.1, -1.02), (2.7, 3.9, .03), .01); paint(s, 'black'); box(s, (0, 5.0, -1.12), (2.86, 1.7, .2), .05)
t = ry(-16); box(s, A([1.43, 2.1, -1.02]) + t @ A([-1.43, 0, -.1]), (2.86, 4.0, .2), .05, t); paint(s, 'white'); box(s, A([1.43, 2.9, -1.02]) + t @ A([-2.6, 0, -.25]), (.09, 1.4, .1), .03, t); box(s, (-1.17, 4.7, -1.27), (.09, .7, .1), .03); paint(s, 'chrome')
# VENDING: its front is lit from inside (Office, bright).  COOLER: a bottle upside down on it, half full
s = shape('Vending'); box(s, (0, 3.3, .05), (3.2, 6.6, 2.7), .07); paint(s, 'plastic'); pic(s, (0, 3.35, -1.306), RIGHT(3.0), UP(6.1), (512, 512, 256, 512))
s = shape('Cooler'); box(s, (0, 1.45, 0), (1.26, 2.9, 1.26), .07); paint(s, 'white'); box(s, (0, 2.25, -.62), (.86, .75, .06), .02); paint(s, 'black')
for g in (-1, 1): box(s, (g * .2, 2.42, -.7), (.1, .16, .2), .02)
paint(s, 'chrome'); lathe(s, (0, 2.88, 0), [(.0, 0), (.24, 0), (.26, .22), (.50, .42), (.53, .5), (.53, .82), (.50, .86), (.53, .9), (.53, 1.3), (.46, 1.38), (0, 1.38)], 16); paint(s, 'water')
# ROUND: a small table on one leg
s = shape('Round'); lathe(s, (0, 0, 0), [(0, 2.44), (1.72, 2.44), (1.8, 2.48), (1.8, 2.56), (1.76, 2.6), (0, 2.6)], 28); paint(s, 'white'); lathe(s, (0, 0, 0), [(0, 0), (1.1, 0), (1.1, .06), (.3, .16), (.13, .3), (.13, 2.44)], 18); paint(s, 'steel')
# RACK: steel shelves, 8 wide.  CARTON: taped shut, one that was opened and shut again
s = shape('Rack')
for x in (-3.94, 3.94):
    for z in (-1.2, 1.2): box(s, (x, 3.7, z), (.12, 7.4, .12), .02)
for y in (.44, 2.74, 5.04, 7.3): box(s, (0, y, 0), (7.9, .12, 2.5), .02)
for g in (-1, 1): box(s, (g * 3.94, 3.9, 0), (.04, .1, 3.4), .01, rx(50))
paint(s, 'steel')
s = shape('Carton'); box(s, (0, .81, 0), (2.1, 1.6, 2.1), .03)
for g in (-1, 1): box(s, (0, 1.635, g * .52), (2.06, .03, 1.0), .008, rx(g * 1.6))
paint(s, 'card'); box(s, (0, 1.655, 0), (2.08, .012, .28), .003); box(s, (0, 1.4, -1.052), (.28, .5, .012), .003); paint(s, 'beige')
# RECEPTION: a high front with a shelf behind it, you sit on the -z side
s = shape('Reception'); box(s, (0, 1.75, 1.35), (11, 3.5, .3), .04); box(s, (0, 3.6, 1.2), (11.2, .16, .95), .05)
for g in (-1, 1): box(s, (g * 5.4, 1.75, -.1), (.2, 3.5, 2.8), .04)
paint(s, 'laminate'); box(s, (0, 2.46, .1), (10.6, .12, 2.3), .03); paint(s, 'putty'); box(s, (0, .22, 1.52), (11, .4, .05), .01); paint(s, 'black')
# PLANT: it died a long time ago, and kept its leaves
s = shape('Plant'); lathe(s, (0, 0, 0), [(0, .02), (.62, .02), (.66, .1), (.86, 1.5), (.92, 1.52), (.92, 1.66), (.82, 1.66), (.78, 1.5), (0, 1.46)], 18); paint(s, 'pot')
for k in range(15):
    a = k * 2.4; l = rnd.uniform(1.3, 2.3); h = rnd.uniform(.9, 2.6); d = A([math.cos(a), 0, math.sin(a)]); side = A([-math.sin(a), 0, math.cos(a)]); n = 5; P, I = [], []
    for i in range(n + 1): t = i / n; w = .17 * math.sin(pi * min(1, t * .9 + .12)); c = d * (l * t * .8 + .05) + A([0, 1.45 + h * math.sin(t * pi * .8) * .85 - t * t * .5, 0]); P += [c - side * w, c + side * w]
    for i in range(n): I += [2 * i, 2 * i + 1, 2 * i + 2, 2 * i + 1, 2 * i + 3, 2 * i + 2]
    for g in (1, -1): s.add(P, [unit(A([0, 1, 0]) * .8 - d * .3) * g] * len(P), [(p[0], p[2]) for p in P], I)
paint(s, 'leaf')
# CLOCK, EXIT: y is its middle
s = shape('Clock'); tube(s, [(0, 0, .02), (0, 0, -.16)], .80, 28); paint(s, 'plastic'); k = len(s.p); q = [(math.cos(2 * pi * i / 28) * .74, math.sin(2 * pi * i / 28) * .74) for i in range(28)]
s.add([(0, 0, -.166)] + [(x, y, -.166) for x, y in q], [(0, 0, -1)] * 29, [(768 / N, 384 / N)] + [((768 - x / .74 * 120) / N, (384 - y / .74 * 120) / N) for x, y in q], [v for i in range(28) for v in (0, 1 + i, 1 + (i + 1) % 28)]); s.done = len(s.t)
s = shape('Exit'); box(s, (0, 0, 0), (2.5, 1.0, .22), .04); paint(s, 'white'); pic(s, (0, 0, -.115), RIGHT(2.3), UP(.84), (896, 256, 128, 64))
# THE WINDOWS: 9.4 wide and 5.5 high, y = 0 is the sill, outside is -z.  SASH: the frame, with one bar across the middle
WIDE, HIGH = 9.4, 5.5
s = shape('Sash')
for g in (-1, 1): box(s, (g * (WIDE / 2 - .07), HIGH / 2, 0), (.14, HIGH, .3), .02)
for y in (.07, HIGH - .07): box(s, (0, y, 0), (WIDE, .14, .3), .02)
box(s, (0, HIGH / 2, .03), (.1, HIGH, .18), .02); paint(s, 'chrome')
# BLINDS: wide black slats, and every one of them has been through something.  droop: how much lower the right end hangs, per slat from the top; gone: how many are missing; heap: how many have come down
def slat(s, y, lean, bend, roll, w=WIDE - .5, dx=0, depth=.50, z=.12):
    n = 5; rows = []
    for i in range(n + 1):
        t = i / n * 2 - 1; c = A([dx + t * w / 2, y + lean * t - bend * (1 - t * t), z + .04 * math.sin(t * 3 + y)]); r = math.radians(roll * (1 + .25 * t)); u = A([0, math.sin(r), math.cos(r)]) * depth / 2; rows.append((c - u, c + u, unit(A([0, math.cos(r), -math.sin(r)]))))
    for g in (1, -1): s.add([v for q in rows for v in (q[0] + q[2] * .01 * g, q[1] + q[2] * .01 * g)], [q[2] * g for q in rows for _ in (0, 1)], [(v[0], v[2] + v[1]) for q in rows for v in q[:2]], [v for i in range(n) for v in (2 * i, 2 * i + 1, 2 * i + 2, 2 * i + 1, 2 * i + 3, 2 * i + 2)])
def blind(k, droop, gone, heap, pitch=.42, swing=1.):
    s = shape('Blind%d' % k); box(s, (0, HIGH - .1, .12), (WIDE - .3, .2, .5), .03); n = int((HIGH - .35) / pitch); out = set(rnd.choice(np.arange(2, n), gone, replace=False)) if gone else set()
    for i in range(n):
        y = HIGH - .42 - i * pitch
        if i >= n - heap: slat(s, .08 + (n - i) * .05, rnd.normal(0, .05), rnd.normal(0, .02), rnd.normal(0, 10), dx=rnd.normal(0, .12)); continue
        if i in out: continue
        slat(s, y - droop * i * .5, -droop * i * .5 + rnd.normal(0, .05) * swing, abs(rnd.normal(.03, .05)) * swing, rnd.normal(38, 9 * swing))
    for x in (-2.9, 2.9):
        if k != 2 or x < 0: box(s, (x, HIGH / 2 + .05 * heap, .12), (.03, HIGH - .1 * heap, .03), .008)
    paint(s, 'black')
blind(1, 0, 0, 0); blind(2, .05, 1, 0); blind(3, 0, 2, 4, swing=1.6); blind(4, .012, 3, 0, swing=2.2)
# TILE: one that fell out of the ceiling, and broke.  CABLE: what hangs out of the hole; y = 0 is the ceiling
s = shape('Tile'); box(s, (-.7, .08, 0), (2.0, .12, 3.4), .02, rz(2)); box(s, (1.25, .22, .3), (1.5, .12, 3.0), .02, rz(-9) @ ry(14)); box(s, (.5, .06, -2.0), (.7, .1, .5), .02, ry(40)); paint(s, 'tile')
s = shape('Cable')
for k in range(4): a = k * 1.7; l = [2.6, 1.4, 3.6, 1.9][k]; tube(s, curve([(math.cos(a) * .5, .1, math.sin(a) * .5), (math.cos(a) * .6, -l * .4, math.sin(a) * .6), (math.cos(a) * .2 + .2, -l * .8, math.sin(a) * .5), (math.cos(a) * .5, -l, math.sin(a) * .1)], 4), .05, 6)
paint(s, 'black')

for s in S.values():                                             # corners that are the same become one
    v = np.round(np.hstack([A(s.p, float), A(s.n, float), A(s.t, float)]), 4); _, first, to = np.unique(v, axis=0, return_index=True, return_inverse=True)
    s.p, s.n, s.t, s.i = [[a[i] for i in first] for a in (s.p, s.n, s.t)] + [to.reshape(-1)[A(s.i)].tolist()]
write(S, sys.argv[1], sys.argv[2]); J = json.load(open(sys.argv[2]))
for k in J: J[k]['pic'], J[k]['color'] = 'office', [255, 255, 255]
json.dump(J, open(sys.argv[2], 'w'), separators=(',', ':'))
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../src/shared/OfficeMiddles.luau'), 'w').write('--!strict\n-- made by tools/office_shapes.py: from the spot a shape stands on to its middle\nreturn {\n' + ''.join('\t%s = { %s },\n' % (k, ', '.join('%.4f' % v for v in s.mid)) for k, s in S.items()) + '} :: { [string]: { number } }\n')
print(sum(len(s.I) for s in S.values()), 'triangles in all')
