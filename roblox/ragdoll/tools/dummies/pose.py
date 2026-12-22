"""pose.py <name> <out npz> [tint] [pose] : bends a built character and writes a file for look.py"""
import numpy as np, os, sys; sys.path[:0] = [__import__('os').path.dirname(__import__('os').path.abspath(__file__))]
from rig import J, V; import factory as X_, head as H; from PIL import Image
UP = dict(UpperTorso='LowerTorso', Head='UpperTorso', **{b: 'Head' for b in X_.FACE})
for s in ('Left', 'Right'): UP.update({s+'UpperArm': 'UpperTorso', s+'LowerArm': s+'UpperArm', s+'Hand': s+'LowerArm', s+'UpperLeg': 'LowerTorso', s+'LowerLeg': s+'UpperLeg', s+'Foot': s+'LowerLeg'})
AT = {'LowerTorso': J['Root'], 'UpperTorso': J['Waist'], 'Head': J['Neck'], **X_.FACE}
for s in ('Left', 'Right'): AT.update({s+a: J[s+b] for a, b in (('UpperArm','Shoulder'),('LowerArm','Elbow'),('Hand','Wrist'),('UpperLeg','Hip'),('LowerLeg','Knee'),('Foot','Ankle'))})
def rot(x, y, z):
    x, y, z = np.radians([x, y, z]); c, s = np.cos, np.sin; return np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]]) @ np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]]) @ np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]])
POSES = {'rest': {}, 'run': dict(UpperTorso=(-14,14,0), Head=(8,-10,0), RightUpperArm=(65,0,12), RightLowerArm=(95,0,0), LeftUpperArm=(-55,0,-14), LeftLowerArm=(80,0,0), RightUpperLeg=(-25,0,0), RightLowerLeg=(-55,0,0), LeftUpperLeg=(75,0,0), LeftLowerLeg=(-85,0,0), Jaw=(-20,0,0), BrowR=(0,0,0,.05), BrowL=(0,0,0,.05)),
 'scared': dict(UpperTorso=(12,0,0), Head=(10,12,0), RightUpperArm=(80,0,40), RightLowerArm=(100,0,0), LeftUpperArm=(80,0,-40), LeftLowerArm=(100,0,0), Jaw=(-24,0,0), LidR=(14,0,0), LidL=(14,0,0), LowR=(-10,0,0), LowL=(-10,0,0), BrowR=(0,0,-16,.07), BrowL=(0,0,16,.07), EyeR=(6,10,0), EyeL=(6,10,0)),
 'angry': dict(LidR=(-22,0,0), LidL=(-22,0,0), LowR=(14,0,0), LowL=(14,0,0), BrowR=(0,0,24,-.045), BrowL=(0,0,-24,-.045), Jaw=(-9,0,0)), 'ko': dict(LidR=(-66,0,0), LidL=(-66,0,0), LowR=(16,0,0), LowL=(16,0,0), Jaw=(-16,0,0), BrowR=(0,0,-10,.0), BrowL=(0,0,10,.0), Head=(-10,0,12)),
 'cheer': dict(RightUpperArm=(150,0,28), LeftUpperArm=(150,0,-28), RightLowerArm=(25,0,0), LeftLowerArm=(25,0,0), RightUpperLeg=(18,0,16), LeftUpperLeg=(-20,0,-16), RightLowerLeg=(-20,0,0), LeftLowerLeg=(-30,0,0), Head=(8,0,0), Jaw=(-16,0,0)),
 'sit': dict(RightUpperLeg=(88,0,10), LeftUpperLeg=(80,0,-14), RightLowerLeg=(-70,0,0), LeftLowerLeg=(-40,0,0), UpperTorso=(-12,10,6), Head=(-14,-20,10), RightUpperArm=(20,0,60), LeftUpperArm=(-20,0,-75), RightLowerArm=(60,0,0), LeftLowerArm=(30,0,0), LidR=(-30,0,0), LidL=(-20,0,0), Jaw=(-12,0,0))}
def pose(name, out, tint='#f0c428', p='rest', shift=(0, 0, 0)):
    d = np.load(f'w/{name}.npz', allow_pickle=True); v, n, W, bones = d['v'], d['n'], d['W'], [str(b) for b in d['bones']]; P = POSES[p]; M = {}
    def world(b):
        if b in M: return M[b]
        a = world(UP[b]) if b in UP else np.eye(4); t = P.get(b, (0, 0, 0)); m = np.eye(4); m[:3, :3] = rot(*t[:3]); h = AT.get(b, V(0, 0, 0)); m[:3, 3] = h - m[:3, :3] @ h + V(0, t[3] if len(t) > 3 else 0, 0); M[b] = a @ m; return M[b]
    ms = np.stack([world(b) for b in bones]); T = np.einsum('nb,bij->nij', W, ms); v2 = np.einsum('nij,nj->ni', T[:, :3, :3], v) + T[:, :3, 3]; n2 = X_.unit(np.einsum('nij,nj->ni', T[:, :3, :3], n)); lo = v2[:, 1].min(); v2[:, 1] += -3.642 - lo if p in ('sit', 'run') else 0
    im = np.asarray(Image.open(f'w/{name}_base.png'), np.float32) / 255; c = X_.hexc(tint); Image.fromarray(((im[..., :3] * im[..., 3:] + c * (1 - im[..., 3:])) * 255 + .5).astype(np.uint8)).save(f'w/{name}_tint{tint[1:]}.png', compress_level=2)
    r = os.path.abspath(f'w/{name}'); np.savez(out, v=v2 + np.array(shift), f=d['f'], n=n2, uv=d['uv'], tex=np.array(dict(base=f'{r}_tint{tint[1:]}.png', normal=f'{r}_normal.png', rough=f'{r}_rough.png', metal=f'{r}_metal.png'), dtype=object))
def crowd(items, out):
    """items: (name, tint, pose, x, turn) side by side"""
    o = {}
    for i, (nm, tint, p, x, turn) in enumerate(items):
        pose(nm, f'{out}.part.npz', tint, p); d = dict(np.load(f'{out}.part.npz', allow_pickle=True)); r = rot(0, turn, 0); d['v'] = d['v'] @ r.T + [x, 0, 0]; d['n'] = d['n'] @ r.T
        o.update({f'k{i}{q}': a for q, a in d.items()})
    np.savez(out, **o)
if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'crowd': crowd([(q.split(':')[0], q.split(':')[1], q.split(':')[2], float(q.split(':')[3]), float(q.split(':')[4])) for q in a[2:]], a[1])
    else: pose(a[0], a[1], *(a[2:4]))
