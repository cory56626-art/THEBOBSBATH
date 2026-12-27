# the approved footsteps on the exact moments the feet land, the scream, then nothing
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
import numpy as np,soundfile as sf
from scipy.signal import butter,sosfiltfilt,resample_poly,fftconvolve
from scipy.ndimage import uniform_filter1d as uf,maximum_filter1d as mx
from shots5 import *
SR=48000; W_=HERE+'../sounds/'; db=lambda v:10**(v/20)
def rd(f): x,sr=sf.read(f); x=x.mean(1) if x.ndim>1 else x; return resample_poly(x,SR,sr) if sr!=SR else x
def fl(x,a,b,n=2): return sosfiltfilt(butter(n,[a,b],'band',fs=SR,output='sos') if a and b else butter(n,a or b,'hp' if a else 'lp',fs=SR,output='sos'),x)
run=rd(W_+'remainder_sprint_v8_loop.wav'); SCR=rd(W_+'remainder_scream_v2_loop.wav'); OFF=dict(side=0.,front=-2.05,stop=-1.69); R=np.random.default_rng(9); song=[]
tail=R.standard_normal(int(1.1*SR))*np.exp(-np.arange(int(1.1*SR))/SR/.20); tail=fl(tail,300,4200); tail/=np.sqrt((tail**2).sum())
for nme in ORD:
    s=SH[nme](); n=int(round(round(s.dur*FPS)/FPS*SR)); t=np.arange(n)/SR; y=np.take(run,(np.arange(n)-int(OFF[nme]*SR))%len(run)); q=np.arange(0,s.dur+.05,.02)
    P=np.array([[*(V(*s.o,0)+np.array([[np.cos(s.ang),-np.sin(s.ang),0],[np.sin(s.ang),np.cos(s.ang),0],[0,0,1]])@V(np.interp(u,s.r.t,s.r.P['x']),0,0)),*s.eye(u),*s.cam(u)[1]] for u in q]); dd=np.maximum(.8,np.hypot(P[:,0]-P[:,3],P[:,1]-P[:,4])); az=lambda a,b:np.arctan2(P[:,a]-P[:,3],P[:,b]-P[:,4]); r_=(az(0,1)-az(6,7)+np.pi)%(2*np.pi)-np.pi; r_=r_*1.; d=np.interp(t,q,dd); pn=np.interp(t,q,np.clip(r_*1.1,-.6,.6)); y=y*db(-np.clip((d-3)*.42,0,6.5))
    if s.tc:                                                                                    # two last steps, then it is standing there
        nx=[x for x in times(OFF[nme],9.) if x>s.T[-1]+.05][0]; k=int((nx-.012)*SR); f_=int(.09*SR); y[k:]=0; y[k-f_:k]*=np.linspace(1,0,f_)**1.5
        T=s.T[(s.T>0)&(s.T<=s.tc)]; wob=np.ones(n); j=np.zeros(n)
        for c in T: a=t-c; m=(a>=0)&(a<.35); wob[m]-=.030*np.exp(-a[m]/.06)*np.cos(2*np.pi*8*a[m]); j[m]-=3.6*np.exp(-((a[m]-.045)/.05)**2)
        ph=np.cumsum(wob)+int(1.7*SR); v=np.interp(ph%len(SCR),np.arange(len(SCR)),SCR)*db(j)*db(-np.clip((d-3)*.55,0,7.5))*db(-1.); k=int((s.tc+.05)*SR); f_=int(.02*SR); v[k:]=0; v[k-f_:k]*=np.linspace(1,0,f_); f0=int(.012*SR); v[:f0]*=np.linspace(0,1,f0); wet=fftconvolve(v,tail)[:n]*db(-14); i=int(.7*s.tc*SR); print('scream vs steps',round(20*np.log10(np.std(fl(v,170,None)[i:int(s.tc*SR)])/np.std(fl(y,170,None)[i:int(s.tc*SR)])),1),'dB'); y=y+v+wet
    L_,R_=np.cos((pn+1)*np.pi/4)*1.19,np.sin((pn+1)*np.pi/4)*1.19; lo=fl(y,None,140); hi=y-lo; song.append(np.stack([lo+hi*L_,lo+hi*R_],1))
N=int(.7*SR); song.append(np.zeros((N,2))); Y=np.concatenate(song); n=len(Y); t=np.arange(n)/SR; e=n-N; hum=sum(a*np.sin(2*np.pi*f*t+p) for f,a,p in((120,1,.3),(240,.55,1.),(360,.35,2.),(480,.2,.4),(600,.16,1.7),(1200,.05,.2)))*.0085*(1+.12*np.sin(2*np.pi*.31*t)); hum[e:]*=np.exp(-np.arange(N)/SR/.006); Y+=hum[:,None]
Y*=db(-1.2); pk=np.maximum(np.abs(Y).max(1),np.abs(resample_poly(Y,4,1,axis=0)).max(1).reshape(-1,4).max(1)); C=.80; m=int(.006*SR)|1; G=np.minimum(1,C/np.maximum(C,mx(pk,2*m+1))); gd=20*np.log10(G[::24]); k_=np.exp(-24/SR/.09)
for i in range(1,len(gd)): gd[i]=min(gd[i],gd[i-1]*k_)
Y*=uf(db(np.interp(np.arange(n),np.arange(len(gd))*24,gd)),m)[:,None]; sf.write('mix5.wav',Y,SR,subtype='PCM_16'); print('%.2f s peak %.2f, turned down at most %.1f dB'%(n/SR,np.abs(Y).max(),gd.min()))
c=0
for nme in ORD: s=SH[nme](); print(nme,'starts at %.2f'%c,'stop at %.2f'%(c+s.tc) if s.tc else ''); c+=round(s.dur*FPS)/FPS
