import sys; sys.path.insert(0,'.'); from sl import *
D='../sl/snd/'; OWN='/home/user/THEBOBSBATH/remainder/sounds/'
RUN=load(OWN+'remainder_sprint_v8_loop.wav'); WALK=load(OWN+'remainder_walk_v6_loop.wav')
RT=np.array([0.026,0.45,0.838,1.274,1.726,2.086,2.478,2.83,3.218,3.626,4.042,4.454,4.81,5.25,5.706,6.09,6.478,6.89,7.322,7.698,8.102])
def dist(x,L): k=2*L/(1-L); return (1+k)*x/(1+k*np.abs(x))          # like Roblox's distortion
def own(n,v,ln=.40):
    i=[1,5,8,12,3,15,10,18,6,13][n%10]; a=RT[i]-.012; b=min(a+ln,RT[i+1]-.02); return fade(speed(RUN[int(a*SR):int(b*SR)],v),.003,.12)
SHALE=[('9119036938',.145),('9119037205',.155),('9119041915',.112),('9119036981',.145),('9119043400',.078),('9119042093',.112),('9119050781',.083),('9119049891',.045)]
ROOF=[('9120957469',1.0,1.5),('9114493053',2.96,3.45),('9120957469',1.28,1.8),('9114493053',3.3,3.9),('9120957469',1.6,2.1),('9114493053',4.0,4.6)]
DEEP=('9125484526',.05,1.1)
def rms1(x): return x/env(x,2000).max()
def sumup(P):
    n=max(int(a*SR)+len(x) for a,x in P); o=np.zeros(n)
    for a,x in P: k=int(a*SR); o[k:k+len(x)]+=x
    return o
def one(n,run,base,g_own,g_sh,g_roof,g_deep,L,vs=.62,vr=.6,vd=.95,hi=(0,0,0),tail=.16):
    v=base*[1,.95,1.04,.98,.92,1.02][n%6]*(1.08 if run else 1); q=lambda g:10**(g/20)
    i,a=SHALE[(n*3)%8]; r=ROOF[(n*5)%6]
    P=[(0,rms1(own(n,v))*q(g_own)),(0,rms1(fade(speed(cut(i,a,a+.5),vs*v/base),.002,.3))*q(g_sh)),(.02,rms1(fade(speed(cut(r[0],r[1],r[1]+.40),vr*v/base),.03,.35))*q(g_roof)),(0,rms1(fade(speed(cut(*DEEP),vd*v/base),.004,.5))*q(g_deep))]
    x=sumup(P); x=x[:int((.34 if run else .80)*SR)]; x=rms1(x)*.5; x=dist(x,L); x=eq(x,*hi); return fade(rms1(x),.002,tail if run else .3)
STY={
 'steps_4':lambda n,run:one(n,run,.70,0,-5,-14,-4,.40,hi=(0,1,1)),
 'steps_5':lambda n,run:one(n,run,.62,-1,-1,-7,-4,.48,hi=(0,2,2)),
 'steps_6':lambda n,run:one(n,run,.52,-2,-3,-9,-1,.55,vs=.48,vr=.48,vd=.8,hi=(1,2,3)),
}
walk=[.1+.82*k for k in range(5)]; t=walk[-1]+.74; run=[]; gap=.62
for k in range(13): run.append(t); t+=gap; gap=max(.36,gap*.88)
T=walk+run
def hits(f,T,rf):
    n=int((T[-1]+1.6)*SR); o=np.zeros(n)
    for k,t in enumerate(T):
        x=f(k,k>=rf); a=int(t*SR); x=x[:n-a]; o[a:a+len(x)]+=x
    return o
