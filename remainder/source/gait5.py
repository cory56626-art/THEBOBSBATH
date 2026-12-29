# Remainder's run, the way Bellhop runs: a real sprint underneath, one hand always reaching, the other thrown behind and in front, a still head, and nothing ever pauses
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
import numpy as np; from rig5 import *
from scipy.interpolate import CubicSpline
D=np.radians; ss=lambda x:(lambda u:u*u*(3-2*u))(np.clip(x,0,1)); PI2=2*np.pi
Z=np.load(HERE+'data/sprint.npz'); PER=float(Z['P']); TD=.570                       # the left foot touches down here in the recording
def ev(k,ph): x=PI2*(np.asarray(ph,float)+TD/PER); return np.stack([np.ones_like(x)]+[f(h*x) for h in range(1,5) for f in(np.cos,np.sin)],-1)@Z[k]
ANG={}
g=np.arange(240)/240.
for k in('th','sh','ft'):
    a=[np.unwrap(np.arctan2(v[:,0],-v[:,2])) for v in(ev(k+'_l',g),ev(k+'_r',g+.5))]; a[1]+=PI2*np.round((a[0].mean()-a[1].mean())/PI2); ANG[k]=(a[0]+a[1])/2                 # both legs equally good
per=lambda y,ph:np.interp(np.asarray(ph)%1,np.r_[g,1.],np.r_[y,y[0]])
L1,L2,L3=LEN['l']; LEG=L1+L2; HW=.145; STC=.28
TH=lambda p:per(ANG['th'],p)*1.16+D(3)+D(9)*np.exp(4*(np.cos(PI2*(p-.78))-1)); SH=lambda p:per(ANG['sh'],p)*1.0+D(6)*np.exp(3*(np.cos(PI2*(p-.93))-1)); FT=lambda p:np.pi/2-per(ANG['ft'],p)      # FT: how far the toes point down
c=np.linspace(.02,STC-.03,30); fx=lambda p:L1*np.sin(TH(p))+L2*np.sin(SH(p)); SPD=-np.polyfit(c,fx(c),1)[0]                             # metres per whole stride that keep the feet from sliding
bmp=lambda p,c,k:np.exp(k*(np.cos(PI2*(p-c))-1))
two=lambda p,c,k:bmp(p,c,k)+bmp(p,c+.5,k)
def lay(x,y,pit,fl=.24):                                                                                                              # foot resting on its toes, heel up by pit
    B_=.262; toe=np.stack([x+B_,y,np.full_like(x,.036)],-1); cs,sn=np.cos(pit),np.sin(pit); return toe+np.stack([-B_*cs+.096*sn,0*x,.096*cs+B_*sn],-1)
def noise(t,seed,f=.7):
    r=np.random.default_rng(seed); return sum(a*np.sin(PI2*f*w*t+p) for a,w,p in zip((.6,.45,.3),(1.,1.63,2.41),r.uniform(0,PI2,3)))
