# turns the approved movement (remainder/source) into clips the game plays on his real Roblox skeleton: src/shared/Clips/*.luau
# every clip holds, for each frame, how far he has travelled and what each bone does compared to its rest
import sys, os, json, base64, struct, numpy as np
from concurrent.futures import ProcessPoolExecutor
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, H + '/../remainder/source')
from shots5 import RUN_T, RUN_L; from wshots import WT, WL
from gait5 import *; from gait7 import Walk7 as Walk; from gait8 import Run8 as Run, Lope8; from split import bone_names; from rig5 import P0 as REST, NB
from kill6 import Kill, Drag, lens, turned, STILL, SLAM, TURN, GO; from scipy.spatial.transform import Rotation as Ro
SC = 3.                                                       # studs in a metre
from pace import RUN_X, RUN_V, WALK_X, PROWL_X, PROWL_V                         # how much quicker than the test videos he goes in the game
B = json.load(open(H + '/assets/bones.json'))['bones']; N = bone_names()
def m4(c): m = np.eye(4); m[:3, 3] = c[:3]; m[:3, :3] = np.array(c[3:]).reshape(3, 3); u, _, v = np.linalg.svd(m[:3, :3]); m[:3, :3] = u @ v; return m
RW = {k: m4(v['world']) for k, v in B.items()}; ORDER = []
def walkdown(k):
    if k != 'Root': ORDER.append(k)
    for q in N:
        if B[q]['parent'] == k: walkdown(q)
walkdown('Root'); PAR = {k: B[k]['parent'] for k in ORDER}
AS = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]]) * SC; AO = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0.]]) * SC
for i, k in enumerate(N): assert np.abs(AS @ REST[i] - RW[k][:3, 3]).max() < 2e-3, k      # the same skeleton in both places
def local(S, x0):                                             # one moment -> each bone's change from rest, plus where the bones truly are
    R, p = bones(S); T = {'Root': RW['Root']}; o = []
    for i, k in enumerate(N):
        M = np.eye(4); M[:3, :3] = AO @ R[i] @ np.linalg.inv(AS); M[:3, 3] = AO @ (p[i] - V(x0, 0, 0)); T[k] = M @ RW[k]
    for k in ORDER: rest = np.linalg.inv(RW[PAR[k]]) @ RW[k]; o.append(np.linalg.inv(rest) @ np.linalg.inv(T[PAR[k]]) @ T[k])
    return np.array(o), np.array([T[k] for k in ORDER])
def mix(a, b, w):                                             # a towards b
    q0, q1 = Ro.from_matrix(a[:, :3, :3]).as_quat(), Ro.from_matrix(b[:, :3, :3]).as_quat(); q1 = q1 * np.sign((q0 * q1).sum(1, keepdims=True)); q = q0 * (1 - w) + q1 * w; o = a.copy(); o[:, :3, :3] = Ro.from_quat(q / np.linalg.norm(q, axis=1, keepdims=True)).as_matrix(); o[:, :3, 3] = a[:, :3, 3] * (1 - w) + b[:, :3, 3] * w; return o
rep = lambda T, L, n: np.concatenate([T + L * k for k in range(-1, n)])
def loop(kind):
    if kind in ('run', 'prowl'): X, v = (RUN_X, RUN_V) if kind == 'run' else (PROWL_X, PROWL_V); L, hz = RUN_L / X, 60 if kind == 'run' else 40; r = (Run if kind == 'run' else Lope8)(rep(RUN_T / X, L, 5), -.2, 3.2 * L, v=v, seed=8, first=1); dist = lambda t: v * t; look = lambda x: V(x + 30, 0, 1.3)
    else: L, hz = WL / WALK_X, 30; r = Walk(rep(WT / WALK_X, L, 5), -.2, 3.2 * L, seed=5, first=1); dist = lambda t: r.SL * float(r.phi(t)); look = lambda x: V(x + 30, 0, 1.6)
    n = int(round(L * hz)); o = []; d = []
    for i in range(n):
        t = i * L / n; a = local(r.state(t + L, look=look(dist(t + L))), dist(t + L))[0]; w = float(ss(t / .4))
        if w < 1: a = mix(local(r.state(t + 2 * L, look=look(dist(t + 2 * L))), dist(t + 2 * L))[0], a, w)
        o.append(a); d.append(dist(t + L) - dist(L))
    return dict(name=kind, hz=n / L, loop=True, dist=d + [dist(2 * L) - dist(L)], fr=o)
