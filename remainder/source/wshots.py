# the walk: past you, down the hall at you, then it crosses the hall, stops, and looks
from walk5 import *; from out import *; from shots5 import hand,hit
WT=np.array([.092,1.012,2.182,3.087,4.387,5.207,6.462,7.362]); WL=8.558; FPS=60
def wtimes(off,end): t=np.concatenate([WT+WL*k for k in range(-1,3)])+off; return t[(t>-3.4)&(t<end+3.)]
class WSide:
    name='wside'; room='C'; dur=5.6; ex=1.9; tc=None; off=0.
    def __init__(s): s.T=wtimes(s.off,s.dur); s.r=Walk(s.T,-.2,s.dur+.2,seed=3,first=-1); s.ang=0.; x0=np.interp(0,s.r.t,s.r.P['x']); s.o=(-4.3-x0,4.55)
    def px(s,t): return s.o[0]+np.interp(t,s.r.t,s.r.P['x'])
    def eye(s,t): return V(.35,1.55,1.18)+hand(t,.010,21)
    def cam(s,t): x=s.px(t); return s.eye(t),V(x*.86+.12,4.55,1.47)+hand(t,.018,22)+V(0,0,1)*hit(t,s.T,.030,lambda c:1.),0.,63
class WFront:
    name='wfront'; room='D'; dur=6.35; ex=1.75; tc=None; off=-2.90
    def __init__(s): s.T=wtimes(s.off,s.dur); s.r=Walk(s.T,-.2,s.dur+.2,seed=5,first=1); s.ang=-np.pi/2; x1=np.interp(s.dur,s.r.t,s.r.P['x']); s.ye=-1.4; s.o=(.02,s.ye+1.55+x1)
    def py(s,t): return s.o[1]-np.interp(t,s.r.t,s.r.P['x'])
    def eye(s,t): return V(.24,s.ye-.25*ss((t-3.5)/2.6),1.42)+hand(t,.012,24)
    def cam(s,t): y=s.py(t); e=s.eye(t); d=y-e[1]; n=ss((4.6-d)/3.4); return e,V(.0,y,1.55+.55*n)+hand(t,.016,25)+V(0,0,1)*hit(t,s.T,.035,lambda c:1.)*min(1.,d/4),.0,58
class WCross:
    name='wcross'; room='D'; ex=1.75; off=-.35
    def __init__(s):
        s.T=wtimes(s.off,12.); s.T=s.T[:np.searchsorted(s.T,3.3)+2]; k=len(s.T)-2; s.tc=s.T[k]; s.dur=s.tc+4.5; s.r=Walk(s.T,-.2,s.dur+.2,stop=k,turn=(1.25,),seed=8,first=1); s.ang=0.; s.o=(.02-s.r.xs,-8.0)
    def eye(s,t): return V(.30,-4.35,1.45)+hand(t,.012,27)
    def cam(s,t): return s.eye(t),V(-.10,-8.,1.60)+hand(t,.018,28)+V(0,0,1)*hit(t,s.T,.030,lambda c:1.),0.,54
    def lookat(s,t,e): return ss((t-s.tc-1.25)/1.1)
WS=dict(wside=WSide,wfront=WFront,wcross=WCross); WORD=['wside','wfront','wcross']
def wframe(s,t,asp,name):
    e,q,ro,fo=s.cam(t); c,sn=np.cos(-s.ang),np.sin(-s.ang); d=e-V(*s.o,0); look=V(c*d[0]-sn*d[1],sn*d[0]+c*d[1],e[2]); x=np.interp(t,s.r.t,s.r.P['x'])
    if hasattr(s,'lookat'): k=s.lookat(t,e); ah=V(x+6,.0,1.5); hd=s.r.state(t)['head']; a=nz(ah-hd); b=nz(look-hd); w=np.arccos(np.clip(a@b,-1,1)); look=hd+5*(np.sin((1-k)*w)*a+np.sin(k*w)*b)/max(1e-6,np.sin(w))
    F=frame_json(world(s.r.state(t,look=look),s.o,s.ang),s.room,e,q,ro,fo,asp,name,ex=s.ex); F['dk']=dict(wside=.8,wfront=.7,wcross=.42)[s.name]; return F
if __name__=='__main__':
    import sys; fps=float(sys.argv[1]); pre=sys.argv[2]
    for n in WORD: s=WS[n](); N=int(round(s.dur*fps)); json.dump([wframe(s,i/fps,16/9,'%s%04d.jpg'%(n,i)) for i in range(N)],open(f'web/{pre}_{n}.json','w')); print(n,N,'frames',round(s.dur,2),'s')