def crest(x): return 20*np.log10(np.abs(x).max()/np.sqrt((x**2).mean()))
def finish(x,g): x=np.tanh(x*g); return x/np.abs(x).max()*.94
TAKES=['9116965705','9116966011','9116965511','9116965959','9116966244','9116965833','9116966168','9116965440','9116966366','9116965514','9116965159','9116965782']
def take(i,v): x=load(i); e=env(x,1500); k=np.flatnonzero(e>e.max()*.12); x=x[k[0]:k[-1]]; return rms1(fade(speed(x,v),.012,.10))
def chain(order,v,gap,L,hi,second=None,wob=.03):
    o=[];
    for n,i in enumerate(order):
        w=v*(1+wob*[0,1,-1,.5,-.6,1.2,-.3][n%7]); x=take(i,w)
        if second: y=take(order[(n+3)%len(order)] if second[2] else i,w*second[0]); m=max(len(x),len(y)+int(.04*SR)); z=np.zeros(m); z[:len(x)]+=x; z[int(.04*SR):int(.04*SR)+len(y)]+=y*second[1]; x=rms1(z[:int(max(len(x),.8*m))])
        x=dist(x*.45,L); x=eq(x,*hi); o+=[fade(rms1(x),.008,.07),np.zeros(int(gap[n%len(gap)]*SR))]
    return np.concatenate(o)
SCR={
 'scream_4':lambda:chain(['9116965289','9116965159','9116965245','9116965300'],.86,(.12,.2,.1),.45,(1,2,1),second=(.80,.55,1)),
 'scream_5':lambda:chain([TAKES[k] for k in (1,2,5,0,6)],.66,(.14,.1,.2),.5,(2,2,2),second=(.94,.8,0)),
 'scream_6':lambda:chain([TAKES[k] for k in (3,1,5,2,7)],.78,(.1,.16,.1),.55,(3,1,1),second=(.62,1.,1)),
}
if __name__=='__main__':
    o=[]
    for k,f in STY.items():
        x=finish(room(hits(f,T,5),.55,-16),.75); save(D+k+'.wav',x); o.append(x); print(k,'%.1fs crest %.1f (running: %.1f) | %s'%(len(x)/SR,crest(x),crest(x[int(6*SR):int(10*SR)]),spec(x)))
    save(D+'all_steps.wav',np.concatenate(o)); o=[]
    for k,f in SCR.items():
        x=finish(room(f(),.45,-18),.8); save(D+k+'.wav',x); o+=[x,np.zeros(SR//2)]; print(k,'%.1fs crest %.1f | %s'%(len(x)/SR,crest(x),spec(x)))
    save(D+'all_scream.wav',np.concatenate(o))

    # the way it will be in the game: far away and slow, then he speeds up, then he screams
    from sl import room as rm
    def scene(st,sc,g=.9):
        v=4.4; d=112.; T=[]; V=[]; t=.8; dt=.005; ph=0.; L=3.3
        while d>2.5 and t<30:
            v=min(24.,4.4+19.6*np.clip((t-3.)/9.,0,1)**1.6); ph+=v*dt/np.interp(v,[4.4,9,15,24],[3.3,4.4,5.7,8.1]); d-=v*dt; t+=dt
            if ph>=1: ph-=1; T.append(t); V.append((v,d))
        n=int((t+1.2)*SR); o=np.zeros(n); near=lambda d:10**(-(max(d-4,0)*.15)/20)
        for k,(a,(v,d)) in enumerate(zip(T,V)):
            x=f=STY[st](k,v>11)*near(d)*(.75+.25*min(1,v/15)); a=int(a*SR); x=x[:n-a]; o[a:a+len(x)]+=x
        s=SCR[sc](); k=next(i for i,(v,d) in enumerate(V) if v>9.5); a=int(T[k]*SR); D=np.interp(np.arange(n)/SR,T,[d for v,d in V]); s=np.concatenate([s]*3)[:n-a]; s=s*np.array(10**(-(np.maximum(D[a:a+len(s)]-4,0)*.13)/20)); o[a:a+len(s)]+=s*.75
        e=int((T[-1]+.35)*SR); o=o[:e]; o[-int(.02*SR):]*=np.linspace(1,0,int(.02*SR)); print(st,sc,'%.1fs, scream from %.1f'%(len(o)/SR,T[k])); return o
    for a,b,c in (('steps_4','scream_5','he_comes_1'),('steps_6','scream_6','he_comes_2')):
        x=np.tanh(rm(scene(a,b),.5,-16)*.8); x=x/np.abs(x).max()*.94; save(D+c+'.wav',np.concatenate([x,np.zeros(SR//2)]))