def stops(kind):
    # u counts from the landing where he stops
    if kind == 'halt':
        T = rep(RUN_T, RUN_L, 2) - 1.69; T = T[T > -1.7]; k = int(np.searchsorted(T, 2.6)); T = T[:k + 2] / RUN_X; A = dict(stop=k, v=RUN_V, seed=8, first=1); r = Run(T, -.2, T[k] + 4.2, **A)
        side = 1 if k % 2 == 0 else -1; hz = 30; u0, u1 = 0., 3.
    else:
        T = rep(WT, WL, 2) - .35; T = T[T > -3.4]; k = int(np.searchsorted(T, 3.3)); T = T[:k + 2] / WALK_X; hz = 30 if kind != 'stand' else 15; turn = dict(left=(6.0, 1), right=(6.0, -1)).get(kind)
        r = Walk(T, -.2, T[k] + 26, stop=k, turn=turn, seed=8, first=1); side = 1 if k % 2 == 0 else -1; u0, u1 = dict(rest=(0., 3.), stand=(9.52, 9.52 + 1 / .21), left=(6., 11.), right=(6., 11.))[kind]
    tc = T[k]; xs = r.xs; n = int(round((u1 - u0) * hz)); o = []; d = []
    for i in range(n if kind == 'stand' else n + 1):
        u = u0 + i * (u1 - u0) / n; t = tc + u; x = float(np.interp(t, r.t, r.P['x'])); ahead = V(xs + 30, 0, 1.6)
        o.append(local(r.state(t, look=ahead), x)[0]); d.append(x - float(np.interp(tc, r.t, r.P['x'])))
    if kind == 'stand': d = [0.] * (n + 1)
    if kind in ('left', 'right'): d = [0.] * len(d)
    return dict(name=kind, hz=n / (u1 - u0), loop=kind == 'stand', dist=d, fr=o, side=side)
def kill():                                                   # from the touch until he runs off with you
    r = Kill(RUN_X, RUN_V); xs = r.xs; hz = 60; n = int(round((GO + .2) * hz)); o = []; d = []; cam = []; x0 = float(np.interp(r.t0, r.t, r.P['x']))
    for i in range(n + 1):
        u = i / hz; x = float(np.interp(r.t0 + u, r.t, r.P['x'])); L = lens(np.array([u]))[0]; w1, w2, w3 = float(ss((u - SLAM - .1) / .2)), float(ss((u - 2.62) / .22)), float(ss((u - TURN) / .2)); at = L * (1 - w1) + V(1.2, 0, .2) * w1; at = at * (1 - w2) + V(3.3, 0, .15) * w2; at = at * (1 - w3) + V(30, 0, 1.3) * w3
        o.append(local(r.state(r.t0 + u, look=V(xs, 0, 0) + at), x)[0]); d.append(x - x0); cam.append(L)
    return dict(name='kill', hz=hz, loop=False, dist=d, fr=o, extra='\tlens = { %s },\n' % ', '.join('%g' % round(float(q) * SC, 3) for c in cam[:int(round(SLAM * hz)) + 1] for q in c))
def drag(secs=2.2):                                           # the run, with your ankle in the hand behind him.  It starts where every run starts
    L = RUN_L / RUN_X; lead = 7.75 / 8.102 * L; r = Drag(RUN_X, RUN_V, secs); hz = 60; n = int(secs * hz); return dict(name='drag', hz=hz, loop=False, dist=[RUN_V * i / hz for i in range(n + 1)], fr=[local(r.state(lead + i / hz, look=V(RUN_V * (lead + i / hz) + 30, 0, 1.3)), RUN_V * (lead + i / hz))[0] for i in range(n + 1)])
