# where the soles really are, measured on the finished shape
from shots5 import *; from skin5 import Skin3; sk=Skin3('rest5.npz'); v=sk.v; F={k:np.where((v[:,2]<.10)&((v[:,0]>0)==(k=='l')))[0] for k in 'lr'}
class Q: pass
def sub(ix): q=Q(); q.k=sk.k[ix]; q.kw=sk.kw[ix]; return q
SB={k:(v[F[k]],sub(F[k])) for k in 'lr'}
def sole(S):
    R,p=bones(S); o={}
    for k,(x,q) in SB.items(): o[k]=sum(q.kw[:,j:j+1]*(np.einsum('nij,nj->ni',R[q.k[:,j]],x)+p[q.k[:,j]]) for j in range(4))
    return o
if __name__=='__main__':
    for n in ORD:
        s=SH[n](); r=s.r; ts=np.arange(0,(s.tc or s.dur)+.9*(s.tc is not None),1/120); O=[sole(r.state(t)) for t in ts]
        for sg,k in((1,'l'),(-1,'r')):
            lo=np.array([o[k][:,2].min() for o in O]); on=lo<.02; on=on[1:]&on[:-1]; sl=np.array([(lambda a,b:np.median(np.linalg.norm((b-a)[a[:,2]<.03][:,:2],axis=1))*120 if (a[:,2]<.03).any() else 0)(O[i][k],O[i+1][k]) for i in range(len(O)-1)]); er=np.array([np.linalg.norm(r.state(t)['l'+k][2]-r.an[sg][int((t-r.t[0])*240)]) for t in ts])
            print(n,k,'sole lowest %.3f, touching %.0f%% of the time, slides usual %.2f 95%% %.2f m/s, leg too short by up to %.3f'%(lo.min(),on.mean()*100,np.median(sl[on]),np.percentile(sl[on],95),er.max()),'at phase %.2f'%((r.phi(ts[er.argmax()])+(0 if sg>0 else .5))%1),'deepest at phase %.2f'%((r.phi(ts[lo.argmin()])+(0 if sg>0 else .5))%1),'fast slides at phases',sorted({round(float((r.phi(ts[i])+(0 if sg>0 else .5))%1),1) for i in np.where(on&(sl>1.))[0]}))
        L=[x for x in s.T if 0<x<ts[-1]-.05]; print('   sole height when the sound hits (cm):',[round(100*min(sole(r.state(x))[k][:,2].min() for k in 'lr'),1) for x in L])
    print('lands ahead by',fx(0.),'at toe off',fx(STC))
