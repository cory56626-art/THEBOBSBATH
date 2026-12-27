# bones, skin and movement for the Remainder. Body space: +x its left, -y the way it faces, z up. Metres and seconds.
import numpy as np; from rest5 import P as R0
V=lambda *a:np.array(a,float); nz=lambda v:v/(np.linalg.norm(v)+1e-12)
def frame(d,n): d=nz(d); b=nz(np.cross(d,n)); return np.stack([d,np.cross(b,d),b],1)          # columns: along the bone, its front, its side
J={k:np.array(v,float) for k,v in R0.items()}
def chain_pts(side):
    A=J['a'+side]; h=nz(A[3]-A[2]); return [A[0],A[1],A[2],A[2]+h*.15,A[2]+h*.31,A[2]+h*.52]
def leg_pts(side): L=J['l'+side]; return [L[0],L[1],L[2],L[4]]
TOR=[J['pel'],J['waist'],J['chest'],J['neck'],J['head'],J['head']+V(0,0,.15)]
CH=[('t',TOR,[.15,.15,.18,.09,.09,.09],[.0,.11,.13,.07,.035]),('al',chain_pts('l'),[.10,.07,.045,.045,.018,.006],[.0,.12,.06,.03,.05]),('ar',chain_pts('r'),[.10,.07,.045,.045,.018,.006],[.0,.12,.06,.03,.05]),('ll',leg_pts('l'),[.145,.10,.07,.06],[.0,.13,.07]),('lr',leg_pts('r'),[.145,.10,.07,.06],[.0,.13,.07])]
IDX={}; n=0
for c,p,_,_ in CH: IDX[c]=(n,len(p)-1); n+=len(p)-1
NB=n
def weights(v):
    out=np.zeros((len(v),NB),np.float32); D=[]; Wc=[]
    for c,p,r,bl in CH:
        p=np.array(p); m=len(p)-1; best=np.full(len(v),9.); s=np.zeros(len(v)); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
        for i in range(m):
            d=p[i+1]-p[i]; t=(v-p[i])@d/(d@d); tc=np.clip(t,0,1); e=np.linalg.norm(v-(p[i]+tc[:,None]*d),axis=1)-(r[i]+(r[i+1]-r[i])*tc); k=e<best; best[k]=e[k]; s[k]=(L[i]+tc*(L[i+1]-L[i]))[k]
        w=np.ones((len(v),m))
        for i in range(1,m):
            b=bl[i]; u=np.clip((s-(L[i]-b))/(2*b),0,1); u=u*u*(3-2*u); w[:,i:]*=u[:,None]**(1); w[:,i-1]*=(1-u)
        w/=w.sum(1,keepdims=True); D.append(best); Wc.append(w)
    D=np.stack(D,1); e=np.exp(-(D-D.min(1,keepdims=True))/.022); e/=e.sum(1,keepdims=True)
    for i,(c,_,_,_) in enumerate(CH): a,m=IDX[c]; out[:,a:a+m]=Wc[i]*e[:,i:i+1]
    out[out<.01]=0; return out/out.sum(1,keepdims=True)
def frames(S):
    """S: dict of joints and front directions -> position and rotation of every bone"""
    Pp=np.zeros((NB,3)); Rr=np.zeros((NB,3,3)); a=IDX['t'][0]
    for i,k in enumerate(['pel','waist','chest','neck']): nx=['waist','chest','neck','head'][i]; Pp[a+i]=S[k]; Rr[a+i]=frame(S[nx]-S[k],S['f_'+k])
    Pp[a+4]=S['head']; Rr[a+4]=frame(S['headup'],S['face'])
    for s in 'lr':
        a=IDX['a'+s][0]; q=S['a'+s]; fr=S['an'+s]
        for i in range(5): Pp[a+i]=q[i]; Rr[a+i]=frame(q[i+1]-q[i],fr[i])
        a=IDX['l'+s][0]; q=S['l'+s]; fr=S['ln'+s]
        for i in range(3): Pp[a+i]=q[i]; Rr[a+i]=frame(q[i+1]-q[i],fr[i])
    return Pp,Rr
F=V(0,-1,0); U=V(0,0,1)
def rest_state():
    S=dict(pel=J['pel'],waist=J['waist'],chest=J['chest'],neck=J['neck'],head=J['head'],headup=U,face=F,f_pel=F,f_waist=F,f_chest=F,f_neck=F)
    for s in 'lr':
        p=chain_pts(s); S['a'+s]=p; S['an'+s]=[F,F]+[J['a'+s+'n']]*3; S['l'+s]=leg_pts(s); S['ln'+s]=[F,F,U]
    return S
P0,Q0=frames(rest_state())
class Skin:
    def __init__(s,f='rest5.npz'):
        d=np.load(f); s.v=d['v'].astype(np.float64); s.f=d['f']; s.w=weights(s.v); s.k=np.argsort(-s.w,1)[:,:4]; s.kw=np.take_along_axis(s.w,s.k,1); s.kw/=s.kw.sum(1,keepdims=True)
        s.loc=np.einsum('bji,nbj->nbi',Q0,s.v[:,None]-P0[None]).astype(np.float32); s.loc=np.take_along_axis(s.loc,s.k[:,:,None],1)
    def pose(s,S):
        p,q=frames(S); o=np.zeros((len(s.v),3),np.float32)
        for j in range(4): b=s.k[:,j]; o+=s.kw[:,j:j+1].astype(np.float32)*(np.einsum('nij,nj->ni',q[b].astype(np.float32),s.loc[:,j])+p[b].astype(np.float32))
        return o
def ik(a,c,l1,l2,pole):
    d=c-a; L=np.linalg.norm(d); m=(l1+l2)*.9985
    if L>m: c=a+d*(m/L); d=c-a; L=m
    u=d/L; x=(l1*l1-l2*l2+L*L)/(2*L); h=np.sqrt(max(0,l1*l1-x*x)); p=nz(pole-u*(pole@u)); return a+u*x+p*h,c
def rot(axis,a):
    x,y,z=nz(axis); c,s=np.cos(a),np.sin(a); C=1-c; return np.array([[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]])
LEN=dict(t=[np.linalg.norm(TOR[i+1]-TOR[i]) for i in range(4)],al=[np.linalg.norm(b-a) for a,b in zip(chain_pts('l'),chain_pts('l')[1:])],ar=[np.linalg.norm(b-a) for a,b in zip(chain_pts('r'),chain_pts('r')[1:])],l=[np.linalg.norm(b-a) for a,b in zip(leg_pts('l'),leg_pts('l')[1:])])
