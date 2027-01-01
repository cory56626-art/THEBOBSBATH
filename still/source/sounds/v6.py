import sys; sys.path.insert(0,'.'); from sl import *
from v5 import dist,rms1,crest,finish,STY
D='../sl/snd/'
def smooth(e,s): n=max(1,int(s*SR)); k=np.hanning(n); k/=k.sum(); return __import__('scipy.signal',fromlist=['x']).fftconvolve(e,k,'same')
def level(x,t=.09,floor=.10):
    # the same loudness all the way through: nothing of the take dies away
    e=np.sqrt(np.maximum(smooth(x*x,t),1e-12)); m=np.percentile(e,80); return x/np.maximum(e,m*floor)*.2
def sustain(T,long,xf=.34,jump=None):
    # T: (id, from, to, speed, dB).  one after the other, each already screaming before the last one stops
    o=np.zeros(int((long+14)*SR)); at=0.; n=0
    while at<long:
        i,a,b,v,g=T[n%len(T)]; v=v*(1+.018*np.sin(n*2.3)); x=level(speed(cut(i,a,b),v)); L=len(x)/SR; f=min(xf,L*.4); k=int(f*SR); w=np.ones(len(x)); r=np.sin(np.linspace(0,np.pi/2,k))
        if n: w[:k]=r
        else: w[:int(.02*SR)]=np.linspace(0,1,int(.02*SR))
        w[-k:]=r[::-1]; s=int(at*SR); o[s:s+len(x)]+=x*w*10**(g/20); at+=L-f; n+=1
    return o[:int(long*SR)]
def wob(x,deep,rate,seed):
    # the throat shakes: pitch wanders a little, never the same way twice
    r=np.random.default_rng(seed); n=len(x); m=int(n/SR*rate)+4; c=np.interp(np.arange(n),np.linspace(0,n,m),r.uniform(-1,1,m)); c=smooth(c,1.2/rate); p=np.cumsum(1+deep*c); p=p/p[-1]*(n-2) if p[-1]>n-2 else p; return np.interp(p,np.arange(n),x)
def rough(x,f,a,seed=1):
    # torn: the vocal folds catch on each other
    r=np.random.default_rng(seed); n=len(x); ph=np.cumsum(f*(1+.25*smooth(r.standard_normal(n),.02)*12))/SR; return x*(1-a*.5*(1+np.sin(2*np.pi*ph)))
L=13.
G1,G2,M1,M2='9116455626','9116455632','9116453694','9116453898'
def s7():
    # one man, tuned to one note, and himself a bit lower under it
    a=sustain([(G2,.75,5.0,.60,0),(G1,.60,3.2,.90,0),(M1,.55,2.2,.66,0),(G2,1.2,4.9,.58,0),(M2,.35,2.35,.52,0)],L)
    b=sustain([(G1,.60,3.2,.66,0),(G2,1.0,4.9,.44,0),(M1,.55,2.2,.49,0)],L)
    x=wob(a,.05,5,1)+.55*wob(b,.06,4,2); x=x+.30*wob(sustain([(M2,.35,2.35,.80,0),('9113985971',.03,1.3,1.,0),(M1,.55,2.2,.95,0)],L,.3),.05,6,9); x=rough(eq(x,-9,0,0),62,.35); return eq(dist(x*1.6,.6),-7,2,8)
def s8():
    # everybody he is made of, out of one mouth
    U=[('9118843100',.95,3.95),('9118842914',.60,3.45),('9118843509',.30,2.70),('9118843196',.35,2.65),('9118842946',.65,2.80)]
    a=sustain([(i,p,q,.66,0) for i,p,q in U],L,.45); b=sustain([(i,p,q,.47,0) for i,p,q in U[2:]+U[:2]],L,.5); c=sustain([(G1,.60,3.2,.80,0),(G2,.9,4.9,.54,0)],L)
    x=wob(a,.04,4,3)+.7*wob(b,.05,3,4)+.8*wob(c,.05,5,5); x=rough(eq(x,-9,0,0),48,.25,2); return eq(dist(x*1.3,.55),-6,1,8)
def s9():
    # a throat with something metal in it
    a=sustain([(G2,.75,5.0,.66,0),(M1,.55,2.2,.72,0),(M2,.35,2.35,.57,0),(G1,.60,3.2,.99,0)],L)
    b=sustain([('9114198762',1.0,6.0,1.25,0)],L,.5); c=sustain([('9118841731',1.5,16.,.55,0)],L,.5)
    x=wob(a,.06,6,6)+.6*wob(b,.05,4,7)+.45*wob(c,.05,3,8); x=rough(eq(x,-9,0,0),75,.4,3); return eq(dist(x*1.5,.6),-6,2,6)
if __name__=='__main__':
    o=[]
    for k,f in (('scream_7',s7),('scream_8',s8),('scream_9',s9)):
        x=f()
        # it opens: a rip, and there it is
        n=int(.10*SR); x[:n]*=np.linspace(0,1,n)**.6; x[-int(.5*SR):]*=np.linspace(1,0,int(.5*SR))
        x=finish(room(x/np.abs(x).max(),.5,-17),.9); save(D+k+'.wav',x); o+=[x,np.zeros(SR//2)]
        e=np.sqrt(smooth(x*x,.05)); q=e[int(.3*SR):int((L-.7)*SR)]; print(k,'%.1fs crest %.1f, quietest moment %.1f dB under the usual | %s'%(len(x)/SR,crest(x),20*np.log10(q.min()/np.median(q)),spec(x)))
