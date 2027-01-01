# the Still Life's movement (still/source/gait.py), written down for the game on his real Roblox skeleton: src/shared/Still/Moves.luau
# Three things: his walk at every speed (a grid: how fast, and where in the stride), how he gets going (from standing there to flat out in 3 seconds), and a few single poses the game mixes in
import sys, os, json, base64, struct, numpy as np; from concurrent.futures import ProcessPoolExecutor
H = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, H + '/../still/source')
import gait, bones as Bn; from field import V, rot; from scipy.spatial.transform import Rotation as Ro
M = 3.; C = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]])                                 # metres, z up, facing -y -> studs, y up, facing -z
B = json.load(open(H + '/assets/still_bones.json'))['bones']; N = Bn.NAMES; NB = Bn.NB; PAR = Bn.PARENT; ss = gait.ss
def m4(c): m = np.eye(4); m[:3, 3] = c[:3]; m[:3, :3] = np.array(c[3:]).reshape(3, 3); u, _, v = np.linalg.svd(m[:3, :3]); m[:3, :3] = u @ v; return m
RW = [m4(B[n]['world']) for n in N]; ROOT = m4(B['Root']['world'])
for i, n in enumerate(N): assert np.abs(C @ Bn.P0[i] * M - RW[i][:3, 3]).max() < 2e-3, n      # the same skeleton in both places
UP = [np.linalg.inv(RW[p] if p >= 0 else ROOT) @ RW[i] for i, p in enumerate(PAR)]
def world(G): o = np.tile(np.eye(4), (NB, 1, 1)); o[:, :3, :3] = C @ G[:, :3, :3] @ C.T; o[:, :3, 3] = (G[:, :3, 3] @ C.T) * M; return o @ np.array(RW)
def local(G): T = world(G); return np.array([np.linalg.inv(UP[i]) @ np.linalg.inv(T[p] if p >= 0 else ROOT) @ T[i] for i, p in enumerate(PAR)])
# ---- how he gets going
WAKE = 3.; V0, V1 = gait.SLOW * M, gait.FAST * M; GO = .55; HZ = 30
def speed(u): return V0 + (V1 - V0) * np.clip(u / WAKE, 0, 1) ** 1.45                      # studs a second, if he was already going
def going(u): return float(ss(u / GO))
AHEAD = V(0, -30, 1.45)                                                                     # he looks straight ahead, at your height; where you really are is up to the game
SPEEDS = np.array([1.45, 2., 2.7, 3.6, 4.6, 5.7, 6.8, 8.]); PH = 32; PH0 = .30
def column(v):                                              # one stride at one speed, with the tie the way it hangs after a while
    T = gait.Tie(); dt = 2 * gait.step(v) / v / PH; tie = None; out = []
    for k in range(PH * 6):
        ph = (k % PH) / PH; G = gait.pose(v, ph, look=AHEAD, tie=tie); tie = T.step(G, v, dt, n=max(3, int(round(dt * 180))))
        if k >= PH * 5: out.append(local(gait.pose(v, ph, look=AHEAD, tie=tie)))
    return np.array(out)
def wake():
    T = gait.Tie(); tie = None; out, dist, phs = [], [], []; x, ph = 0., PH0; sub = 8; G = gait.pose(gait.SLOW, ph, go=0., look=AHEAD)
    for _ in range(90): tie = T.step(G, 0., 1 / HZ)
    for k in range(int(WAKE * HZ) + 1):
        u = k / HZ; v = speed(u) / M; G = gait.pose(v, ph % 1., go=going(u), look=AHEAD, tie=tie); tie = T.step(G, v * going(u), 1 / HZ); out.append(local(gait.pose(v, ph % 1., go=going(u), look=AHEAD, tie=tie))); dist.append(x * M); phs.append(ph)
        for j in range(sub): w = u + (j + .5) / sub / HZ; q = speed(w) / M; x += q * going(w) / sub / HZ; ph += q * going(w) / (2 * gait.step(q)) / sub / HZ
    return np.array(out), dist, phs
