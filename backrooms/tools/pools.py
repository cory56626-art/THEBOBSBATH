# draws the floor plans of the pool rooms and writes them to src/shared/PoolMaps.luau.  python tools/pools.py [show]
# one letter is 6 by 6 studs:  # tiled wall   . dry floor   ~ ankle deep   w waist deep   X a well with no bottom to see
#                              o column on the floor or in the water   + archway   = archway you wade through
# light: the corner of a room and what light it has (shared/Glow): day, glow, dim, dark, amber.  suns: one more skylight, in squares
# the second plan is the ceiling:  1 low  2 high  3 very high, and a b c the same with a lamp in it
import os, sys
import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
class Plan:
    def __init__(s, n): s.n = n; s.f = np.full((n, n), '#'); s.c = np.full((n, n), '1'); s.ribs = []; s.light = {}; s.suns = []
    def room(s, x0, z0, x1, z1, floor='.', high=1, lamps=(3, 3), first=(1, 1)):
        s.f[z0:z1 + 1, x0:x1 + 1] = floor; s.c[z0:z1 + 1, x0:x1 + 1] = str(high)
        for z in range(z0 + first[1], z1 + 1, lamps[1]):
            for x in range(x0 + first[0], x1 + 1, lamps[0]): s.c[z, x] = 'abc'[high - 1]
    def put(s, x0, z0, x1, z1, what): s.f[z0:z1 + 1, x0:x1 + 1] = what
    def cols(s, xs, zs):
        for z in zs:
            for x in xs: s.f[z, x] = {'.': 'o', '~': 'q', 'w': 'O'}[str(s.f[z, x])]
    def door(s, x, z, w=1, d=1): s.f[z:z + d, x:x + w] = '+'
    def wet(s, x, z, w=1, d=1): s.f[z:z + d, x:x + w] = '='
    def text(s, a): return [''.join(r) for r in a]

