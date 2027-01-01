# push.py : how far his hands have to stay off so that the camera never cuts a finger open (kill.py reads push.json).   NPZ=the finished model  python push.py [only look]
import json, os, sys, numpy as np
from multiprocessing import Pool
from scipy.ndimage import maximum_filter1d, gaussian_filter1d
sys.path[:0] = [os.environ['LOOK'], os.path.dirname(os.path.abspath(__file__))]
import look, kill
NEAR, ROOM = .5 / 3, .045 / 3; TY = np.tan(np.radians(35.5)); TX = TY * 2.17; HZ, END = 60, 4.15                  # a phone on its side is the widest there is
M = {n: p for n, p in look.load(os.environ['MODEL']).items()}
def need(job):                                                # for every moment: how much further away the nearest piece has to be that the picture would cut
    k = kill.Kill(); out = []
    for i in job:
        G, (e, f, s, t) = k.at(i / HZ); V_ = look.posed(M, np.array(G)); r = {}
        for n, p in V_.items():
            q = p - e; d = q @ f; F = M[n]['f']; D = d[F]; N = NEAR + ROOM; x, y = (q @ s)[F], (q @ t)[F]
            c = (D.min(1) < N) & (D.max(1) > -.1) & (x.min(1) < TX * N) & (x.max(1) > -TX * N) & (y.min(1) < TY * N) & (y.max(1) > -TY * N)
            if c.any(): r[n] = float(N - D[c].min())
        out.append((i, r))
    return out
def look_():
    n = int(END * HZ) + 1; jobs = [range(a, min(n, a + n // 4 + 1)) for a in range(0, n, n // 4 + 1)]
    with Pool(4) as p: return dict(sum(p.map(need, jobs), []))
if __name__ == '__main__':
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'push.json')
    for turn in range(1 if len(sys.argv) > 1 else 6):
        R = look_(); names = sorted({n for r in R.values() for n in r}); print(turn, {n: (sum(n in r for r in R.values()), round(3 * max(r.get(n, 0) for r in R.values()), 3), sorted({round(i / HZ, 1) for i, r in R.items() if n in r})) for n in names}, flush=True)
        if len(sys.argv) > 1 or not any(n in ('long', 'right') for n in names): break
        for n in ('long', 'right'):
            v = np.array([R[i].get(n, 0) for i in range(len(R))]); v = np.r_[v, np.zeros(301 - len(v))]; old = np.interp(np.arange(301) / 60, np.arange(101) / 20, kill.PUSH[n])
            w = gaussian_filter1d(maximum_filter1d(old + np.minimum(v, .12) * 1.05, 9), 3.); w[w < 5e-4] = 0; kill.PUSH[n] = [round(float(x), 4) for x in w[::3]]
        json.dump(kill.PUSH, open(here, 'w'))
