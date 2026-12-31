# puts somebody else's motion clip (glTF, only its bones are read) on Remainder's skeleton, to look at.  onhim.py style|ual FILE CLIP OUT.json [SECONDS] [START].  Nothing of it goes into the game
import sys, json, struct, os
R=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))+'/'; sys.path[:0]=[R+'remainder/source',R+'backrooms/tools']; sys.dont_write_bytecode=True; os.chdir(R+'backrooms')
import numpy as np
from gait5 import *; import bake
from scipy.spatial.transform import Rotation as Ro, Slerp
kind,f,clip,out=sys.argv[1:5]; SEC=float(sys.argv[5]) if len(sys.argv)>5 else 4.; START=float(sys.argv[6]) if len(sys.argv)>6 else None
b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); B=b[28+n:]
CT={5126:('<f4',4),5123:('<u2',2),5121:('u1',1),5122:('<i2',2),5120:('i1',1)}; NC=dict(SCALAR=1,VEC3=3,VEC4=4,MAT4=16)
def acc(i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t,_=CT[a['componentType']]; c=NC[a['type']]; x=np.frombuffer(B,t,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c).astype(float)
    if a.get('normalized'): x/={5123:65535,5122:32767,5121:255,5120:127}[a['componentType']]
    return x
nodes=j['nodes']; name={x.get('name'):i for i,x in enumerate(nodes)}; par={c:i for i,x in enumerate(nodes) for c in x.get('children',[])}
an=[a for a in j['animations'] if a['name']==clip or clip=='-'][0]; ch={}
for c in an['channels']: s=an['samplers'][c['sampler']]; ch[(c['target']['node'],c['target']['path'])]=(acc(s['input'])[:,0],acc(s['output']))
T1=max(v[0][-1] for v in ch.values()); FPS=60; ts=np.arange(0,T1+1e-6,1/FPS); Nf=len(ts)
def track(i,p,d):
    if (i,p) not in ch: return np.repeat(np.array(d,float)[None],Nf,0)
    t,v=ch[(i,p)]
    if len(t)==1: return np.repeat(v[:1],Nf,0)
    if p=='rotation': return Slerp(t,Ro.from_quat(v))(np.clip(ts,t[0],t[-1])).as_quat()
    return np.stack([np.interp(ts,t,v[:,k]) for k in range(v.shape[1])],1)
W={}; RT={}
def world(i,rest=False):
    D=RT if rest else W
    if i in D: return D[i]
    x=nodes[i]; q=np.array([x.get('rotation',[0,0,0,1])]) if rest else track(i,'rotation',x.get('rotation',[0,0,0,1])); t=np.array([x.get('translation',[0,0,0])],float) if rest else track(i,'translation',x.get('translation',[0,0,0])); r=Ro.from_quat(q).as_matrix()
    if i in par: pr,pt=world(par[i],rest); D[i]=(pr@r, pt+np.einsum('nij,nj->ni',pr,t))
    else: D[i]=(r,t)
    return D[i]
if kind=='style': BN=dict(hips='Hips',s1='Chest2',s2='Chest4',neck='Neck',head='Head',**{s+k:v+n for s,v in(('l','Left'),('r','Right')) for k,n in dict(sh='Shoulder',el='Elbow',wr='Wrist',we='Wrist_end',hp='Hip',kn='Knee',an='Ankle',to='Toe').items()})
elif 'pelvis' in name: BN=dict(hips='pelvis',s1='spine_02',s2='spine_03',neck='neck_01',head='Head',**{s+k:n+s for s in 'lr' for k,n in dict(sh='upperarm_',el='lowerarm_',wr='hand_',we='middle_01_',hp='thigh_',kn='calf_',an='foot_',to='ball_').items()})
else: BN=dict(hips='DEF-hips',s1='DEF-spine.002',s2='DEF-spine.003',neck='DEF-neck',head='DEF-head',**{s+k:n+'.'+s.upper() for s in 'lr' for k,n in dict(sh='DEF-upper_arm',el='DEF-forearm',wr='DEF-hand',we='DEF-f_middle.01',hp='DEF-thigh',kn='DEF-shin',an='DEF-foot',to='DEF-toe').items()})
C=np.array([[0,0,1.],[1,0,0],[0,1,0]])                                        # theirs (y up, facing z, left is x) to ours (x ahead, y left, z up)
Pw,Tn={}, {}
for k,nm in BN.items():
    i=name[nm]; r,p=world(i); r0,_=world(i,True); Pw[k]=p@C.T; Tn[k]=np.einsum('ij,njk,kl->nil',C,r@r0[0].T,C.T)     # how far each part is turned from their rest pose (standing, arms out)
# their rest pose may not face the way we think: turn it so the feet point ahead
rp=lambda k:(world(name[BN[k]],True)[1]@C.T)[0]
fw=rp('lto')-rp('lan')+rp('rto')-rp('ran'); y0=np.arctan2(fw[1],fw[0]); Z=lambda a:np.array([[np.cos(a),-np.sin(a),0],[np.sin(a),np.cos(a),0],[0,0,1.]])
if abs(y0)>.3: Q=Z(-y0); Pw={k:v@Q.T for k,v in Pw.items()}; Tn={k:Q@v@Q.T for k,v in Tn.items()}
# the straightest, steadiest stretch
sm=lambda x,w:np.stack([np.convolve(np.pad(x[:,k],(w,w),'edge'),np.hanning(2*w+1)/np.hanning(2*w+1).sum(),'valid') for k in range(x.shape[1])],1)
hip=Pw['hips'][:,:2]; need=int(SEC*FPS); loop=Nf-1<need
if not loop:
    s=sm(hip,18); v=np.gradient(s,axis=0)*FPS; sp=np.linalg.norm(v,axis=1); fc=sm(Tn['hips'][:,:2,0],12); fc/=np.linalg.norm(fc,axis=1,keepdims=True); al=(fc*v).sum(1)/(sp+1e-6)
    ks=[k for k in Pw if k!='hips']; Ft=np.stack([Pw[k]-Pw['hips']*[1,1,0] for k in ks],1); c_,s_=fc[:,0],fc[:,1]; Ft=np.concatenate([np.stack([Ft[...,0]*c_[:,None]+Ft[...,1]*s_[:,None],-Ft[...,0]*s_[:,None]+Ft[...,1]*c_[:,None],Ft[...,2]],2),],1)
    top=np.quantile(sp,.93); best=None; e=14
    for P in range(33,170,3):
        A=np.arange(e+2,Nf-P-8,2); D=np.mean([np.linalg.norm(Ft[A+o]-Ft[A+P+o],axis=2).mean(1) for o in(0,4,-4)],0); d=hip[A+P]-hip[A]; l=np.linalg.norm(d,axis=1); cs=np.r_[0,np.cumsum(np.linalg.norm(np.diff(s,axis=0),axis=1))]; st=l/(cs[A+P]-cs[A]+1e-6); ca=np.r_[0,np.cumsum(al)]; m_=(ca[A+P]-ca[A])/P; vv=l/P*FPS
        cost=D+3*np.maximum(0,.985-st)+1.5*np.maximum(0,.96-m_)+.25*np.maximum(0,.9-vv/top)-.012*min(P/60,2.2); i=int(cost.argmin())
        if best is None or cost[i]<best[0]: best=(cost[i],int(A[i]),P,D[i],st[i],m_[i],vv[i])
    _,a,P,D,st,m_,vv=best; print(os.path.basename(f),'loop of %.2f s from %.1f s: ends %.3f m from where it began, straight %.2f, faces ahead %.2f, %.2f m/s (fastest %.2f)'%(P/FPS,a/FPS,D,st,m_,vv,top))
    idx=np.arange(a-e,a+P); d=hip[a+P]-hip[a]; h=np.arctan2(d[1],d[0]); full=need; need=len(idx)
else: idx=np.arange(need)%(Nf-1); h=0.; print(clip,'loops every %.2f s'%T1)
Q=Z(-h); K=(L1+L2)/np.mean([np.linalg.norm(rp('lkn')-rp('lhp'))+np.linalg.norm(rp('lan')-rp('lkn'))]); rest={k:R2L@J[k] for k in('pel','waist','chest','neck','head')}
fr=[]; xs=[]; path=sm((hip[idx]@Q[:2,:2].T),25) if not loop else np.zeros((need,2)); low=[]
for m,i in enumerate(idx):
    g=lambda k:Q@Pw[k][i]; t=lambda k:Q@Tn[k][i]@Q.T@Q if False else Q@Tn[k][i]; o=np.array([*path[m],0.]) if not loop else np.zeros(3)
    S={}; S['pel']=(g('hips')-o)*K; r0,r1,r2,rn,rh=[t(k) for k in('hips','s1','s2','neck','head')]
    S['waist']=S['pel']+r0@(rest['waist']-rest['pel']); S['chest']=S['waist']+r1@(rest['chest']-rest['waist']); S['neck']=S['chest']+r2@(rest['neck']-rest['chest']); S['head']=S['neck']+rn@(rest['head']-rest['neck'])
    X=V(1,0,0); S.update(f_pel=r0@X,f_waist=r1@X,f_chest=r2@X,f_neck=rn@X,headup=rh@U,face=rh@X)
    for sg,s in((1,'l'),(-1,'r')):
        hp=S['pel']+r0@V(0,sg*HW,0); ak=hp+(g(s+'an')-g(s+'hp'))*K; kn0=(g(s+'kn')-g(s+'hp')); kn,ak=ik(hp,ak,L1,L2,nz(kn0-nz(g(s+'an')-g(s+'hp'))*(kn0@nz(g(s+'an')-g(s+'hp'))))+r0@X*.05); fd=nz(g(s+'to')-g(s+'an')); fd=nz(fd+V(0,0,.0))
        d1,d2=nz(kn-hp),nz(ak-kn); f1=mr(V(0,0,-1),d1)@(r0@X); f2=mr(d1,d2)@f1; S['l'+s]=[hp,kn,ak,ak+fd*L3]; S['ln'+s]=[f1,f2,nz(np.cross(fd,r0@V(0,1,0)))]
        off=R2L@(J['a'+s][0]-J['chest']); sh=S['chest']+r2@off; L=LEN['a'+s]; e1,e2,e3=[nz(g(s+q)-g(s+p)) for p,q in(('sh','el'),('el','wr'),('wr','we'))]
        X2=V(1,0,.25); bend=lambda u:(nz(e1+X2*.9*u),nz(e2+X2*1.8*u+V(0,0,.5*u)),nz(e3+X2*2.2*u+V(0,0,.8*u)))         # his arms are half as long again: never through the floor, and never with a jerk
        deep=lambda q:sh[2]+q[0][2]*L[0]+q[1][2]*L[1]+min(0,q[2][2])*(L[2]+L[3]+L[4])-.06
        if deep((e1,e2,e3))<0:
            lo_,hi_=0.,1.5
            for _ in range(24): mid=(lo_+hi_)/2; lo_,hi_=(lo_,mid) if deep(bend(mid))>0 else (mid,hi_)
            e1,e2,e3=bend(hi_)
        pn=t(s+'wr')@V(0,0,-1); pn=nz(pn-e3*(pn@e3)); rd=nz(chain_loc(sg)); R1=mr(rd,e1); R2=mr(R1@rd,e2)@R1; R3=mr(R2@rd,e3)@R2; z=R3@PALM[sg]; z=nz(z-e3*(z@e3)); tw=np.arctan2(np.cross(z,pn)@e3,z@pn); cu=.38
        n1=t(s+'sh')@X; n1=nz(n1-e1*(n1@e1)); n2=t(s+'el')@X; n2=nz(n2-e2*(n2@e2)); bx=np.cross(e3,pn); p=[sh,sh+e1*L[0]]; p.append(p[1]+e2*L[1]); p.append(p[2]+e3*L[2]); e4=rot(bx,cu*.7)@e3; e5=rot(bx,cu*1.7)@e3; p.append(p[3]+e4*L[3]); p.append(p[4]+e5*L[4]); S['a'+s]=p; S['an'+s]=[n1,n2,pn,rot(bx,cu*.7)@pn,rot(bx,cu*1.7)@pn]
    low.append(min(S['ll'][3][2],S['lr'][3][2],S['ll'][2][2]-.10,S['lr'][2][2]-.10)); fr.append(S); xs.append(o[0]*K)
lift=-np.percentile(low,4)
rel=[]
for S in fr:
    for k,v in S.items():
        if k in('pel','waist','chest','neck','head'): S[k]=v+V(0,0,lift)
        elif k in('al','ar','ll','lr'): S[k]=[q+V(0,0,lift) for q in v]
    rel.append(bake.local(S,0.)[0])
rel=np.array(rel)
if not loop:
    G=rel[e:].copy()
    for q in range(e): G[P-e+q]=bake.mix(G[P-e+q],rel[q],float(ss((q+1)/(e+1))))
    lap=xs[-1]-xs[e]+(xs[-1]-xs[-2]); xs=[xs[e+m%P]+lap*(m//P) for m in range(full)]; rel=G[np.arange(full)%P]; need=full
spd=float(os.environ.get('SPD',0))
dist=[(x-xs[0])*3 for x in xs] if not loop else [spd*m/FPS for m in range(need)]
json.dump(dict(order=bake.ORDER,frames=np.round(rel[:,:,:3,:4],5).tolist(),dist=np.round(dist,4).tolist()),open(out,'w')); print('  %.1f studs/s, lifted %.2f, head %.2f m up'%((dist[-1]-dist[0])/SEC,lift,np.mean([S['head'][2] for S in fr])))
