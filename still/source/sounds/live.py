# steps_4 and scream_7 as numbers the game can play live, and the same thing rendered the way Roblox will do it, to compare with the ones that were chosen
import sys,json; sys.path.insert(0,'.'); from sl import *
import v5,v7,v8; from v6 import level,smooth
from v5 import dist,rms1,SHALE,ROOF,DEEP,RT
NAT=v8.NAT; G2=v8.G2; M1=v8.M1
U=[NAT[3],NAT[4],(G2,1.0,4.0),NAT[1],('9113985970',.03,1.10),(G2,2.2,4.9)]; HOP=.06
def take(i,a,b,target,keep,at):
    x=cut(i,a,b); p=v7.track(x); k=np.ones(5)/5; p=np.exp(np.convolve(np.pad(np.log(p),2,'edge'),k,'valid')); m=np.exp(np.mean(np.log(p))); q=np.clip(target/(p**(1-keep)*m**keep),.42,1.35)
    r=np.interp(np.arange(len(x)),np.arange(len(q))*int(.01*SR)+1024,q); t=np.concatenate([[0],np.cumsum(1/r)]); n=int(t[-1]); src=np.interp(np.arange(n),t[:-1],np.arange(len(x))); y=np.interp(src,np.arange(len(x)),x)
    e=np.sqrt(np.maximum(smooth(y*y,.07),1e-12)); g=.2/np.maximum(e,np.percentile(e,80)*.10); long=n/SR; T=np.arange(0,long+HOP,HOP); o=np.minimum((T*SR).astype(int),n-1)
    return dict(id=int(i),a=a,b=b,long=long,speed=[round(float(r[min(int(src[j]),len(r)-1)]),3) for j in o],gain=[round(float(g[j]),3) for j in o])
def voice(T,hz,xf,keep):
    out=[]; at=0.
    for i,a,b in T: q=take(i,a,b,hz(at),keep,at); q['at']=round(at,3); q['fade']=round(min(xf,q['long']*.35),3); out.append(q); at+=q['long']-q['fade']; q['long']=round(q['long'],3)
    return dict(takes=out,round=round(at,3))
A=voice(U,lambda s:560+60*np.sin(s*.7),.22,.9); B=voice(U[2:]+U[:2],lambda s:395+30*np.sin(s*.7),.25,.9)
# the steps: each layer's start and how loud it has to be to come out as it was chosen
g=lambda x:float(1/env(x,2000).max())
run=v5.RUN; own=[(round(RT[i]-.012,3) if RT[i]>.012 else 0.,round(g(run[int(max(0,RT[i]-.012)*SR):int((RT[i]+.38)*SR)]),3)) for i in [1,5,8,12,3,15,10,18,6,13]]
S=dict(own=own,shale=[(int(i),a,round(g(cut(i,a,a+.5)),3)) for i,a in SHALE],roof=[(int(i),a,round(g(cut(i,a,a+.4)),3)) for i,a,_ in ROOF],deep=(int(DEEP[0]),DEEP[1],round(g(cut(*DEEP)),3)))
json.dump(dict(a=A,b=B,steps=S,hop=HOP),open('live.json','w')); print('voices go round in',A['round'],B['round'],'s;',len(json.dumps(A)+json.dumps(B))//1000,'KB'); print(S)
# ---- the way Roblox will play it
def play(V,long,detune=1.,loud=1.):
    o=np.zeros(int((long+6)*SR)); at=0.; n=0
    while at<long:
        q=V['takes'][n%len(V['takes'])]; x=cut(str(q['id']),q['a'],q['b']); m=int(q['long']*SR); tt=np.arange(m)/SR; sp=np.interp(tt,np.arange(len(q['speed']))*HOP,q['speed'])*detune; pos=np.cumsum(sp); y=np.interp(pos,np.arange(len(x)),x,right=0.); gg=np.interp(tt,np.arange(len(q['gain']))*HOP,q['gain'])
        f=q['fade']; w=np.sin(np.clip(tt/f,0,1)*np.pi/2)*np.sin(np.clip((q['long']-tt)/f,0,1)*np.pi/2); s=int(at*SR); o[s:s+m]+=y*gg*w*loud; at+=q['long']-f; n+=1
    return o[:int(long*SR)]
if __name__=='__main__':
    lo=lambda x,d:eq(x,d,0,0); a=play(A,13.)+play(A,13.,1.12,.17); b=play(B,13.); live=eq(dist(lo(a,-12)*2.1,.5),-4,2,6)+.35*dist(lo(b,-10)*2,.55)
    ref=load('../sl/snd/scream_7.wav') if True else None
    def sp(x): X=np.abs(np.fft.rfft(x*np.hanning(len(x))))**2; f=np.fft.rfftfreq(len(x),1/SR); return [round(10*np.log10(X[(f>=p)&(f<q)].sum()/X.sum()+1e-12),1) for p,q in ((0,250),(250,500),(500,1000),(1000,2000),(2000,4000),(4000,8000),(8000,16000))]
    e=np.sqrt(smooth(live*live,.05)); q=e[int(.3*SR):-int(.3*SR)]; print('live  ',sp(live),'quietest moment %.1f dB under the usual'%(20*np.log10(q.min()/np.median(q)))); print('chosen',sp(ref[:13*SR])); x=live/np.abs(live).max()*.84; save('../sl/snd/scream_7_live.wav',np.tanh(room(x,.45,-18)*.8))
    # the steps: how much all of it together has to come down before it is torn
    for r in (False,True):
        c=[]
        for n in range(24):
            v=.70*[1,.95,1.04,.98,.92,1.02][n%6]*(1.08 if r else 1); q=lambda g:10**(g/20); i,a=SHALE[(n*3)%8]; z=ROOF[(n*5)%6]; from sl import *
            P=[(0,v5.rms1(v5.own(n,v))),(0,rms1(fade(speed(cut(i,a,a+.5),.62*v/.7),.002,.3))*q(-5)),(.02,rms1(fade(speed(cut(z[0],z[1],z[1]+.40),.6*v/.7),.03,.35))*q(-14)),(0,rms1(fade(speed(cut(*DEEP),.95*v/.7),.004,.5))*q(-4))]; x=v5.sumup(P)[:int((.34 if r else .8)*SR)]; m=env(x,2000).max(); y=eq(dist(x/m*.5,.4),0,1,1); c.append((.5/m,1/env(y,2000).max()))
        print('running' if r else 'walking','down to',np.round(np.mean(c,0),3),'from',np.round(np.min(c,0),2),'to',np.round(np.max(c,0),2))
