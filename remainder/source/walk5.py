# Remainder walking: the same heavy body, upright, head bent under the ceiling, long arms swinging late like ropes with weights on them
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
from gait5 import *; import gait5 as G5
Zw=np.load(HERE+'data/walk.npz'); g_=np.arange(240)/240.
wv=lambda k:(lambda x:np.stack([np.ones_like(x)]+[f(h*x) for h in range(1,6) for f in(np.cos,np.sin)],-1)@Zw[k])(PI2*g_)
AW={k:wv(k) for k in('th','sh','ft')}; WST=.60
WTH=lambda p:per((AW['th']-AW['th'].mean())*1.42+AW['th'].mean()-D(7.5),p); WSH=lambda p:per((AW['sh']-AW['sh'].mean())*1.0+AW['sh'].mean()+D(9),p); WFT=lambda p:np.pi/2-per(AW['ft'],p); wx=lambda p:L1*np.sin(WTH(p))+L2*np.sin(WSH(p))
c_=np.linspace(.03,.50,40); WSPD=-np.polyfit(c_,wx(c_),1)[0]                                  # metres per two steps
class Walk(Run):
    def __init__(s,T,t0,t1,stop=None,seed=1,first=1,HZ=240,stride=None,turn=None):
        s.T=np.array(T,float); s.t=np.arange(t0,t1+1e-6,1/HZ); t=s.t; T_=s.T; med=np.median(np.diff(T_)); e=np.r_[T_[0]-med*np.arange(6,0,-1),T_,T_[-1]+med*np.arange(1,7)]; i0=np.arange(len(e))-6; s.grab=None
        s.phi=CubicSpline(e,i0*.5+(0 if first>0 else .5)); s.first=first; s.side=lambda i:first*(1 if i%2==0 else -1); s.SL=stride or WSPD; ph=s.phi(t); s.stop=stop; ts=s.T[stop] if stop is not None else 1e9; s.ts=ts; k=int((t<=ts).sum())-1; N=lambda q,f=.32:noise(t,seed*100+q,f); s.v=s.SL/(2*med); P={}
        c=lambda d:np.cos(PI2*(ph-d)); j=lambda d,w=9:two(ph,d,w)
        P['x']=s.SL*ph+.018*np.sin(2*PI2*(ph-.10)); P['y']=.062*c(.31)+.012*N(1); P['z']=1.470+.034*np.cos(2*PI2*(ph-.31))-.030*j(.085,10)                     # sinks onto each foot, then climbs over it
        P['pyaw']=-D(8)*c(.02); P['proll']=D(5)*c(.29); P['p0']=D(4+1.0*N(2)+1.8*j(.12)); P['p1']=D(9+1.4*N(3)+2.8*j(.16)); P['p2']=D(21+1.6*N(4)+3.6*j(.20))
        P['r0']=-D(2.4)*c(.35); P['r1']=-D(4.2)*c(.41)+D(1.0)*N(5); P['r2']=-D(5.4)*c(.47)+D(1.4)*N(6)+D(3); P['syaw']=D(10)*c(.05)+D(2)*N(7); P['np']=D(27+2.4*N(8)); P['nr']=D(45+3*N(9,.2))
        P['R1p']=D(6)+D(13)*c(.075)-D(1.6)*j(.24); P['R1q']=D(10)+D(2.5)*c(.45)+D(1)*N(10); P['R2p']=D(15)+D(17)*c(.155)-D(2.6)*j(.29); P['R2q']=D(3)+D(3)*c(.52); P['R3p']=D(11)+D(20)*c(.235)-D(5)*j(.34); P['R3q']=D(1)+D(4)*c(.6); P['Rc']=D(16)+D(7)*c(.31)+D(4)*N(11); P['Rt']=D(14)+D(6)*N(12)
        P['L1p']=D(3)-D(12)*c(.085)-D(1.6)*j(.24); P['L1q']=D(13.5)-D(2.5)*c(.45)+D(1)*N(13); P['L2p']=D(13)-D(16)*c(.165)-D(2.6)*j(.29); P['L2q']=D(5)-D(2)*c(.52); P['L3p']=D(9)-D(19)*c(.245)-D(5)*j(.34); P['L3q']=D(1)-D(4)*c(.6); P['Lc']=D(18)-D(7)*c(.32)+D(4)*N(14); P['Lt']=D(12)+D(6)*N(15)
        s.shape(P,ph,N)
        if stop is not None:
            u=np.clip(t-ts,0,None); h=1/HZ; br=np.sin(PI2*u*.21)*ss(u/1.5); st=dict(y=.0,z=1.492,pyaw=0,proll=D(1.5),p0=D(2),p1=D(6),p2=D(18),r0=D(0),r1=D(-1.5),r2=D(5),syaw=D(0),np=D(25),nr=D(46),R1p=D(5),R1q=D(10),R2p=D(9),R2q=D(3),R3p=D(5),R3q=D(1),Rc=D(14),Rt=D(12),L1p=D(2),L1q=D(12),L2p=D(9),L2q=D(3),L3p=D(6),L3q=D(1),Lc=D(16),Lt=D(12))
            for q,x1 in st.items():
                arm=q[0] in 'RL' and q[1] in '123ct'; om,ze=(3.3,.20) if arm and q[2:]=='p' else (3.8,.4) if arm else (4.2,.72); x=P[q]; x0=x[k]; v0=(x[k]-x[k-1])/h; wd=om*np.sqrt(1-ze*ze); A=x0-x1; B_=(v0+ze*om*A)/wd; x[k:]=(x1+np.exp(-ze*om*u)*(A*np.cos(wd*u)+B_*np.sin(wd*u)))[k:]
            
            if turn:                                                                                                                 # it noticed you: neck first, then the shoulders come round, then the hips
                sd=turn[1] if len(turn)>1 else 1; kk=lambda a,b:ss((u-turn[0]-a)/b);                       # sd: 1 you are on its left, -1 on its right
                P['nr']=P['nr']+(D(-16)*sd-P['nr'])*kk(0.,1.2); P['np']=P['np']+D(15)*kk(0.,1.2); P['syaw']=P['syaw']+sd*D(84)*kk(.45,1.5); P['pyaw']=P['pyaw']+sd*D(20)*kk(.8,1.5); P['ayaw']=sd*D(80)*kk(.45,1.55); P['r2']=P['r2']-D(15 if sd>0 else -5)*kk(.45,1.5); P['r1']=P['r1']-D(6 if sd>0 else -9)*kk(.45,1.5); P['p2']=P['p2']-D(9)*kk(.45,1.5)
                sw=sd*D(9)*np.exp(-np.clip(u-turn[0]-1.6,0,None)*.75)*np.sin(PI2*.52*np.clip(u-turn[0]-1.25,0,None))*kk(1.0,.7); P['R1p']=P['R1p']+sw; P['R2p']=P['R2p']+sw*1.5; P['L1p']=P['L1p']-sw; P['L2p']=P['L2p']-sw*1.5          # the arms swing round after it
            P['p1']=P['p1']+D(1.1)*br; P['p2']=P['p2']+D(1.6)*br; v0=(P['x'][k]-P['x'][k-1])/h; pl=P['x'][k]+wx(0.)-.02; Dd=pl-P['x'][k]; om=v0/Dd; P['x'][k:]=(pl-Dd*np.exp(-om*u))[k:]; s.xs=pl
        s.P=P; s.ph=ph; s.legs(); s.build()
    def legs(s):
        t,ph,P=s.t,s.ph,s.P; n=len(t); s.an={}; s.pit={}; M=len(s.T); end=s.stop; s.inv(0.); w=.125; HS=D(-13); TO=D(50)
        xat=lambda q:np.where(q<t[0],s.SL*s.phi(q),np.interp(q,t,P['x']))
        for sg in(1,-1):
            p=(ph if sg>0 else ph+.5); a=np.zeros((n,3)); pt=np.zeros(n); I=[i for i in range(-6,M+6) if s.side(i)==sg]; tl=lambda i,c=0.:float(s.inv(i*.5+(0 if s.first>0 else .5)+c)); pl=lambda i:float(xat(tl(i)))+wx(0.)-.02
            fk=lambda q,pp:np.stack([xat(q)+wx(pp),sg*w+sg*.045*np.sin(np.pi*np.clip((pp-WST)/(1-WST),0,1)),np.interp(q,t,P['z'])-L1*np.cos(WTH(pp))-L2*np.cos(WSH(pp))],-1)
            for i,j in zip(I,I[1:]):
                last=end is not None and i==end; fin=end is not None and i==end+1; other=end is not None and j==end+1
                if end is not None and i>end+1: break
                a0,a1,a2=tl(i),tl(i,WST),tl(j); x0=pl(i); yy=sg*w
                if last or fin: a1=a2=1e9
                if last: x0=s.xs
                if fin: x0=s.xs+.05; a0=s.Tn; yy=sg*.15
                m=(t>=a0)&(t<a1); pp=p[m]%1; pit=TO*ss((pp-.36)/(WST-.36))**1.35 if a1<1e8 else 0*pp; el=t[m]-a0; a[m]=lay(np.full(m.sum(),x0),np.full(m.sum(),yy),pit); hs=(HS if not fin else D(-3))*(1-ss(el/.16)); pt[m]=pit+hs; a[m,2]+=.075*np.sin(-hs)
                if a1>1e8: continue
                x1=pl(j); y1=sg*w
                if last: pass
                if end is not None and j==end: x1=s.xs
                if other: a2=s.Tn; x1=s.xs+.05; y1=sg*.15
                m=(t>=a1)&(t<a2)
                if not m.any(): continue
                q=t[m]; u=(q-a1)/(a2-a1); pp=WST+(1-WST)*u if other else np.clip(p[m]%1,WST,.9999); hs=HS if not other else D(-3); A0=lay(np.array([x0]),np.array([sg*w]),np.array([TO]))[0]; A1=lay(np.array([x1]),np.array([y1]),np.array([0.]))[0]+np.array([0,0,.075*np.sin(-hs)])
                f=fk(q,pp); e0=A0-fk(np.array([a1]),np.array([WST]))[0]; e1=A1-fk(np.array([a2]),np.array([.9999]))[0]; qk=lambda z:1-ss(z); an=f+e0*qk(u/.65)[:,None]+e1*ss((u-.35)/.65)[:,None]; fp=WFT(pp); f0=TO-WFT(np.array([WST]))[0]; f1=hs-WFT(np.array([.9999]))[0]; pi=fp+f0*qk(u/.45)+f1*ss((u-.45)/.55)
                lo_=.052+.285*np.maximum(0,np.sin(pi))+.096*np.cos(pi)-.03*(np.exp(-u/.05)+np.exp(-(1-u)/.05)); q_=an[:,2]-lo_; an[:,2]=lo_+.5*(q_+np.sqrt(q_*q_+.0012*np.clip(np.minimum(u,1-u)/.1,0,1))); a[m]=an; pt[m]=pi
            s.an[sg]=a; s.pit[sg]=pt
if __name__=='__main__': print('stride %.2f m'%WSPD,'lands ahead %.2f'%wx(0.),'leaves %.2f'%wx(WST))
