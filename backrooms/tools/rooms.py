# lays out the yellow rooms and writes src/shared/Rooms.luau.  Metres here, studs in the game.  Every place can be left two ways, so a chase never ends in a dead end.
import os, sys, numpy as np
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); C = 4.0; NX, NZ = 14, 12; TH = .2; SC = 3.; seed = int(sys.argv[1]) if len(sys.argv) > 1 else 7
r = np.random.default_rng(seed); W, D = NX * C, NZ * C
# edges between cells: 0 open, 1 wall, 2 wall with a gap in it
V = r.choice([0, 1, 2], (NX - 1, NZ), p=[.40, .33, .27]); Hh = r.choice([0, 1, 2], (NX, NZ - 1), p=[.40, .33, .27])      # V[i,j]: between (i,j) and (i+1,j).  Hh[i,j]: between (i,j) and (i,j+1)
hx = 6                                                                                                                # one long straight hallway down the middle
for j in range(1, NZ - 1): V[hx - 1, j] = 2 if j in (3, 8) else 1; V[hx, j] = 2 if j in (2, 6, 9) else 1
for j in range(1, NZ - 2): Hh[hx, j] = 0
hz = 5                                                                                                                # and one across the far side
for i in range(8, NX - 1): Hh[i, hz - 1] = 2 if i in (9, 12) else 1; Hh[i, hz] = 2 if i in (10,) else 1; 
for i in range(8, NX - 1): V[i, hz] = 0 if i < NX - 1 else V[i, hz]
def graph():
    E = []
    for i in range(NX - 1):
        for j in range(NZ): V[i, j] != 1 and E.append(((i, j), (i + 1, j), 'V', i, j))
    for i in range(NX):
        for j in range(NZ - 1): Hh[i, j] != 1 and E.append(((i, j), (i, j + 1), 'H', i, j))
    return E
def comps(E, skip=None):
    p = {(i, j): (i, j) for i in range(NX) for j in range(NZ)}
    def f(a):
        while p[a] != a: p[a] = p[p[a]]; a = p[a]
        return a
    for k, e in enumerate(E):
        if k != skip: p[f(e[0])] = f(e[1])
    return {c: f(c) for c in p}
def opened(cond):                                              # knock a gap into some wall that joins two sides
    o = [('V', i, j, (i, j), (i + 1, j)) for i in range(NX - 1) for j in range(NZ) if V[i, j] == 1] + [('H', i, j, (i, j), (i, j + 1)) for i in range(NX) for j in range(NZ - 1) if Hh[i, j] == 1]
    r.shuffle(o)
    for k, i, j, a, b in o:
        if cond(tuple(a), tuple(b)): (V if k == 'V' else Hh).__setitem__((int(i), int(j)), 2); return True
for _ in range(400):
    E = graph(); c = comps(E)
    if len(set(c.values())) > 1: opened(lambda a, b: c[a] != c[b]); continue
    bad = next((k for k in range(len(E)) if len(set(comps(E, k).values())) > 1), None)
    if bad is None: break
    c = comps(E, bad); opened(lambda a, b: c[a] != c[b]) or sys.exit('stuck')
E = graph(); assert len(set(comps(E).values())) == 1 and all(len(set(comps(E, k).values())) == 1 for k in range(len(E))), 'a dead end is left'
# walls as boxes (x0, z0, x1, z1), long ones joined up
B = []; h = TH / 2
def run_v(i, z0, z1): x = (i + 1) * C; B.append((x - h, z0, x + h, z1))
def run_h(j, x0, x1): z = (j + 1) * C; B.append((x0, z - h, x1, z + h))
gap = lambda: (lambda w: (w, r.uniform(.35, C - .35 - w)))(r.uniform(1.6, 2.3))
def line(cells, put):                                          # cells: states along one line
    s = None; segs = []
    for k, q in enumerate(cells):
        a, b = k * C, (k + 1) * C
        if q == 1: segs.append([a, b])
        elif q == 2: w, o = gap(); segs += [[a, a + o], [a + o + w, b]]
    out = []
    for a, b in segs:
        if out and abs(out[-1][1] - a) < 1e-6: out[-1][1] = b
        else: out.append([a, b])
    for a, b in out: put(a, b)
for i in range(NX - 1): line(V[i], lambda a, b, i=i: run_v(i, a - h + .012, b + h - .012))      # ends stop just short of the face they meet, so two walls never fight over the same surface
for j in range(NZ - 1): line(Hh[:, j], lambda a, b, j=j: run_h(j, a - h + .012, b + h - .012))
B += [(-TH, -TH, W + TH, 0), (-TH, D, W + TH, D + TH), (-TH, 0, 0, D), (W, 0, W + TH, D)]
B = [(max(a, -TH), max(b, -TH), min(c, W + TH), min(d, D + TH)) for a, b, c, d in B]
# pillars where four open cells meet
P = []
for i in range(NX - 1):
    for j in range(NZ - 1):
        if V[i, j] == V[i, j + 1] == 0 and Hh[i, j] == Hh[i + 1, j] == 0 and r.random() < .75: x, z = (i + 1) * C, (j + 1) * C; s = r.choice([.3, .3, .45]); P.append((x - s, z - s, x + s, z + s))
# a lamp in every cell, lined up with the ceiling panels (1.2 x 0.6 m); some are dead, a few flicker
G = lambda v, s: (np.floor(v / s) + .5) * s
L = []
for i in range(NX):
    for j in range(NZ):
        q = r.random(); hall = i == hx and 1 <= j < NZ - 1; L.append((G((i + .5) * C, 1.2), G((j + .5) * C, .6), 0 if q < (.30 if hall else .17) else 2 if q < (.36 if hall else .23) else 1))
# where you wake up and where he can be: middles of cells
cells = [((i + .5) * C, (j + .5) * C) for i in range(NX) for j in range(NZ)]
if __name__ == '__main__':
    f = lambda t: ', '.join('{ ' + ', '.join('%g' % round(float(x) * SC, 3) for x in q) + ' }' for q in t)
    lamps = ', '.join('{ %g, %g, %d }' % (round(x * SC, 3), round(z * SC, 3), k) for x, z, k in L)
    os.makedirs(H + '/src/shared', exist_ok=True); open(H + '/src/shared/Rooms.luau', 'w').write('-- made by tools/rooms.py, in studs.  walls and pillars: x0, z0, x1, z1.  lamps: x, z, 0 dead / 1 lit / 2 flickers\nreturn {\n\twidth = %g,\n\tdepth = %g,\n\theight = %g,\n\tcell = %g,\n\twalls = { %s },\n\tpillars = { %s },\n\tlamps = { %s },\n}\n' % (W * SC, D * SC, 3.05 * SC, C * SC, f(B), f(P), lamps))
    print('seed', seed, 'walls', len(B), 'pillars', len(P), 'lamps', len(L), 'ways between places', len(E))
    from PIL import Image, ImageDraw
    s = 16; im = Image.new('RGB', (int(W * s) + 20, int(D * s) + 20), (196, 170, 88)); d = ImageDraw.Draw(im)
    for x, z, k in L: d.rectangle([10 + (x - .6) * s, 10 + (z - .3) * s, 10 + (x + .6) * s, 10 + (z + .3) * s], fill=(255, 250, 225) if k == 1 else (150, 125, 60) if k == 0 else (255, 190, 120))
    for q in B + P: d.rectangle([10 + v * s for v in q], fill=(60, 45, 15))
    im.save(sys.argv[2] if len(sys.argv) > 2 else '/dev/null', 'PNG')
