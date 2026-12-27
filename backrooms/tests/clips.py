# compares what the game's own code does with his bones against the approved movement
import numpy as np, json, sys
C, ORDER, PAR = np.load(sys.argv[1], allow_pickle=True); G = json.load(open(sys.argv[2])); B = json.load(open('assets/bones.json'))['bones']
def m4(c): m = np.eye(4); m[:3, 3] = c[:3]; m[:3, :3] = np.array(c[3:]).reshape(3, 3); return m
for k, rows in G.items():
    e = a = 0
    for r, i in zip(rows, range(0, 9999, 7)):
        T = {'Root': m4(B['Root']['world'])}
        for j, b in enumerate(ORDER):
            T[b] = T[PAR[b]] @ np.linalg.inv(m4(B[PAR[b]]['world'])) @ m4(B[b]['world']) @ C[k]['fr'][i][j]; g = m4(r[j]); e = max(e, np.abs(g[:3, 3] - T[b][:3, 3]).max()); a = max(a, np.degrees(np.arccos(np.clip((np.trace(g[:3, :3].T @ T[b][:3, :3]) - 1) / 2, -1, 1))))
    f = C[k]['fr']; jump = max(np.abs(f[0][:, :3, :3] - f[-1][:, :3, :3]).max(), 0) if C[k]['loop'] else 0; usual = np.abs(np.diff(f[:, :, :3, :3], axis=0)).max((1, 2, 3)); print('%-6s off by at most %.4f studs, %.2f degrees%s' % (k, e, a, ', loop joins with a step of %.3f (usual %.3f, biggest %.3f)' % (jump, np.median(usual), usual.max()) if C[k]['loop'] else ''))
