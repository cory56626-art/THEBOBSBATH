# rooms, light and the sculpt, packed for the clean renderer
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
import numpy as np,json,sys; sys.path.insert(0,HERE+'..'); CE=3.05
from skin5 import Skin3
from scipy.spatial import cKDTree as KD
def grid(o,u,v,cell):
    o,u,v=[np.array(q,float) for q in(o,u,v)]; nu,nv=[max(1,int(np.ceil(np.linalg.norm(q)/cell))) for q in(u,v)]; i,j=np.meshgrid(np.arange(nu+1)/nu,np.arange(nv+1)/nv,indexing='ij'); p=o+i[...,None]*u+j[...,None]*v; k=lambda a,b:a*(nv+1)+b; I,Jj=np.meshgrid(np.arange(nu),np.arange(nv),indexing='ij'); I,Jj=I.ravel(),Jj.ravel(); return p.reshape(-1,3),np.stack([k(I,Jj),k(I+1,Jj),k(I+1,Jj+1),k(I,Jj+1)],1)
def room(shot):
    BX=[]; LP=[]; wb=lambda a,b:(BX.append((np.array([*a,0.]),np.array([*b,CE]),'wall')),BX.append((np.array([a[0]-.012,a[1]-.012,0]),np.array([b[0]+.012,b[1]+.012,.11]),'trim'))); lamp=lambda x,y,e:LP.append((x,y,e))
    if shot=='C':
        wb((-6.5,5.9),(6.5,6.1)); wb((-6.5,1.9),(-2.15,2.1)); wb((2.45,1.7),(6.5,1.9)); wb((1.75,-4),(1.95,.35)); wb((-2.35,-4),(-2.15,1.9)); wb((-6.7,1.9),(-6.5,6.1)); wb((6.5,1.7),(6.7,6.1)); wb((-2.3,-4.2),(1.95,-4)); lamp(-4.4,4.9,17); lamp(-.7,5.1,19); lamp(3.6,4.9,15); lamp(-.7,-2.6,.6); lamp(-.6,1.5,1.2)
    else:
        wb((-2.0,-34),(-1.8,-22)); wb((-2.0,-19),(-1.8,-9.5)); wb((-2.0,-6.6),(-1.8,18.6)); wb((1.9,-34),(2.1,-15.)); wb((1.9,-12.4),(2.1,4.4)); wb((1.9,7.),(2.1,14.6)); wb((-2,18.4),(12,18.6)); wb((2.1,14.4),(12,14.6)); wb((-2,-34.2),(2.1,-34))
        for x,s_,y0,y1 in((-2.0,-1,-22,-19),(-2.0,-1,-9.5,-6.6),(2.1,1,-15,-12.4),(2.1,1,4.4,7.)): wb((min(x,x+s_*4.2),y0-.2),(max(x,x+s_*4.2),y0)); wb((min(x,x+s_*4.2),y1),(max(x,x+s_*4.2),y1+.2)); wb((x+s_*4.2-.1,y0-.2),(x+s_*4.2+.1,y1+.2)); lamp(x+s_*2.2,(y0+y1)/2,15)
        for i,y in enumerate(range(17,-34,-4)): lamp(.05,y-.4,(17,14,.5,16,15,.6)[i%6])
        lamp(5.2,16.5,17)
    G={}
    def add(n,p,f,nm): V_,F_,N_,k=G.setdefault(n,([],[],[],[0])); V_.append(p); F_.append(f+k[0]); N_.append(np.tile(nm,(len(p),1))); k[0]+=len(p)
    lo=np.min([b[0] for b in BX],0); hi=np.max([b[1] for b in BX],0)
    for a,b,m in BX:
        d=b-a; ce=.13 if m=='wall' else .5
        add(m,*grid((a[0],b[1],a[2]),(0,-d[1],0),(0,0,d[2]),ce),(-1,0,0)); add(m,*grid((b[0],a[1],a[2]),(0,d[1],0),(0,0,d[2]),ce),(1,0,0)); add(m,*grid(a,(d[0],0,0),(0,0,d[2]),ce),(0,-1,0)); add(m,*grid((b[0],b[1],a[2]),(-d[0],0,0),(0,0,d[2]),ce),(0,1,0))
        if m=='trim': add(m,*grid((a[0],a[1],b[2]),(d[0],0,0),(0,d[1],0),ce),(0,0,1))
    add('carp',*grid((lo[0],lo[1],0),(hi[0]-lo[0],0,0),(0,hi[1]-lo[1],0),.10),(0,0,1)); add('ceil',*grid((lo[0],hi[1],CE),(hi[0]-lo[0],0,0),(0,lo[1]-hi[1],0),.16),(0,0,-1))
    R=dict(np.load(HERE+f'../data/bake_{shot}.npz')); V_=[];F_=[];N_=[];C_=[];M_=[];k=0
    for i,n in enumerate(('wall','trim','carp','ceil')):
        p=np.concatenate(G[n][0]); f=np.concatenate(G[n][1]); c=R[n].astype(np.float64); assert len(c)==len(p),(n,len(c),len(p)); nm=np.concatenate(G[n][2])
        if n=='ceil': q=c.max(1); lim=1.7*np.median(q[q>.01]); c=c*np.minimum(1,lim/np.maximum(q,1e-6))[:,None]
        if n!='trim':                                                        # melt the last of the grain out of the light
            key=np.c_[p,nm*3]; d,j=KD(key).query(key,k=25); w=np.exp(-(d/(.30 if n=='ceil' else .20))**2); c=(c[j]*w[...,None]).sum(1)/w.sum(1)[:,None]
        V_.append(p);N_.append(nm);C_.append(c);M_.append(np.full(len(p),i)); F_.append(np.r_[f[:,[0,1,2]],f[:,[0,2,3]]]+k); k+=len(p)
    a=np.c_[np.concatenate(V_),np.concatenate(N_),np.concatenate(C_),np.concatenate(M_)].astype(np.float32); return a,np.concatenate(F_).astype(np.uint32),LP