def one(k): return loop(k) if k in ('run', 'walk', 'prowl') else kill() if k == 'kill' else drag() if k == 'drag' else stops(k)
KINDS = ['run', 'prowl', 'walk', 'rest', 'stand', 'halt', 'kill', 'drag']
def pack(clips):
    allp = np.concatenate([np.array(c['fr'])[:, :, :3, 3] for c in clips.values()]); mv = [i for i in range(NB) if np.ptp(allp[:, i], axis=0).max() > .004 or np.abs(allp[:, i]).max() > .004]; print('bones that also shift:', [ORDER[i] for i in mv])
    os.makedirs(H + '/src/shared/Clips', exist_ok=True); info = []
    for k, c in clips.items():
        F = np.array(c['fr']); n = len(F); q = Ro.from_matrix(F[:, :, :3, :3].reshape(-1, 3, 3)).as_quat().reshape(n, NB, 4); big = np.abs(q).argmax(2); s = np.sign(np.take_along_axis(q, big[..., None], 2)); q = q * s; out = bytearray()
        for i in range(n):
            for b in range(NB):
                g = int(big[i, b]); r = [int(round(x * 32767 / .70711 * .99999)) for j, x in enumerate(q[i, b]) if j != g]; r = [max(-16383, min(16383, v // 2)) for v in r]; out += struct.pack('<hhh', r[0] * 2 + (g & 1), r[1] * 2 + (g >> 1), r[2] * 2)
            for b in mv: out += struct.pack('<hhh', *[int(round(x * 4000)) for x in F[i, b, :3, 3]])
        d = [round(x * SC, 4) for x in c['dist']]; txt = base64.b64encode(bytes(out)).decode(); cut = [txt[i:i + 90000] for i in range(0, len(txt), 90000)]
        open(f'{H}/src/shared/Clips/{k}.luau', 'w').write('-- made by tools/bake.py\nreturn {\n\tframes = %d,\n\thz = %.6f,\n\tloop = %s,\n\tdist = { %s },\n%s\tdata = {\n%s\t},\n}\n' % (n, c['hz'], 'true' if c['loop'] else 'false', ', '.join('%g' % x for x in d), c.get('extra', ''), ''.join('\t\t"%s",\n' % x for x in cut))); info.append((k, n, round(n / c['hz'], 3), 'travel %.2f studs' % d[-1], c.get('side')))
    open(H + '/src/shared/Clips/init.luau', 'w').write('-- made by tools/bake.py: the order the bones are packed in, which of them also shift, and when each foot lands (seconds into the sound)\nreturn {\n\tbones = { %s },\n\tmoves = { %s },\n\trunLength = %.6f,\n\trunSteps = { %s },\n\tprowlLength = %.6f,\n\tprowlSteps = { %s },\n\twalkLength = %.6f,\n\twalkSteps = { %s },\n\t-- the same steps in the sound files of the test videos, for the last one before he stands still\n\trunLast = { %s },\n\twalkLast = { %s },\n\t-- the kill, seconds after the touch: he winds up, the floor, he turns, he runs\n\tkill = { still = %g, slam = %g, turn = %g, go = %g },\n}\n' % (', '.join('"%s"' % x for x in ORDER), ', '.join(str(i + 1) for i in mv), RUN_L / RUN_X, ', '.join('%.5g' % (x / RUN_X) for x in RUN_T), RUN_L / PROWL_X, ', '.join('%.5g' % (x / PROWL_X) for x in RUN_T), WL / WALK_X, ', '.join('%.5g' % (x / WALK_X) for x in WT), ', '.join('%g' % x for x in RUN_T), ', '.join('%g' % x for x in WT), STILL, SLAM, TURN, GO))
    for i in info: print(*i)
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex: C = dict(zip(KINDS, ex.map(one, KINDS)))
    if os.environ.get('CLIPS_NPY'): np.save(os.environ['CLIPS_NPY'], np.array([{k: dict(v, fr=np.array(v['fr'])) for k, v in C.items()}, ORDER, PAR], dtype=object), allow_pickle=True)      # for the checks
    pack(C)
