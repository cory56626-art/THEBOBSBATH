# does anything lie exactly as high (or as far) as something else, so that the two flicker through each other?  The whole map, put up on Roblox's machines by tests/fight.luau.
# python tests/fight.py [VERSION] [or two files with what fight.luau gave]   (needs numpy and scipy)
import os, sys, collections, numpy as np; from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, 'tools'))
NEAR, LEAST = .005, .1                                            # studs between them; square studs of them that you see
def parts(text):
    pics = {}; rows = []
    for l in text.split('\n'):
        a = l.split('|')
        if a[0] == 'PIC': pics[a[1]] = a[2].split('/')[-1]; continue
        c = np.array(a[2].split(','), float); rows.append([a[0], a[1], c[:3], c[3:].reshape(3, 3), np.array(a[3].split(','), float), float(a[4]), a[5], a[6].split(',')])
    for r in rows: r[7] = [t if t in '-gui' else pics[t.split(':')[0]] + ':' + t.split(':')[1] for t in r[7]]
    return rows
def same(p, a, q, b):                                             # the same to look at: one picture in one colour, or nearly
    if p == '-' and q == '-': p, q = ':' + a, ':' + b
    if '-' in (p, q) or 'gui' in (p, q): return p == q
    (p, a), (q, b) = p.split(':'), q.split(':'); return p == q and max(abs(int(a[i:i + 2], 16) - int(b[i:i + 2], 16)) for i in (0, 2, 4)) < 9
def given(a):
    if a and os.path.exists(a[0]): return [q for f in a for q in parts(open(f).read())]
    import cloud; from concurrent.futures import ThreadPoolExecutor; code = open(os.path.join(HERE, 'tests/fight.luau')).read(); v = int(a[0]) if a else None
    def one(k):
        st, _, _, err, out = cloud.run(code.replace('FROM, TO', '%d, %d' % (k, k + 5)), v, binary=True); assert st == 'COMPLETE', err; return parts(out.decode())
    with ThreadPoolExecutor(2) as ex: return [q for p in ex.map(one, (0, 5)) for q in p]
if __name__ == '__main__':
    R = given(sys.argv[1:]); seen = {}; 
    for r in R: seen.setdefault((r[0], tuple(r[2].round(3)), tuple(r[4].round(3)), tuple(r[3].round(3).ravel())), r)
    R = list(seen.values()); print(len(R), 'flat things')
    M = np.array([r[2] for r in R]); Q = np.array([r[3] for r in R]); H = np.array([r[4] for r in R]) / 2; clear = np.array([r[5] for r in R])
    straight = (abs(abs(Q).max(2) - 1) < 1e-4).all(1)            # lies along the walls
    half = np.einsum('nij,nj->ni', abs(Q), H); lo, hi = M - half, M + half
    # every side that shows something: 0 right, 1 top, 2 back, 3 left, 4 bottom, 5 front
    F = collections.defaultdict(list)
    for n, r in enumerate(R):
        if not straight[n]: continue
        for s in range(6):
            pic = r[7][s]
            if clear[n] >= 1 and pic == '-': continue
            v = Q[n][:, s % 3] * (1 if s < 3 else -1); a = int(abs(v).argmax()); g = 1 if v[a] > 0 else -1; at = (hi if g > 0 else lo)[n][a]
            if a != 1 and (at < .01 and g < 0 or at > 1439.99 and g > 0) or a == 1 and g < 0 and -.5 < at < .01: continue     # the outside of the building, and what stands on the floor
            F[a, g].append((at, n, s))
    cells = collections.defaultdict(list)                         # what fills the place: to know whether anybody can see a spot
    solid = [n for n in range(len(R)) if clear[n] < .05 and straight[n]]
    for n in solid:
        for i in range(int(lo[n][0] // 12), int(hi[n][0] // 12) + 1):
            for j in range(int(lo[n][2] // 12), int(hi[n][2] // 12) + 1): cells[i, j].append(n)
    cells = {k: np.array(v) for k, v in cells.items()}
    def hidden(p):
        c = cells.get((int(p[0] // 12), int(p[2] // 12))); return c is not None and bool(((lo[c] < p - 1e-4) & (hi[c] > p + 1e-4)).all(1).any())
    bad = collections.defaultdict(list); rng = np.random.default_rng(1)
    for (a, g), L in F.items():
        L.sort(); at = np.array([q[0] for q in L]); N = np.array([q[1] for q in L]); u, v = [k for k in range(3) if k != a]; k1 = np.searchsorted(at, at + NEAR, 'right')
        big = (hi[N] - lo[N])[:, [u, v]]
        for i in range(len(L)):
            j = np.arange(i + 1, k1[i]);
            if not len(j): continue
            n, m = N[i], N[j]; w = np.minimum(hi[n][u], hi[m][:, u]) - np.maximum(lo[n][u], lo[m][:, u]); h = np.minimum(hi[n][v], hi[m][:, v]) - np.maximum(lo[n][v], lo[m][:, v]); ok = (w > .01) & (h > .01) & (w * h > LEAST)
            for q in j[ok]:
                m_ = N[q]; A, B = R[n], R[m_]; sa, sb = A[7][L[i][2]], B[7][L[q][2]]
                if same(sa, A[6], sb, B[6]): continue
                x0, x1 = max(lo[n][u], lo[m_][u]), min(hi[n][u], hi[m_][u]); y0, y1 = max(lo[n][v], lo[m_][v]), min(hi[n][v], hi[m_][v]); shows = 0
                for _ in range(12):
                    p = np.zeros(3); p[a] = max(at[i], at[q]) + .02 * g if g > 0 else min(at[i], at[q]) - .02; p[u], p[v] = rng.uniform(x0, x1), rng.uniform(y0, y1); shows += not hidden(p)
                area = (x1 - x0) * (y1 - y0) * shows / 12
                if area > LEAST: bad[A[0] + '/' + A[1], sa, B[0] + '/' + B[1], sb, 'xyz'[a] + '-+'[g > 0]].append((area, at[i], abs(at[i] - at[q]), [round(float(c), 1) for c in ((x0 + x1) / 2, (y0 + y1) / 2)], A[6], B[6]))
    print(sum(len(v) for v in bad.values()), 'places where two things lie in each other, of', len(bad), 'kinds')
    for k, v in sorted(bad.items(), key=lambda q: -sum(w[0] for w in q[1]))[:60]: w = max(v); print('%4d x  %7.2f sq  %s' % (len(v), sum(q[0] for q in v), ' '.join(k)), ' biggest %.2f at %.3f (%.4f apart) %s %s %s' % w)
    sys.exit(1 if bad else 0)
