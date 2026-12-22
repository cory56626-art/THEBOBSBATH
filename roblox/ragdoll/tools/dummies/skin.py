"""skin.py : sample where the real surface of every character is, for wounds and anything else that has to sit on the skin
(a running game only knows each part's convex hull). Reads w/<name>.npz, writes src/ReplicatedStorage/SkinData.luau:
per character and part, points spread evenly over the outside (3 bytes, in the part's own box) with their normals (2 bytes)."""
import base64, json, os, sys
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [here]
from export import split
from rig import PARTS
COUNT = dict(Head=96, UpperTorso=96, LowerTorso=60, UpperArm=40, LowerArm=36, Hand=24, UpperLeg=44, LowerLeg=36, Foot=30)
OUT = os.path.join(here, '..', '..', 'src', 'ReplicatedStorage', 'SkinData.luau')

def blocked(o, d, tri, reach):
    """does the ray from each o along d meet a triangle within reach?"""
    a, e1, e2 = tri[:, 0], tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]; out = np.zeros(len(o), bool)
    for s in range(0, len(o), 400):
        O, D = o[s:s + 400, None], d[s:s + 400, None]; h = np.cross(D, e2[None]); det = (e1[None] * h).sum(-1); ok = np.abs(det) > 1e-9; inv = 1 / np.where(ok, det, 1)
        sv = O - a[None]; u = (sv * h).sum(-1) * inv; q = np.cross(sv, e1[None]); v = (D * q).sum(-1) * inv; t = (e2[None] * q).sum(-1) * inv
        out[s:s + 400] = (ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > .004) & (t < reach)).any(1)
    return out

def octa(n):
    n = n / np.abs(n).sum(1, keepdims=True); x, y = n[:, 0], n[:, 1]; s = lambda a: np.where(a >= 0, 1., -1.)
    low = n[:, 2] < 0; ox, oy = np.where(low, (1 - np.abs(y)) * s(x), x), np.where(low, (1 - np.abs(x)) * s(y), y)
    return np.stack([ox, oy], 1)

def samples(v, n, t, count, rng):
    tri = v[t]; nt = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); area = np.linalg.norm(nt, axis=1); i = rng.choice(len(t), 1600, p=area / area.sum())
    b = rng.random((1600, 2)); b = np.where(b.sum(1, keepdims=True) > 1, 1 - b, b); p = tri[i, 0] + (tri[i, 1] - tri[i, 0]) * b[:, :1] + (tri[i, 2] - tri[i, 0]) * b[:, 1:]
    m = (n[t[i]] * np.stack([1 - b.sum(1), b[:, 0], b[:, 1]], 1)[..., None]).sum(1); m /= np.linalg.norm(m, axis=1, keepdims=True) + 1e-9
    see = ~blocked(p + m * .002, m, tri, .3); p, m = (p[see], m[see]) if see.sum() > count else (p, m)
    pick = [int(np.argmin(((p - p.mean(0)) ** 2).sum(1) * -1))]; far = ((p - p[pick[0]]) ** 2).sum(1)
    while len(pick) < count: k = int(far.argmax()); pick.append(k); far = np.minimum(far, ((p - p[k]) ** 2).sum(1))
    return p[pick], m[pick]

def main(src='w'):
    names = list(json.load(open(os.path.join(here, 'assets.json')))); rng = np.random.default_rng(7); lines = []; sizes = {}
    for name in names:
        d = np.load(f'{src}/{name}.npz', allow_pickle=True); row = []
        for part, (use, t) in split(d).items():
            v, n = d['v'][use], d['n'][use]; lo, hi = v.min(0), v.max(0); kind = part.replace('Left', '').replace('Right', ''); p, m = samples(v, n, t, COUNT[kind], rng)
            q = np.clip(np.rint((p - lo) / (hi - lo) * 255), 0, 255).astype(np.uint8); o = np.clip(np.rint((octa(m) * .5 + .5) * 255), 0, 255).astype(np.uint8)
            row.append(f'{part} = "{base64.b64encode(np.concatenate([q, o], 1).tobytes()).decode()}"'); sizes[f'{name}.{part}'] = np.round(hi - lo, 3).tolist()
        lines.append(f'\t{name} = {{ ' + ', '.join(row) + ' },')
    open(OUT, 'w').write('-- Made by tools/dummies/skin.py (do not edit): points on the outside of every character, read by Skin.luau.\nreturn {\n' + '\n'.join(lines) + '\n}\n')
    json.dump(sizes, open(f'{src}/skin_sizes.json', 'w')); print(len(names), 'characters', os.path.getsize(OUT) // 1024, 'KB')
if __name__ == '__main__': main(*sys.argv[1:])