class Run:
    HOLD=.78                                                                                                                          # how still the head is held against the body
    def shape(s,P,ph,N): pass                                                                                                         # looser movement changes the body here (gait7)
    def __init__(s,T,t0,t1,stop=None,seed=1,v=None,first=1,reach=None,HZ=240,grab=None):
        """T: when each foot lands.  stop: index in T of the landing where it stops dead"""
        s.T=np.array(T,float); s.t=np.arange(t0,t1+1e-6,1/HZ); t=s.t; n=len(t); T_=s.T; med=np.median(np.diff(T_)); e=np.r_[T_[0]-med*np.arange(6,0,-1),T_,T_[-1]+med*np.arange(1,7)]; i0=np.arange(len(e))-6
        s.phi=CubicSpline(e,i0*.5+(0 if first>0 else .5)); s.first=first; s.side=lambda i:first*(1 if i%2==0 else -1)
        ph=s.phi(t); s.v=v or SPD/(2*med); s.stop=stop; s.grab=grab; ts=s.T[stop] if stop is not None else 1e9; s.ts=ts; run=t<=ts; k=int(run.sum())-1; N=lambda q,f=.7:noise(t,seed*100+q,f)
        P={}
        # hips: drop as each foot takes the weight, float between steps
        P['x']=s.v*t+.030*np.sin(2*PI2*(ph-.02)); P['y']=-.045*np.cos(PI2*(ph-.17))*-1+.02*N(1,.4); P['z']=1.372+.066*np.cos(2*PI2*(ph-.415))+.012*np.cos(4*PI2*(ph-.40))
        P['pyaw']=D(15)*np.cos(PI2*(ph-.06+.5)); P['proll']=D(7)*np.cos(PI2*(ph-.17))
        j=lambda c:two(ph,c,5)                                                                                                      # the shock of each landing travels up the body: hips, back, shoulders, arms, hands
        P['p0']=D(27+2.5*N(2)+4*j(.13)); P['p1']=D(43+3*N(3)+6*j(.17)); P['p2']=D(57+3*N(4)+7*j(.21))
        P['r0']=D(4)*np.cos(PI2*(ph-.20)); P['r1']=D(9)*np.cos(PI2*(ph-.24))+D(2.5)*N(5); P['r2']=D(13)*np.cos(PI2*(ph-.28))+D(3)*N(6)
        P['syaw']=D(27+4*N(7))*np.cos(PI2*(ph-.075))+D(-9)                                                                          # chest turns against the hips
        P['np']=D(64+3*N(8)); P['nr']=D(24+5*N(9,.4))
        # the long right hand: always out in front of it, reaching for you, bobbing late
        c=lambda d:np.cos(PI2*(ph-d)); R_=0 if reach is None else reach(t)
        P['R1p']=D(33)+D(9)*c(.60)-D(5)*j(.24)+D(3)*N(10)+D(34)*R_; P['R1q']=D(17)+D(5)*c(.30)+D(3)*N(11)-D(10)*R_
        P['R2p']=D(80)+D(9)*c(.68)-D(8)*j(.29)+D(3)*N(12)+D(12)*R_; P['R2q']=D(-19)+D(5)*c(.38)+D(3)*N(13)+D(3)*R_
        P['R3p']=D(96)+D(11)*c(.76)-D(12)*j(.34)+D(4)*N(14)-D(4)*R_; P['R3q']=D(-14)+D(8)*c(.46); P['Rc']=D(22)+D(9)*c(.84)+D(6)*N(15,1.1)-D(12)*R_; P['Rt']=D(78)+D(8)*N(16)
        # the left arm: thrown right up behind, then whipped down and through in front, each part a little later than the one above it
        w=lambda d:np.cos(PI2*(ph-d)+.35*np.sin(PI2*(ph-d)))
        P['L1p']=D(-29)-D(70)*w(.04)+D(4)*N(17); P['L1q']=D(31)+D(17)*w(.04)+D(3)*N(18)
        P['L2p']=D(6)-D(60)*w(.115)+D(5)*N(19); P['L2q']=D(12)+D(20)*w(.10)
        P['L3p']=D(10)-D(62)*w(.185)+D(6)*N(20); P['L3q']=D(2)+D(16)*w(.17); P['Lc']=D(26)+D(12)*w(.27); P['Lt']=D(20)+D(10)*w(.2)
        s.shape(P,ph,N); s.D_=0.
        if stop is not None:                                                                                                          # it stops dead: every part keeps the speed it had and swings itself out
            u=np.clip(t-ts,0,None); h=1/HZ; br=np.sin(PI2*u*.23)*ss(u/1.5)
            stand=dict(y=0.,z=1.495,pyaw=D(0),proll=D(2),p0=D(2),p1=D(5),p2=D(17),r0=D(1),r1=D(-2),r2=D(5),syaw=D(-3),np=D(24),nr=D(47),R1p=D(5),R1q=D(11),R2p=D(9),R2q=D(3),R3p=D(5),R3q=D(1),Rc=D(13),Rt=D(12),L1p=D(1),L1q=D(10),L2p=D(9),L2q=D(3),L3p=D(6),L3q=D(1),Lc=D(16),Lt=D(12))
            W_=dict(z=(8.5,.62),y=(8,.8),pyaw=(9,.6),proll=(8,.6),p0=(9.5,.62),p1=(8.6,.55),p2=(7.6,.50),r0=(8,.6),r1=(7.5,.55),r2=(7,.5),syaw=(7,.5),np=(6.4,.7),nr=(4.2,.9),R1p=(4.9,.34),R1q=(5.4,.5),R2p=(4.5,.30),R2q=(5,.5),R3p=(4.9,.30),R3q=(5,.5),Rc=(6,.5),Rt=(5,.8),L1p=(5.0,.34),L1q=(5.6,.5),L2p=(4.6,.30),L2q=(5,.5),L3p=(5.,.30),L3q=(5,.5),Lc=(6,.5),Lt=(5,.8))
            for q,x1 in stand.items():
                x=P[q]; x0=x[k]; v0=(x[k]-x[k-1])/h; om,ze=W_[q]; wd=om*np.sqrt(1-ze*ze); A=x0-x1; B_=(v0+ze*om*A)/wd; x[k:]=(x1+np.exp(-ze*om*u)*(A*np.cos(wd*u)+B_*np.sin(wd*u)))[k:]
            P['p1']=P['p1']+D(1.1)*br; P['p2']=P['p2']+D(1.6)*br; P['z']=P['z']-.004*br
            v0=(P['x'][k]-P['x'][k-1])/h; pl=P['x'][k]+fx(0.)-.02; Dd=pl-P['x'][k]; om=v0/Dd; s.D_=Dd; P['x'][k:]=(pl-Dd*np.exp(-om*u))[k:]; s.xs=pl
        s.P=P; s.ph=ph; s.legs(); s.build()
    def legs(s):
        t,ph,P=s.t,s.ph,s.P; n=len(t); hx=lambda q:np.interp(q,t,P['x'],left=None); H=np.stack([P['x'],P['y'],P['z']],1); s.an={}; s.pit={}; M=len(s.T); end=s.stop
        xat=lambda q:np.where(q<t[0],P['x'][0]+(q-t[0])*s.v,np.interp(q,t,P['x']))
        s.plant={}
        for sg in(1,-1):
            p=(ph if sg>0 else ph+.5); a=np.zeros((n,3)); pt=np.zeros(n)
            I=[i for i in range(-6,M+6) if s.side(i)==sg]; tl=lambda i,c=0.:float(s.inv(i*.5+(0 if s.first>0 else .5)+c)); w=.115
            def pl(i): x=float(xat(tl(i)))+fx(0.)-.02; return x
            fkf=lambda q,pp:np.stack([xat(q)+fx(pp),np.full_like(pp,sg*w)+sg*.05*np.sin(np.pi*np.clip((pp%1-STC)/(1-STC),0,1)),np.interp(q,t,P['z'])-L1*np.cos(TH(pp))-L2*np.cos(SH(pp))],-1)
            for i,j in zip(I,I[1:]):
                last=end is not None and i==end; other=end is not None and j==end+1
                if end is not None and i>end+1: break
                a0,a1,a2=tl(i),tl(i,STC),tl(j)
                if last or(end is not None and i==end+1): a1=a2=1e9
                x0=pl(i); 
                if end is not None and i==end+1: x0=s.xs+.10; a0=s.Tn
                m=(t>=a0)&(t<a1); pp=p[m]%1; pit=D(54)*ss((pp-.13)/(STC-.13))**1.25 if a1<1e8 else 0*pp
                if last: x0=s.xs
                a[m]=lay(np.full(m.sum(),x0),np.full(m.sum(),sg*(w if a1<1e8 else .16 if not last else w)),pit); pt[m]=pit
                if a1>1e8: continue
                x1=pl(j); y1=sg*w
                if other: a2=s.Tn; x1=s.xs+.10; y1=sg*.16
                m=(t>=a1)&(t<a2); 
                if not m.any(): continue
                q=t[m]; u=(q-a1)/(a2-a1); pp=STC+(1-STC)*u; A0=lay(np.array([x0]),np.array([sg*w]),np.array([D(54)]))[0]
                if other: pp=STC+(1-STC)*np.clip(u,0,1); A1=lay(np.array([x1]),np.array([y1]),np.array([0.]))[0]
                else: pp=p[m]%1; A1=lay(np.array([x1]),np.array([y1]),np.array([D(-9)]))[0]
                f=fkf(q,pp); e0=A0-fkf(np.array([a1]),np.array([STC]))[0]; e1=A1-fkf(np.array([a2]),np.array([.99999]))[0]; qk=lambda z:1-ss(z); an=f+e0*qk(u/.62)[:,None]+e1*ss((u-.38)/.62)[:,None]
                fp=FT(pp); f0=D(54)-FT(np.array([STC]))[0]; f1=(D(-9) if not other else 0.)-FT(np.array([.99999]))[0]; pi=fp+f0*qk(u/.4)+f1*ss((u-.5)/.5)
                lo_=.050+.285*np.maximum(0,np.sin(pi))+.096*np.cos(pi)-.03*(np.exp(-u/.05)+np.exp(-(1-u)/.05)); q_=an[:,2]-lo_; an[:,2]=lo_+.5*(q_+np.sqrt(q_*q_+.0012*np.clip(np.minimum(u,1-u)/.1,0,1))); a[m]=an; pt[m]=pi
                if not other:                                                                                                         # the heel hits first, then the sole slaps down
                    mm=(t>=a2)&(t<a2+.05); 
            s.an[sg]=a; s.pit[sg]=pt
    def inv(s,y):
        if not hasattr(s,'_i'):
            q=np.linspace(s.T[0]-3,s.T[-1]+3,12000); v=s.phi(np.clip(q,s.T[0]-2.3,s.T[-1]+2.3)); s._i=(v,q); s.Tn=s.T[s.stop+1] if s.stop is not None and s.stop+1<len(s.T) else 1e9
        return np.interp(y,*s._i)
    def build(s):
        P=s.P; n=len(s.t); c,sn=np.cos,np.sin; Vv=lambda x,y,z:np.stack(np.broadcast_arrays(x,y,z),-1).astype(float); nzv=lambda v:v/np.linalg.norm(v,axis=-1,keepdims=True)
        up=lambda p,r:Vv(sn(p)*c(r),sn(-r),c(p)*c(r)); dn=lambda p,q,sg:Vv(sn(p)*c(q),sg*sn(q),-c(p)*c(q)); lat=lambda y,r:Vv(sn(-y)*c(r)*-1*-1,c(y)*c(r),sn(r))
        J_={}; H=Vv(P['x'],P['y'],P['z']); lp=lat(P['pyaw'],P['proll']); d0,d1,d2=up(P['p0'],P['r0']),up(P['p1'],P['r1']),up(P['p2'],P['r2']); L=LEN['t']
        pel=H+d0*.10; wa=pel+d0*L[0]; ch=wa+d1*L[1]; nk=ch+d2*L[2]; sl=lat(P['syaw'],-P['r2']*.9); l=nzv(sl-d2*(sl*d2).sum(-1,keepdims=True)); f=np.cross(l,d2)
        # the head: held still against all of that
        nd=up(P['np'],P['nr']); hx=nk+nd*L[3]; from scipy.ndimage import gaussian_filter1d as gf; sm=hx.copy(); k=int(np.searchsorted(s.t,s.ts)); w=ss((s.ts-.02-s.t)/.25)[:,None]
        off=hx-H; st=H.copy(); st[:,2]=gf(H[:,2],44,mode='nearest'); st[:,1]=gf(H[:,1],44,mode='nearest'); still=st+gf(off,30,axis=0,mode='nearest'); hx=hx*(1-s.HOLD*w)+still*s.HOLD*w; nd=nzv(hx-nk); hd=nk+nd*L[3]
        s.J=dict(pel=pel,waist=wa,chest=ch,neck=nk,head=hd,f_pel=np.cross(lp,d0),f_waist=np.cross(nzv(lp*.5+l*.5),d1),f_chest=f,f_neck=np.cross(nzv(l*.6+Vv(0*P['x'],1,0)*.4),nd)); s.nd=nd; s.hip=H; s.lp=lp
        shp={1:nk-d2*.12+l*.30+f*.02,-1:nk-d2*.10+l*-.30+f*.04}; s.arm={}
        for sg,m in((1,'L'),(-1,'R')):
            e=[dn(P[m+'%dp'%i],P[m+'%dq'%i],sg) for i in(1,2,3)]
            if 'ayaw' in P: ca,sa=np.cos(P['ayaw']),np.sin(P['ayaw']); e=[np.stack([ca*q[:,0]-sa*q[:,1],sa*q[:,0]+ca*q[:,1],q[:,2]],-1) for q in e]
            cu,tw=P[m+'c'],P[m+'t']
            if sg<0 and s.grab is not None:                                                                                           # Bellhop lifts his hand to his hat.  this one lifts its hand to your face
                t0,lens=s.grab; u=s.t-t0; k=ss(u/1.55)[:,None]; La=LEN['ar']; sh=shp[-1]; w0=sh+e[0]*La[0]+e[1]*La[1]; w1=np.array([lens[0]-.74,lens[1]-.66,lens[2]-.02]); w2=np.array([lens[0]-.21,lens[1]-.03,lens[2]-.20]); arc=np.sin(np.pi*k); kk=ss((u-1.72)/.62)[:,None]; w1=w1*(1-kk)+w2*kk
                w=w0*(1-k)+w1*k+arc*np.array([.05,-.16,-.10])+k*np.stack([.0*u,.012*np.sin(u*3.1),.016*np.sin(u*4.3+1)],-1); dv=w-sh; dl=np.linalg.norm(dv,axis=1,keepdims=True); ud=dv/dl; x=(La[0]**2-La[1]**2+dl**2)/(2*dl); hh=np.sqrt(np.maximum(1e-6,La[0]**2-x*x)); po=np.array([-.25,-1.,-.35]); po=nzv(po-ud*(ud@po)[:,None]); el=sh+ud*x+po*hh
                on=ss(u/.35)[:,None]; f1=nzv(e[0]*(1-on)+nzv(el-sh)*on); f2=nzv(e[1]*(1-on)+nzv(w-el)*on); kh=ss((u-.25)/1.35)[:,None]; hd_=nzv(np.array([.30,.10,.95])*(1-kk)+np.array([.10,.10,.99])*kk); f3=nzv(e[2]*(1-kh)+hd_*kh); e=[f1,f2,f3]; k=k[:,0]; cl=ss((u-2.02)/.34); cu=cu*(1-k)+D(4)*k*(1-cl)+D(40)*cl; tw=tw*(1-k)+D(96)*k
            s.arm[sg]=(shp[sg],e,cu,tw)
    def state(s,t,look=None):
        """everything at one moment, in its own space: x forward, y left, z up"""
        i=(t-s.t[0])*240; i=np.clip(i,0,len(s.t)-1.001); a=int(i); w=i-a; g=lambda A:A[a]*(1-w)+A[a+1]*w; S={k:g(v) for k,v in s.J.items()}
        for k in('f_pel','f_waist','f_chest','f_neck'): S[k]=nz(S[k])
        g_=nz((look-S['head']) if look is not None else V(1,0,-.1)); tl=nz(S['head']-S['neck']); 
        if g_[0]<.25: g_=nz(V(.35,g_[1],g_[2]))
        hu=nz(tl*.55+U*.45); lean=g(s.P['nr']); hu=nz(rot(g_,-lean*.25*-1)@hu); S['headup']=nz(hu-g_*(hu@g_)); S['face']=g_; H=g(s.hip); lp=nz(g(s.lp))
        for sg,n in((1,'l'),(-1,'r')):
            hp=H+lp*sg*HW; ak=g(s.an[sg]); pit=g(s.pit[sg]); dv=ak-hp; dl=np.linalg.norm(dv); q=.955*LEG
            if dl>q: ak=hp+dv/dl*(q+.040*LEG*(1-np.exp(-(dl-q)/(.040*LEG))))
            kn,ak=ik(hp,ak,L1,L2,V(1,sg*.16,0)); fd=nz(V(np.cos(pit),sg*.10,-np.sin(pit)-.20*np.cos(pit))); ax=nz(np.cross(kn-hp,ak-kn)) if np.linalg.norm(np.cross(nz(kn-hp),nz(ak-kn)))>.02 else V(0,1,0)
            ax=ax if ax[1]>0 else -ax; f1=np.cross(ax,nz(kn-hp)); f1=f1 if f1[0]>0 or abs((kn-hp)[2])<.3 else -f1; f1=-np.cross(nz(kn-hp),ax); f2=-np.cross(nz(ak-kn),ax); S['l'+n]=[hp,kn,ak,ak+fd*L3]; d1_,d2_=nz(kn-hp),nz(ak-kn); f1=mr(V(0,0,-1),d1_)@V(1,0,0); f2=mr(d1_,d2_)@f1; S['ln'+n]=[f1,f2,nz(np.cross(fd,V(0,1,0)))]
            sh,e,cu,tw=s.arm[sg]; sh=g(sh); e1,e2,e3=[nz(g(x)) for x in e]; cu=g(cu); tw=g(tw); L=LEN['a'+n]; rd=nz(chain_loc(sg)); R1=mr(rd,e1); R2=mr(R1@rd,e2)@R1; R3=mr(R2@rd,e3)@R2; pn0=PALM[sg]; fr=V(1,0,0); T1=rot(e1,tw*sg*.28); T2=rot(e2,tw*sg*.62); T3=rot(e3,tw*sg)
            n1=T1@(R1@fr); n2=T2@(R2@fr); pn=T3@(R3@pn0); bx=np.cross(e3,pn); p=[sh,sh+e1*L[0]]; p.append(p[1]+e2*L[1]); p.append(p[2]+e3*L[2]); e4=rot(bx,cu*.7)@e3; e5=rot(bx,cu*1.7)@e3; p.append(p[3]+e4*L[3]); p.append(p[4]+e5*L[4]); S['a'+n]=p; S['an'+n]=[n1,n2,pn,rot(bx,cu*.7)@pn,rot(bx,cu*1.7)@pn]
        return S