m = Plan(48)                                                     # the big one
m.room(15, 15, 32, 32, '.', 3, (4, 4), (2, 2)); m.put(17, 17, 30, 30, 'w'); m.cols((18, 22, 25, 29), (18, 22, 25, 29)); m.put(23, 23, 24, 24, 'X')
m.room(1, 11, 46, 13, '~', 1, (4, 3), (2, 1)); m.ribs += [(x, 11, 13) for x in range(4, 46, 4)]
m.room(1, 1, 22, 9, '.', 2, (4, 3), (2, 1)); m.put(3, 2, 20, 3, 'w'); m.put(3, 5, 20, 6, 'w'); m.cols(range(3, 22, 3), (8,))
m.room(24, 1, 46, 9, 'w', 3, (4, 4), (3, 2)); m.put(24, 1, 46, 1, '.'); m.put(24, 1, 24, 9, '.')
for z in (3, 5, 7):
    for x in range(26, 46, 2): m.f[z, x] = '.' if (x // 2 + z) % 3 else 'o'
m.room(1, 15, 6, 20, '~', 1, (3, 3)); m.room(8, 15, 13, 20, '.', 2, (3, 3), (1, 1)); m.put(9, 16, 12, 19, 'w')
m.room(1, 22, 6, 27, '.', 3, (3, 3)); m.put(3, 24, 4, 25, 'X'); m.room(8, 22, 13, 27, '~', 1, (3, 3)); m.cols((9, 12), (23, 26))
m.room(1, 29, 13, 32, '.', 1, (4, 2), (2, 1)); m.cols((3, 6, 9, 12), (30,))
m.room(34, 15, 46, 32, '.', 2, (4, 4), (2, 2)); m.put(37, 17, 43, 30, 'w'); m.cols((36, 44), (17, 20, 23, 26, 29))
xs = [(1, 5), (7, 11), (13, 17), (19, 23), (25, 29), (31, 35), (37, 41), (43, 46)]
top = '~ . ~ . w . ~ .'.split(); low = '. ~ w ~ . ~ . ~'.split(); ht = (1, 2, 1, 1, 2, 1, 3, 1); hl = (2, 1, 3, 1, 1, 2, 1, 1)
for k, (a, b) in enumerate(xs):
    m.room(a, 34, b, 38, top[k], ht[k], (3, 3)); m.room(a, 40, b, 46, low[k], hl[k], (3, 4), (1, 1))
m.put(8, 35, 10, 37, 'w'); m.put(20, 35, 22, 37, '~'); m.put(26, 41, 28, 45, 'w'); m.put(38, 42, 40, 44, 'X'); m.cols((32, 34), (42, 44)); m.cols((14, 16), (35, 37)); m.cols((2, 4), (42, 44)); m.put(44, 35, 45, 37, 'w')
# ways through inside
for x in (3, 9, 17): m.wet(x, 10); 
for x in (27, 41): m.wet(x, 10)
for x in (3, 10): m.wet(x, 14)
m.wet(20, 14, 2); m.wet(26, 14, 2); m.wet(39, 14, 3); m.door(23, 4); m.door(23, 8)
m.wet(7, 17); m.door(14, 17); m.wet(4, 21); m.door(11, 21); m.wet(7, 24); m.wet(14, 24); m.door(3, 28); m.door(10, 28); m.door(14, 30); m.door(33, 18); m.door(33, 23, 1, 2); m.door(33, 29)
for x in (3, 9): m.door(x, 33)
for x in (17, 22, 27): m.door(x, 33)
for x in (34, 40, 45): m.door(x, 33)
for k in range(7):
    x = xs[k][1] + 1
    (m.wet if '~' in (top[k], top[k + 1]) or 'w' in (top[k], top[k + 1]) else m.door)(x, 36)
    if k not in (2, 5): (m.wet if '~' in (low[k], low[k + 1]) else m.door)(x, (41, 45, 43, 45, 43, 45, 42)[k])
for k, x in enumerate((3, 9, 15, 21, 27, 33, 39, 45)):
    if k not in (3, 6): (m.wet if '~' in (top[k], low[k]) else m.door)(x, 39)
# ways in from the yellow rooms: the far half of a 12 stud square, so always an odd number
for x in (5, 35): m.door(x, 0)
for x in (9, 33): m.door(x, 47)
for z in (17, 31): m.door(0, z)
for z in (11, 25, 43): m.door(47, z)

a = Plan(24)                                                     # a high hall with a flooded passage all round it
a.room(1, 1, 22, 22, '~', 1, (4, 4), (1, 1)); a.put(4, 4, 19, 19, '#'); a.room(5, 5, 18, 18, '.', 3, (4, 4), (2, 2)); a.put(7, 7, 16, 16, 'w'); a.cols((6, 9, 14, 17), (6, 17)); a.cols((6, 17), (9, 14)); a.put(11, 11, 12, 12, 'X')
a.wet(11, 4, 2); a.wet(11, 19, 2); a.wet(4, 11, 1, 2); a.wet(19, 11, 1, 2)
for x, z in ((11, 0), (13, 23)): a.door(x, z)
for x, z in ((0, 11), (23, 13)): a.door(x, z)
for q in (5, 9, 14, 18): a.ribs += [(q, 1, 3), (q, 20, 22)]

b = Plan(24)                                                     # columns, columns, columns, in water up to your ankles
b.room(1, 1, 22, 22, '~', 1, (3, 3), (2, 2)); b.cols((2, 5, 8, 11, 14, 17, 20), (2, 5, 8, 11, 14, 17, 20)); b.put(9, 9, 10, 10, '.'); b.put(15, 15, 16, 16, 'X'); b.put(3, 15, 4, 16, 'w'); b.put(18, 3, 19, 7, 'w'); b.put(6, 18, 13, 18, '#'); b.put(12, 3, 12, 7, '#'); b.wet(10, 18); b.wet(12, 6)
for x, z in ((5, 0), (17, 23)): b.door(x, z)
for x, z in ((0, 15), (23, 7)): b.door(x, z)

c = Plan(24)                                                     # small rooms one after the other, each with its own water
r = [(1, 6), (8, 14), (16, 22)]; fl = ['w', '.', '~', '~', 'w', '.', '.', '~', 'w']; hi = [2, 1, 3, 1, 3, 1, 1, 2, 1]
for i, (x0, x1) in enumerate(r):
    for j, (z0, z1) in enumerate(r):
        k = j * 3 + i; c.room(x0, z0, x1, z1, fl[k], hi[k], (3, 3), (1, 1))
        if fl[k] == 'w': c.put(x0, z0, x1, z0, '.'); c.put(x0, z0, x0, z1, '.')
c.put(10, 3, 12, 4, '~'); c.put(18, 11, 20, 12, 'X'); c.cols((10, 13), (10, 13)); c.cols((18, 21), (3, 5)); c.put(2, 18, 5, 20, 'w'); c.cols((9, 13), (18, 21))
for x, z in ((7, 3), (15, 4), (7, 11), (15, 12), (7, 17), (15, 19)): c.wet(x, z)
for x, z in ((3, 7), (11, 7), (19, 7), (3, 15), (11, 15), (19, 15)): c.wet(x, z)
for x, z in ((11, 0), (19, 23)): c.door(x, z)
for x, z in ((0, 11), (23, 9)): c.door(x, z)

m.light = {(1, 1): 'glow', (24, 1): 'day', (1, 11): 'dim', (1, 15): 'glow', (8, 15): 'dim', (15, 15): 'day', (34, 15): 'glow', (1, 22): 'dark', (8, 22): 'day', (1, 29): 'dim',
           **{(x[0], 34): k for x, k in zip(xs, 'glow dim day glow amber dim day glow'.split())}, **{(x[0], 40): k for x, k in zip(xs, 'dim glow day glow dim day dark glow'.split())}}
a.light = {(1, 1): 'glow', (5, 5): 'day'}
b.light = {(1, 1): 'glow'}; b.suns = [(10, 10)]                  # nothing but water and columns, and one patch of sun on the only dry spot
c.light = {(x[0], z[0]): k for (z, x), k in zip(((z, x) for z in r for x in r), 'glow dim day dim day dark glow dim glow'.split())}
ALL = [('great', m, 5, 3), ('ring', a, 1, 1), ('columns', b, 1, 7), ('rooms', c, 8, 7)]   # name, plan, first piece it covers
if len(sys.argv) > 1:
    for n, p, _, _ in ALL: print(n); print('\n'.join(p.text(p.f)))
o = '--!strict\n-- drawn by tools/pools.py, which explains the letters.  at: the first 144 stud piece each one covers\nreturn {\n'
for n, p, x, z in ALL:
    o += '\t{ name = "%s", at = { %d, %d }, size = %d,\n\t\tfloor = {\n%s\t\t},\n\t\tceiling = {\n%s\t\t},\n\t\tribs = { %s },\n\t\tlight = { %s },\n\t\tsuns = { %s },\n\t},\n' % (n, x, z, p.n, ''.join('\t\t\t"%s",\n' % r for r in p.text(p.f)), ''.join('\t\t\t"%s",\n' % r for r in p.text(p.c)), ', '.join('{ %d, %d, %d }' % q for q in p.ribs), ', '.join('{ %d, %d, "%s" }' % (*k, v) for k, v in p.light.items()), ', '.join('{ %d, %d }' % q for q in p.suns))
open(os.path.join(HERE, 'src/shared/PoolMaps.luau'), 'w').write(o + '}\n')
