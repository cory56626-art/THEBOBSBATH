import sys; sys.path.insert(0,'.'); from sl import *
from v6 import smooth,level,wob,rough
from v5 import dist,rms1,crest,finish
D='../sl/snd/'
def track(x,lo=180,hi=1500,hop=.01,win=2048,near=None):
    # the pitch, frame by frame, the one that goes on best from frame to frame
    h=int(hop*SR); F=[]
    a,b=int(SR/hi),int(SR/lo); W=np.hanning(win)
    for k in range(0,max(1,len(x)-win),h):
        y=x[k:k+win]*W; X=np.fft.rfft(y,2*win); r=np.fft.irfft(np.abs(X)**2)[:win]; w=np.fft.irfft(np.abs(np.fft.rfft(W,2*win))**2)[:win]; r=r/(w+1e-9)/(r[0]/w[0]+1e-12)
        q=r[a:b]; c=[j for j in range(1,len(q)-1) if q[j]>q[j-1] and q[j]>=q[j+1] and q[j]>.3]; c=sorted(c,key=lambda j:-q[j])[:6]; F.append([(SR/(a+j),q[j]) for j in c] or [(0,0)])
    cost=[[-v-.0*f for f,v in F[0]]]; back=[]
    for n in range(1,len(F)):
        C=[];B=[]
        for f,v in F[n]:
            best=min(range(len(F[n-1])),key=lambda m:cost[-1][m]+(2.2*abs(np.log2((f or 1)/(F[n-1][m][0] or 1))) if f and F[n-1][m][0] else .8)); p=F[n-1][best][0]
            C.append(cost[-1][best]+(2.2*abs(np.log2(f/p)) if f and p else .8)-v-(.06*np.log2(f/180) if f else 0)); B.append(best)
        cost.append(C); back.append(B)
    m=int(np.argmin(cost[-1])); P=[F[-1][m][0]]
    for n in range(len(F)-1,0,-1): m=back[n-1][m]; P.append(F[n-1][m][0])
    P=np.array(P[::-1],float); ok=P>0
    return np.interp(np.arange(len(P)),np.flatnonzero(ok),P[ok]) if ok.any() else np.full(len(P),400.)
def tune(x,target,keep=.25):
    # so that it lies on one line: target(s) in Hz; keep: how much of its own ups and downs stays
    p=track(x); p=np.exp(smooth(np.log(np.pad(p,8,'edge')),.0006)[8:-8]) if 0 else p
    k=np.ones(5)/5; p=np.exp(np.convolve(np.pad(np.log(p),2,'edge'),k,'valid')); m=np.exp(np.mean(np.log(p)))
    q=target/(p**(1-keep)*m**keep); q=np.clip(q,.42,1.35); r=np.interp(np.arange(len(x)),np.arange(len(q))*int(.01*SR)+1024,q)
    # r: how fast the recording runs at every one of its own moments
    t=np.concatenate([[0],np.cumsum(1/r)]); n=int(t[-1]); return np.interp(np.arange(n),t[:-1],x),m,(q.min(),q.max())
def line(T,long,hz,xf=.16,keep=.25,say=False):
    o=np.zeros(int((long+12)*SR)); at=0.; n=0
    while at<long:
        i,a,b=T[n%len(T)]; x,m,q=tune(cut(i,a,b),hz(at),keep)
        if say and n<len(T): print('   ',i,'%.2f-%.2f'%(a,b),'its pitch %.0f, speed %.2f-%.2f'%(m,*q))
        x=level(x,.07); L=len(x)/SR; f=min(xf,L*.35); k=int(f*SR); w=np.ones(len(x)); r=np.sin(np.linspace(0,np.pi/2,k)); w[-k:]=r[::-1]; w[:k]=r if n else np.linspace(0,1,k)**.4
        s=int(at*SR); o[s:s+len(x)]+=x*w; at+=L-f; n+=1
    return o[:int(long*SR)]
MAN=[('9116453898',.35,2.30),('9116453694',.55,2.15),('9113985971',.05,1.28),('9114397739',1.70,3.50),('9116454263',6.35,7.60),('9113985970',.03,1.10)]
WOM=[('9114397739',1.70,3.50),('9114397912',.16,1.42),('9113985971',.05,1.28),('9114397935',11.65,13.25),('9116453914',1.38,2.55)]
L=13.
hp=lambda x,f=230:sosfilt(butter(2,f,'high',fs=SR,output='sos'),x)
up=lambda a,b,t=1.2:(lambda s:a+(b-a)*min(1,s/t))
def air(x,g=1.): y=hp(x,1500); y=dist(y/np.abs(y).max()*3,.7); return hp(y,2200)*g
def s10(say=False):
    a=line(MAN,L,lambda s:620+60*np.sin(s*.9),say=say); a=wob(a,.03,6,1); return eq(dist(hp(a)*2.2,.55),-4,2,4)+air(a,.42)
def s11(say=False):
    a=line(MAN,L,lambda s:590+45*np.sin(s*.8)); b=line(WOM,L,lambda s:418+30*np.sin(s*.8+.4)); c=line(MAN[2:]+MAN[:2],L,lambda s:295)
    f=lambda x,g,l,s:dist(hp(wob(x,.035,5,s),180)*g,l); return eq(f(a,2.2,.55,1)+.75*f(b,2.,.5,2)+.40*f(c,2.,.6,3),-4,2,4)+air(a+.6*b,.42)
def s12(say=False):
    a=line(WOM,L,lambda s:520+70*np.sin(s*1.1),keep=.5,say=say); a=rough(a,92,.55,4); b=line(MAN,L,lambda s:260,keep=.2); b=dist(hp(b,140)*2.5,.7)
    return eq(dist(hp(wob(a,.05,8,4))*2.6,.65)+.35*b,-4,2,4)+air(a,.5)
if __name__=='__main__':
    for k,f in (('scream_10',s10),('scream_11',s11),('scream_12',s12)):
        x=f(True); n=int(.06*SR); x[:n]*=np.linspace(0,1,n)**.5; x[-int(.35*SR):]*=np.linspace(1,0,int(.35*SR))
        x=finish(room(x/np.abs(x).max(),.45,-18),.8); save(D+k+'.wav',x); e=np.sqrt(smooth(x*x,.05)); q=e[int(.3*SR):int((L-.6)*SR)]
        print(k,'%.1fs crest %.1f, quietest moment %.1f dB under the usual | %s'%(len(x)/SR,crest(x),20*np.log10(q.min()/np.median(q)),spec(x)))