def mr(a,b):                                                                                                                          # the shortest turn that takes a to b, so nothing ever flips or wrings
    v=np.cross(a,b); c=a@b; K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c+1e-9)
R2L=np.array([[0,-1,0],[1,0,0],[0,0,1.]])                                                                                              # sculpt space (faces -y, left is +x) to its own space (faces +x, left is +y)
chain_loc=lambda sg:R2L@(J['al' if sg>0 else 'ar'][1]-J['al' if sg>0 else 'ar'][0]); PALM={1:R2L@J['aln'],-1:R2L@J['arn']}
def world(S,origin,ang):                                                                                                              # put it in the room
    c,s_=np.cos(ang),np.sin(ang); M=np.array([[c,-s_,0],[s_,c,0],[0,0,1.]]); O=V(*origin,0); isdir=lambda k:k.startswith('f_') or k in('headup','face') or k[:2] in('an','ln'); o={}
    for k,v in S.items(): f=(lambda x:M@x) if isdir(k) else (lambda x:M@x+O); o[k]=[f(x) for x in v] if isinstance(v,list) else f(v)
    return o
def bones(S):                                                                                                                         # what each bone does to the sculpt: turn and move
    p,q=frames(S); R=np.einsum('nij,nkj->nik',q,Q0); return R,p-np.einsum('nij,nj->ni',R,P0)
if __name__=='__main__':
    print('stride %.2f m, speed %.2f m/s at .40 s steps'%(SPD,SPD/.81)); T=np.arange(-2,18)*.405; r=Run(T,0,5.); q=[r.state(t) for t in np.arange(1,4,1/60)]; A=np.array([[*s['pel'],*s['head'],*s['ar'][5],*s['al'][5],*s['ll'][1],*s['lr'][1],*s['ll'][2],*s['ll'][3]] for s in q]).reshape(len(q),-1,3); rel=A-A[:,:1]*[1,0,0]; ac=np.linalg.norm(np.diff(rel,2,axis=0)*3600,axis=2)
    for n,i in zip(('hips','head','R hand','L hand','L knee','R knee','L ankle','L toe'),range(8)): print('%-8s height %.2f..%.2f  side %.2f..%.2f  ahead %.2f..%.2f  accel usual %.0f worst %.0f'%(n,A[:,i,2].min(),A[:,i,2].max(),A[:,i,1].min(),A[:,i,1].max(),(A[:,i,0]-A[:,0,0]).min(),(A[:,i,0]-A[:,0,0]).max(),np.median(ac[:,i]),ac[:,i].max()))
