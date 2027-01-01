import sys,os,json,subprocess,numpy as np
from scipy.signal import butter,sosfilt,resample_poly
SR=44100; W='/tmp/claude-0/s/614848256841/scratchpad/p1/'; cache={}
def load(i):
    i=str(i)
    if i not in cache:
        i=str(i); p=i if os.path.exists(i) else W+'lib/'+str(i)
        cache[i]=np.frombuffer(subprocess.run(['ffmpeg','-v','error','-i',p,'-ac','1','-ar',str(SR),'-f','f32le','-'],capture_output=True).stdout,np.float32).astype(float)
    return cache[i]
def env(x,n=220): return np.sqrt(np.convolve(x**2,np.ones(n)/n,'same'))
def cut(i,a,b): x=load(i); return x[int(a*SR):int(b*SR)]
def speed(x,v):
    n=int(len(x)/v); return np.interp(np.arange(n)*v,np.arange(len(x)),x)
def eq(x,low=0,mid=0,high=0):  # like Roblox's three bands: under 400, 400 to 4000, over 4000
    l=sosfilt(butter(2,400,'low',fs=SR,output='sos'),x); h=sosfilt(butter(2,4000,'high',fs=SR,output='sos'),x); m=x-l-h
    return l*10**(low/20)+m*10**(mid/20)+h*10**(high/20)
def fade(x,a=.004,b=.05):
    x=x.copy(); n=int(a*SR); m=min(len(x)//2,int(b*SR)); x[:n]*=np.linspace(0,1,n); x[-m:]*=np.linspace(1,0,m); return x
def save(p,x):
    x=np.asarray(x); x=x if x.ndim==2 else np.stack([x,x],1); subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','2','-i','-',p],input=x.astype(np.float32).tobytes())
def spec(x):
    f=np.abs(np.fft.rfft(x*np.hanning(len(x))))**2; q=np.fft.rfftfreq(len(x),1/SR); t=f.sum(); return ' '.join('%s %4.1f'%(n,10*np.log10(f[(q>=a)&(q<b)].sum()/t+1e-9)) for n,a,b in (('<120',0,120),('-400',120,400),('-1k',400,1000),('-2.5k',1000,2500),('-6k',2500,6000),('>6k',6000,22000)))
