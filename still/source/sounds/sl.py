import sys; sys.path.insert(0,'.'); from mix import *
rng=np.random.default_rng(4)
def lay(parts,length=None):
    # (id, from, to, speed, dB, at, low, mid, high, fade in, fade out)
    P=[]
    for p in parts:
        i,a,b,v,g,at,lo,mi,hi,fi,fo=(list(p)+[0,0,0,.006,.12][len(p)-6:])[:11]
        x=fade(eq(speed(cut(i,a,b),v),lo,mi,hi),fi,fo)*10**(g/20); P.append((int(at*SR),x))
    n=max(s+len(x) for s,x in P); o=np.zeros(n)
    for s,x in P: o[s:s+len(x)]+=x
    return o
def norm(x,r=.22):
    e=env(x,6000); return x/e.max()*r
def squash(x): return np.tanh(x*1.0)
def room(x,t=.9,g=-15):
    n=int(t*SR); k=rng.standard_normal(n)*np.exp(-np.arange(n)/SR*6.9/t); k=sosfilt(butter(1,3200,'low',fs=SR,output='sos'),k); k=sosfilt(butter(2,160,'high',fs=SR,output='sos'),k); k/=np.sqrt((k**2).sum())
    from scipy.signal import fftconvolve
    y=np.concatenate([x,np.zeros(n)]); w=fftconvolve(x,k)[:len(y)]; y[:len(w)]+=w*10**(g/20); return y
SCREAM=dict(
 scream_1=[('9113985971',0,1.74,.72,0,0),('9113985971',0,1.74,.665,-2,.06),('9113986097',0,1.5,.52,-4,.03,3,0,-3),('9113985604',.1,3.1,1.05,-13,0,2,-2,-6,.05,.6)],
 scream_2=[('9113986211',.0,1.75,.60,0,0,0,0,-2),('9113986211',.0,1.75,.56,-3,.05,0,0,-3),('9117361658',0,1.66,.56,-3,.02,0,0,-4),('9114854828',.1,2.4,.78,-6,.1,0,0,-4)],
 scream_3=[('9118843100',.05,4.0,1.0,0,.25,0,0,0,.25,.5),('9113985971',0,1.74,.60,0,0),('9113986097',0,1.5,.50,-3,1.3,0,0,-2,.3,.3),('9113985848',0,1.3,.5,-5,.04,0,0,-3)],
 scream_4=[('9116453694',0,0,1,0,0)],
)
SCREAM['scream_4']=[('9116453694',.42,2.55,.84,0,0,0,0,0,.02,.3),('9116453694',.42,2.55,.775,-2,.07,0,0,-2,.02,.3),('9113985971',0,1.74,.60,-2,.55,0,0,-2,.5,.4),('9113986097',0,1.5,.50,-7,.5,3,0,-4,.4,.4)]
# steps: every one is (body, boom, extra) ; a hit begins at the given second of the recording
BODY={'a':('9113478956',.60),'b':('9113478956',.80),'c':('9113479105',.55),'d':('9113479105',.73),'e':('9113478817',3.13),'f':('9113478835',3.52),'g':('9113478220',.34),'h':('9113479635',.33),'i':('9113478374',1.11),'j':('9113479755',1.41)}
BOOM={1:('9116477297',.10),2:('9116477869',.10),3:('9116479622',.08),4:('9116478399',.08),5:('9125404769',.40),6:('9125404774',.60)}
def step(body,v,boom,bv,bg,lo=0,mi=0,hi=0,ln=.5,extra=()):
    i,a=BODY[body]; j,c=BOOM[boom]
    x=lay([(i,a,a+ln*v,v,0,0,lo,mi,hi,.003,.2),(j,c,c+.9*bv,bv,bg,0,0,0,0,.01,.3)]+list(extra)); return x
BOOM={1:('9116477297',.30),2:('9116477869',.26),3:('9116479622',.28),4:('9116478399',.12),5:('9125404769',.46),6:('9125404774',.61)}
BODY.update(a=('9113478956',.80),b=('9113478956',.84),c=('9113479105',.565),d=('9113479105',.80),e=('9113478817',3.14),f=('9113478835',3.77),g=('9113478220',.36))
