# moves.py FILE.json ...: how he moves, in numbers: do planted feet slide, does anything go through the floor or the ceiling, does any joint jerk
import sys, json, numpy as np
for f in sys.argv[1:]:
    d = json.load(open(f)); n = d['names']; F = d['frames']; B = np.array([q['bones'] for q in F]).reshape(len(F), len(n), 12); P = B[:, :, :3]; I = {k: i for i, k in enumerate(n)}; mode = np.array([q['plays'] for q in F]); age = np.array([q['age'] for q in F]); yaw = np.unwrap([q['yaw'] for q in F]); at = np.array([[q['x'], q['z']] for q in F])
    print(f.split('/')[-1])
    for m in ('run', 'prowl', 'walk', 'halt', 'rest', 'kill', 'drag'):
        s = (mode == m) & (age > .3); s[1:] &= mode[:-1] == m; s[0] = False
        if s.sum() < 30: continue
        v = np.r_[0, np.linalg.norm(np.diff(at, axis=0), axis=1)] * 60; w = np.abs(np.r_[0, np.diff(yaw)]) * 60; o = []
        for side in ('Left', 'Right'):
            a = P[:, I[side + 'Foot']]; q = np.r_[0, np.linalg.norm(np.diff(a[:, [0, 2]], axis=0), axis=1)] * 60; low = a[:, 1] < np.quantile(a[s, 1], .12) + .06; o.append((q[s & low], q[s & low & (w > .5)]))
        slide = np.concatenate([x[0] for x in o]); turn = np.concatenate([x[1] for x in o]); hands = P[s][:, [I[a + b] for a in ('Left', 'Right') for b in ('Palm', 'Fingers', 'FingerTips')], 1]
        J = np.diff(P[:, [I[k] for k in ('LeftPalm', 'RightPalm', 'Head', 'LeftShin', 'RightShin')]], 2, axis=0) * 3600; J = np.linalg.norm(J, axis=2)[s[2:]]
        print('  %-6s %4d frames  speed %4.1f  planted foot slides %.1f studs/s (in corners %.1f)  hands lowest %.2f  head highest %.2f  feet lowest %.2f  knees, hands, head jerk at most %s' % (m, s.sum(), np.median(v[s]), np.median(slide) if len(slide) else 0, np.median(turn) if len(turn) else 0, hands.min(), P[s][:, I['Head'], 1].max(), P[s][:, [I['LeftFoot'], I['RightFoot']], 1].min(), (np.quantile(J, .999, axis=0)).round().astype(int).tolist()))
