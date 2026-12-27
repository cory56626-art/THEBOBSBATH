# side pass, chase from the front, then Bellhop's trick: full sprint down the hall, dead stop in your face
from out import *
RUN_T=np.array([0.026,0.45,0.838,1.274,1.726,2.086,2.478,2.83,3.218,3.626,4.042,4.454,4.81,5.25,5.706,6.09,6.478,6.89,7.322,7.698]); RUN_L=8.102; FPS=60
def times(off,end): t=np.concatenate([RUN_T+RUN_L*k for k in range(-1,3)])+off; return t[(t>-1.7)&(t<end+1.7)]
def hand(t,a,seed): return a*np.array([noise(np.array(t),seed+i,.55)*(.8,1.,.7)[i] for i in range(3)],float)
def hit(t,T,k,near):                                                                       # the floor shakes with every step
    s=0.
    for c in T:
        a=t-c
        if 0<=a<.4: s+=np.exp(-a/.075)*np.sin(2*np.pi*9*a)*near(c)
    return k*s
class Side:
    name='side'; room='C'; dur=1.68; ex=1.9; scream=False; tc=None
    def __init__(s): s.T=times(0.,s.dur); s.r=Run(s.T,-.2,s.dur+.2,v=6.0,seed=3,first=1); s.o=(-5.45,4.85); s.ang=0.
    def eye(s,t): return V(.10,1.62,1.10)+hand(t,.012,21)
    def cam(s,t): x=s.o[0]+6.0*t; q=V(2.5-np.log1p(np.exp((2.5-(x*.92+.40))*2.2))/2.2,4.85,1.36)+hand(t,.02,22)+V(0,0,1)*hit(t,s.T,.045,lambda c:1.); return s.eye(t),q,0.,56
class Front:
    name='front'; room='D'; dur=3.65; ex=1.75; scream=False; tc=None
    def __init__(s): s.T=times(-2.05,s.dur); s.r=Run(s.T,-.2,s.dur+.2,v=6.0,seed=5,first=1); s.o=(.0,16.6); s.ang=-np.pi/2
    def eye(s,t): y=s.o[1]-6.0*t; return V(.26+.05*np.sin(t*2.1),y-4.05+.35*np.sin(t*1.5+.4),1.18)+hand(t,.015,24)
    def cam(s,t): e=s.eye(t); y=s.o[1]-6.0*t; return e,V(.02,y,1.36)+hand(t,.02,25)+V(0,0,1)*hit(t,s.T,.045,lambda c:1.),.015*np.sin(t*1.7),58
class Stop:
    name='stop'; room='D'; ex=1.75; scream=True; gap=1.42
    def __init__(s):
        s.T=times(-1.69,9.); s.T=s.T[:np.searchsorted(s.T,2.6)+2]; k=len(s.T)-2; s.tc=s.T[k]; s.dur=s.tc+3.62; s.o=(.0,14.6); s.ang=-np.pi/2; A=dict(stop=k,v=6.0,seed=8,first=1); s.r=Run(s.T,-.2,s.dur+.2,**A); s.ye=s.o[1]-s.r.xs-s.gap; s.r=Run(s.T,-.2,s.dur+.2,grab=(s.tc+1.22,(s.gap+s.r.xs+.16,.10,1.60)),**A)
    def eye(s,t): return V(.10,s.ye-.16*ss((t-s.tc+.25)/.5),1.52)+hand(t,.012,27)
    def cam(s,t):
        x,z=np.interp(t,s.r.t,s.r.P['x']),0; y=s.o[1]-x; e=s.eye(t); d=e[1]*-1+y; far=ss((d-2.2)/6); up=ss((t-s.tc-.10)/.75); q=V(.0,y,1.30+.35*(1-far)); q=q*(1-up)+V(-.06,y,2.12)*up; near=lambda c:np.clip(4/max(1.4,s.o[1]-6*c-s.ye),.15,1.6); return e,q+hand(t,.012,28)+V(.25,0,1)*hit(t,s.T,.05,near)*(d/4 if d<4 else 1),0.,60
SH=dict(side=Side,front=Front,stop=Stop); ORD=['side','front','stop']
def frame(s,t,asp,name):
    e,q,ro,fo=s.cam(t); c,sn=np.cos(-s.ang),np.sin(-s.ang); d=e-V(*s.o,0); look=V(c*d[0]-sn*d[1],sn*d[0]+c*d[1],e[2]); return frame_json(world(s.r.state(t,look=look),s.o,s.ang),s.room,e,q,ro,fo,asp,name,ex=s.ex)
if __name__=='__main__':
    import sys; fps=float(sys.argv[1]); asp=float(sys.argv[2]); pre=sys.argv[3]
    for n in(sys.argv[4].split(',') if len(sys.argv)>4 else ORD): s=SH[n](); N=int(round(s.dur*fps)); json.dump([frame(s,i/fps,asp,'%s%04d.jpg'%(n,i)) for i in range(N)],open(f'web/{pre}_{n}.json','w')); print(n,N,'frames',round(s.dur,3),'s','stop at %.2f'%s.tc if s.tc else '')
