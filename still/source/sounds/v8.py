import sys; sys.path.insert(0,'.'); from sl import *
from v6 import smooth,level,wob,rough,sustain
from v7 import line,hp,air,MAN,WOM,track
from v5 import dist,crest,finish,OWN
import glob
D='../sl/snd/'; L=13.
R=load(OWN+'remainder_scream_v2_raw.wav') if glob.glob(OWN+'remainder_scream_v2_raw.wav') else load(sorted(glob.glob(OWN+'*scream*v2*.wav'))[0])
G1,G2,M1,M2='9116455626','9116455632','9116453694','9116453898'
NAT=[(M2,.30,2.35),(M1,.50,2.18),('9114397739',1.66,3.55),(G1,.60,3.0),('9113985971',.04,1.30),('9116454263',6.33,7.62)]
def longest(x,k=.25):
    e=np.sqrt(smooth(x*x,.05)); on=e>e.max()*k; best=(0,0); s=None
    for n in range(0,len(x),441):
        if on[n] and s is None: s=n
        if (not on[n] or n+441>=len(x)) and s is not None:
            if n-s>best[1]-best[0]: best=(s,n)
            s=None
    return best
def s7(say):
    # one person, and he never breathes in
    U=[NAT[3],NAT[4],(G2,1.0,4.0),NAT[1],('9113985970',.03,1.10),(G2,2.2,4.9)]; a=line(U,L,lambda s:560+60*np.sin(s*.7),xf=.22,keep=.9,say=say); a=rough(a,68,.28,6); b=line(U[2:]+U[:2],L,lambda s:395+30*np.sin(s*.7),xf=.25,keep=.9)
    a=wob(a,.03,7,1); return eq(dist(hp(a)*2.1,.5),-4,2,4)+.35*dist(hp(b,200)*2,.55)+air(a,.38)
def own(v,off=0.):
    # Remainder's own scream, held: bits out of the middle of it, one over the other
    p,q=longest(R); x=R[p:q]; n=len(x)/SR; out=np.zeros(int((L+8)*SR)); at=0; k=0; r=np.random.default_rng(3+int(off*10))
    while at<L:
        g=min(1.5,n*.7); a=r.uniform(0,max(.01,n-g)); y=level(speed(x[int(a*SR):int((a+g)*SR)],v*(1+r.uniform(-.03,.03))),.1); f=int(min(.3,len(y)/SR*.4)*SR); w=np.ones(len(y)); c=np.sin(np.linspace(0,np.pi/2,f)); w[-f:]=c[::-1]
        if k: w[:f]=c
        s=int(at*SR); out[s:s+len(y)]+=y*w; at+=len(y)/SR-f/SR; k+=1
    return out[:int(L*SR)]
def s8(say):
    if say: p,q=longest(R); print('   ours: %.2f-%.2f of %.2f, pitch %.0f'%(p/SR,q/SR,len(R)/SR,np.median(track(R[p:q],90))))
    a=own(1.22); b=own(.92,1.); c=line(NAT,L,lambda s:640+50*np.sin(s*.8),xf=.22,keep=.85)
    return dist(hp(a)*1.8,.35)+.6*dist(hp(b,170)*1.6,.3)+.55*eq(dist(hp(c,300)*2,.5),-4,1,4)+air(c,.2)
def s9(say):
    # a throat with something metal in it
    a=line([NAT[k] for k in (1,0,4,2,5)],L,lambda s:600+80*np.sin(s*1.1),xf=.2,keep=.85); b=sustain([('9114198762',1.0,6.0,1.45,0)],L,.5); c=sustain([('9118841731',1.5,16.,.62,0)],L,.5); d=sustain([(G2,.75,5.0,.62,0)],L)
    a=rough(wob(a,.05,7,4),70,.45,5); return eq(dist(hp(a)*2.2,.6)+.6*dist(hp(b,170)*2,.5)+.45*dist(hp(c,300)*2,.4)+.35*dist(hp(d,300)*2,.4),-4,2,4)+air(a+.5*c,.4)
def scene(sc):
    # the way it will be: far off and slow, faster and faster, and then it doesn't stop screaming any more until he has you
    from v5 import STY
    v=4.4; d=112.; T=[]; V=[]; t=.8; dt=.005; ph=0.
    while d>2.5 and t<30:
        v=min(24.,4.4+19.6*np.clip((t-3.)/9.,0,1)**1.6); ph+=v*dt/np.interp(v,[4.4,9,15,24],[3.3,4.4,5.7,8.1]); d-=v*dt; t+=dt
        if ph>=1: ph-=1; T.append(t); V.append((v,d))
    n=int((t+1.2)*SR); o=np.zeros(n)
    for k,(a,(w,e)) in enumerate(zip(T,V)):
        x=STY['steps_4'](k,w>11)*10**(-(max(e-4,0)*.15)/20)*(.75+.25*min(1,w/15)); a=int(a*SR); x=x[:n-a]; o[a:a+len(x)]+=x
    k=next(i for i,(w,e) in enumerate(V) if w>9.5); a=int(T[k]*SR); g=np.interp(np.arange(n)/SR,T,[e for w,e in V]); s=sc[:n-a]; o[a:a+len(s)]+=s*10**(-(np.maximum(g[a:a+len(s)]-4,0)*.13)/20)*.75
    e=int((T[-1]+.35)*SR); o=o[:e]; o[-int(.02*SR):]*=np.linspace(1,0,int(.02*SR)); x=np.tanh(room(o,.5,-16)*.8); return np.concatenate([x/np.abs(x).max()*.84,np.zeros(SR//2)])
if __name__=='__main__':
    for k,f in (('scream_7',s7),('scream_8',s8),('scream_9',s9)):
        x=f(True); n=int(.05*SR); x[:n]*=np.linspace(0,1,n)**.5; x[-int(.3*SR):]*=np.linspace(1,0,int(.3*SR))
        x=finish(room(x/np.abs(x).max(),.45,-18),.8)*.84; save(D+k+'.wav',x); e=np.sqrt(smooth(x*x,.05)); q=e[int(.3*SR):int((L-.6)*SR)]
        y=scene(f(False)); save(D+'he_comes_'+k[-1]+'.wav',y)
        print(k,'%.1fs crest %.1f, quietest moment %.1f dB under the usual | %s'%(len(x)/SR,crest(x),20*np.log10(q.min()/np.median(q)),spec(x)))