def still(): T = gait.Tie(); G = gait.pose(gait.SLOW, PH0, go=0., look=AHEAD); tie = None; [T.step(G, 0., 1 / HZ) for _ in range(150)]; tie = T.step(G, 0., 1 / HZ); return local(gait.pose(gait.SLOW, PH0, go=0., look=AHEAD, tie=tie))
def num(x): return ('%.5f' % x).rstrip('0').rstrip('.') if abs(x) > 5e-6 else '0'
def cf(m): return '{ ' + ', '.join(num(x) for x in [*m[:3, 3], *m[:3, :3].ravel()]) + ' }'
def pack(F, mv):                                            # 6 bytes for how a bone is turned (the biggest of four numbers left out), 6 more for the ones that also shift
    F = F.reshape(-1, NB, 4, 4); q = Ro.from_matrix(F[:, :, :3, :3].reshape(-1, 3, 3)).as_quat().reshape(-1, NB, 4); big = np.abs(q).argmax(2); q = q * np.sign(np.take_along_axis(q, big[..., None], 2)); out = bytearray()
    for i in range(len(F)):
        for b in range(NB):
            g = int(big[i, b]); r = [max(-16383, min(16383, int(round(x * 32767 / .70711 * .99999)) // 2)) for j, x in enumerate(q[i, b]) if j != g]; out += struct.pack('<hhh', r[0] * 2 + (g & 1), r[1] * 2 + (g >> 1), r[2] * 2)
        for b in mv: out += struct.pack('<hhh', *[int(round(x * 4000)) for x in F[i, b, :3, 3]])
    t = base64.b64encode(bytes(out)).decode(); return ',\n'.join('\t\t"%s"' % t[i:i + 90000] for i in range(0, len(t), 90000))
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex: grid = np.array(list(ex.map(column, SPEEDS)))
    W, dist, phs = wake(); S = still()[None]; allp = np.concatenate([q.reshape(-1, NB, 4, 4) for q in (grid, W, S)])[:, :, :3, 3]; mv = [i for i in range(NB) if np.abs(allp[:, i]).max() > .004]; print('bones that also shift:', [N[i] for i in mv])
    if os.environ.get('NPZ'): np.savez(os.environ['NPZ'], grid=grid, wake=W, still=S, dist=dist, ph=phs, speeds=SPEEDS)
    # the long arm, reaching: how each piece of it is turned in the end, seen from his own front
    reach = [(ID, np.linalg.multi_dot([np.block([[C @ gait.aim(N[ID], d, f) @ C.T, np.zeros((3, 1))], [np.zeros((1, 3)), 1.]]), RW[ID]])) for n, d, f in gait.REACH for ID in [Bn.ID['Long' + n]]]
    j = Bn.ID['Jaw']; J = np.eye(4); J[:3, :3] = gait.r(gait.X, 18); J[:3, 3] = V(0, -.018, -.150); Jw = np.eye(4); Jw[:3, :3] = C @ J[:3, :3] @ C.T; Jw[:3, 3] = C @ J[:3, 3] * M; R = np.eye(4); R[:3, :3] = RW[j][:3, :3]; jaw = np.linalg.inv(R) @ Jw @ R
    head = [cf(np.linalg.inv(RW[i])[:3, :3] @ np.eye(3) if False else np.block([[RW[i][:3, :3], np.zeros((3, 1))], [np.zeros((1, 3)), 1.]])) for i in range(NB)]
    lines = ['-- made by tools/still.py', 'return {', '\tbones = { %s },' % ', '.join('"%s"' % n for n in N), '\tparent = { %s },' % ', '.join(str(p + 1) for p in PAR), '\tmoves = { %s },' % ', '.join(str(i + 1) for i in mv),
        '\t-- how each bone lies in the whole of him when he stands straight', '\tlies = {', *['\t\t%s, -- %s' % (h, n) for h, n in zip(head, N)], '\t},',
        '\tjaw = %s, -- as far down as it goes' % cf(jaw), '\treach = {', *['\t\t{ %d, %s },' % (i + 1, cf(np.block([[m[:3, :3], np.zeros((3, 1))], [np.zeros((1, 3)), 1.]]))) for i, m in reach], '\t},',
        '\tspeeds = { %s }, -- studs a second' % ', '.join(num(v * M) for v in SPEEDS), '\tstep = { %s }, -- and how far one step goes then' % ', '.join(num(gait.step(v) * M) for v in SPEEDS), '\tphases = %d,' % PH,
        '\twake = { hz = %d, frames = %d, seconds = %g,' % (HZ, len(W), WAKE), '\t\tdist = { %s },' % ', '.join(num(x) for x in dist), '\t\tphase = { %s },' % ', '.join(num(x) for x in phs), '\t},',
        '\tgrid = {\n%s\n\t},' % pack(grid, mv), '\tstart = {\n%s\n\t},' % pack(W, mv), '\tstand = {\n%s\n\t},' % pack(S, mv), '}', '']
    # and how it ends (still/source/kill.py): what he does, and where your eyes are meanwhile, both seen from where he stands
    import kill; F = kill.film(); Q = np.array([local(G) for G, _ in F])[::2]; kv = [i for i in range(NB) if np.abs(Q[:, i, :3, 3]).max() > .004]; last = int((kill.OFF + .15) * kill.HZ); lens = [[*(C @ l[0] * M), *(C @ l[1]), *(C @ l[3])] for _, l in F[:last]]; short = lambda x: ('%.3f' % x).rstrip('0').rstrip('.').replace('-0.', '-.').lstrip('0') if abs(x) > 5e-4 else '0'
    open(H + '/src/shared/Still/Ends.luau', 'w').write('\n'.join(['-- made by tools/still.py', 'return {', '\thz = 30,', '\tframes = %d,' % len(Q), '\tmoves = { %s },' % ', '.join(str(i + 1) for i in kv), '\tclip = {\n%s\n\t},' % pack(Q, kv), '\t-- sixty times a second: where your eyes are, where they look, and which way is up', '\tlens = {', *['\t\t%s,' % ', '.join(short(x) for r in lens[i:i + 6] for x in r) for i in range(0, len(lens), 6)], '\t},', '}', '']))
    if os.environ.get('NPZ'): np.savez(os.environ['NPZ'].replace('.npz', '_kill.npz'), clip=Q, lens=np.array(lens))
    print('the end:', len(Q), 'frames,', os.path.getsize(H + '/src/shared/Still/Ends.luau') // 1000, 'KB')
    os.makedirs(H + '/src/shared/Still', exist_ok=True); open(H + '/src/shared/Still/Moves.luau', 'w').write('\n'.join(lines)); print(os.path.getsize(H + '/src/shared/Still/Moves.luau') // 1000, 'KB;', 'he is %.1f studs on after %.0f s; feet land at' % (dist[-1], WAKE), [round(float(np.interp(k / 2, phs, np.arange(len(phs)) / HZ)), 2) for k in range(1, int(phs[-1] * 2) + 1)], 'phase in the end %.3f' % phs[-1])