def tex():
    from scipy.ndimage import gaussian_filter as gf; r=np.random.default_rng(3); n=1024; nz=lambda s:(lambda x:(x-x.mean())/x.std())(gf(r.standard_normal((n,n)),s,mode='wrap')); y,x=np.mgrid[0:n,0:n]/n
    # wallpaper, one tile = 1.0 m: soft stripes with small arrows printed between them
    st=.5+.5*np.cos(2*np.pi*x*10); st=st**6; u=(x*10+.5)%1-.5; v=(y*14)%1; ar=np.exp(-((np.abs(u)*1.25+v-.62)/.055)**2)*(np.abs(u)<.24)+np.exp(-((np.abs(u)*1.25+v-.40)/.05)**2)*(np.abs(u)<.16); ar=gf(ar,1.2,mode='wrap'); w=1-.09*st-.13*ar+.020*nz((14,.8))+.014*nz(.8)+.03*nz(38); wall=np.clip(np.stack([.60*w,.47*w**1.05,.155*w**1.25],-1),0,1)
    c=1+.20*nz(1.1)+.17*nz(2.4)+.07*nz(9)+.05*nz(60); carp=np.clip(np.stack([.250*c,.185*c,.085*c],-1),.01,1); s=1-.05*np.clip(nz(1.6)-.6,0,3)-.10*np.clip(nz(2.6)-1.5,0,3)+.012*nz(.7)+.02*nz(50); ce=np.clip(np.stack([.60*s,.535*s,.36*s],-1),0,1); sk=np.clip(np.stack([.5+.16*nz((9,1.6)),.5+.16*nz((3.2,2.4)),.5+.16*nz(26)],-1),0,1)
    from PIL import Image; enc=lambda q:np.where(q<=.0031308,q*12.92,1.055*np.maximum(q,1e-9)**(1/2.4)-.055)
    for k,q,l in(('wall',wall,1),('carp',carp,1),('ceil',ce,1),('skin',sk,0)): Image.fromarray(((enc(q) if l else q)*255+.5).astype(np.uint8)).save(k+'.png')
if __name__=='__main__':
    tex(); s=Skin3(HERE+'../rest5.npz'); f=s.f[:,::-1]; v=s.v; n=np.zeros_like(v); fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); [np.add.at(n,f[:,i],fn) for i in range(3)]; n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12; out=((n*(v-np.array([0,0,v[:,2].mean()]))).sum(1)>0).mean(); print('faces out %.2f'%out); 
    if out<.5: n=-n; f=f[:,::-1]
    w4=s.kw/s.kw.sum(1,keepdims=True); np.c_[v,n,w4,s.k].astype(np.float32).tofile('body.bin'); f.astype(np.uint32).tofile('bodyi.bin'); print('body',len(v),len(f))
    for q in 'CD': a,i,LP=room(q); a.tofile(f'room{q}.bin'); i.tofile(f'room{q}i.bin'); json.dump(LP,open(f'lamps{q}.json','w')); print(q,a.shape,len(i),len(LP),'light',a[:,6:9].mean(0).round(2))
