import numpy as np
d=np.load('w/base.npz'); v=d['body_v'].copy(); cx=(v[:,0].min()+v[:,0].max())/2; v[:,0]-=cx
f=d['body_f']; fs=d['body_fs']
print('centre x',cx)
ids=np.unique(fs)
for i in ids:
    vi=np.unique(f[fs==i]); p=v[vi]; print(i,len(vi),'x',p[:,0].min().round(3),p[:,0].max().round(3),'y',p[:,1].min().round(3),p[:,1].max().round(3),'z',p[:,2].min().round(3),p[:,2].max().round(3))
