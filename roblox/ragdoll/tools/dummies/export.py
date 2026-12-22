"""export.py <name> <out.glb> : a built character as one skinned body in Roblox's 15 parts"""
import numpy as np, sys, io, os; here = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [here]
from rig import J, V, PARTS; import factory as X_; from pose import UP, AT; from glb import write_glb; from PIL import Image
FLIP = np.array([-1, 1, -1.])   # glTF looks down +z, Roblox down -z
def bones():
    n = ["Root", "HumanoidRootNode"] + X_.RIGN + list(X_.FACE); up = {**UP, 'LowerTorso': 'HumanoidRootNode', 'HumanoidRootNode': 'Root'}; at = {**AT, 'Root': V(0, 0, 0), 'HumanoidRootNode': V(0, 0, 0)}
    return n, [dict(name=b, parent=n.index(up[b]) if b in up else -1, head=np.asarray(at[b], float) * FLIP) for b in n]
def split(d):
    """one mesh per body part: every triangle goes to the part that moves it most"""
    W, f = d['W'], d['f']; names = [str(b) for b in d['bones']]; own = np.stack([W[:, names.index(p)] + (W[:, [names.index(b) for b in X_.FACE]].sum(1) if p == 'Head' else 0) for p in PARTS], 1); part = own[f].sum(1).argmax(1); out = {}
    for i, p in enumerate(PARTS): t = f[part == i]; use = np.unique(t); out[p] = (use, np.searchsorted(use, t))
    return out
def png(path, size=None):
    im = Image.open(path); im = im if size is None or im.width == size else im.resize((size, size), Image.LANCZOS); b = io.BytesIO(); im.save(b, 'PNG', optimize=False, compress_level=9); return b.getvalue()
def export(name, path, size=None, src='w'):
    d = np.load(f'{src}/{name}.npz', allow_pickle=True); n, bn = bones(); assert n == [str(b) for b in d['bones']]; o = np.argsort(-d['W'], 1)[:, :4]; w = np.take_along_axis(d['W'], o, 1); w = np.where(w < .01, 0, w); w /= w.sum(1, keepdims=True); o = np.where(w > 0, o, 0)
    ms = [dict(name=p + '_Geo', pos=d['v'][u] * FLIP, nrm=d['n'][u] * FLIP, uv=d['uv'][u], idx=t, joints=o[u], weights=w[u], material=0) for p, (u, t) in split(d).items()]
    mat = [dict(name='Skin', base=png(f'{src}/{name}_base.png', size), normal=png(f'{src}/{name}_normal.png', size), rough=png(f'{src}/{name}_rm.png', size), roughness=1., metallic=1., glow=png(f'{src}/{name}_glow.png', size) if os.path.exists(f'{src}/{name}_glow.png') else None)]; write_glb(path, ms, mat, bn); return {m['name'][:-4]: len(m['idx']) for m in ms}
if __name__ == '__main__': print(export(sys.argv[1], sys.argv[2]), os.path.getsize(sys.argv[2]) // 1024, 'KB')
