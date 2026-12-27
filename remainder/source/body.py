# Sculpts the Remainder as one solid shape (numbers in metres) and saves it as a mesh for the picture.
import numpy as np, sys
from skimage import measure
from scipy.ndimage import gaussian_filter
V=np.array
def build(pose,out,h=0.011):
    P=POSES[pose]; pts=np.concatenate([np.array(v,float).reshape(-1,3) for v in P.values()])
    lo=pts.min(0)-.55; hi=pts.max(0)+.55; lo[2]=max(lo[2],-.05)
    ax=[np.arange(lo[i],hi[i],h,dtype=np.float32) for i in range(3)]
    D=np.full([len(a) for a in ax],9.,np.float32)
    def cone(a,b,ra,rb,k=.05,flat=None,pad=.3):
        nonlocal D
        a=V(a,float);b=V(b,float); m=np.minimum(a,b)-max(ra,rb)-pad; M=np.maximum(a,b)+max(ra,rb)+pad
        s=[slice(max(0,int((m[i]-lo[i])/h)),max(0,min(len(ax[i]),int((M[i]-lo[i])/h)+1))) for i in range(3)]
        if min(q.stop-q.start for q in s)<=0: return
        X,Y,Z=np.meshgrid(*[ax[i][s[i]] for i in range(3)],indexing='ij',sparse=True)
        d=b-a; L=max(1e-6,d@d); t=np.clip(((X-a[0])*d[0]+(Y-a[1])*d[1]+(Z-a[2])*d[2])/L,0,1)
        qx,qy,qz=X-(a[0]+t*d[0]),Y-(a[1]+t*d[1]),Z-(a[2]+t*d[2])
        if flat is not None:
            n,f=V(flat[0],float),flat[1]; n/=np.linalg.norm(n); c=qx*n[0]+qy*n[1]+qz*n[2]; qx,qy,qz=qx+c*n[0]*(f-1),qy+c*n[1]*(f-1),qz+c*n[2]*(f-1)
        e=np.sqrt(qx*qx+qy*qy+qz*qz)-(ra+(rb-ra)*t); o=D[s[0],s[1],s[2]]
        if k<0:
            g=np.clip(.5-.5*(o+e)/-k,0,1); D[s[0],s[1],s[2]]=(o*(1-g)-e*g)+(-k)*g*(1-g)
        else:
            g=np.clip(.5+.5*(o-e)/k,0,1); D[s[0],s[1],s[2]]=o*(1-g)+e*g-k*g*(1-g)
    lerp=lambda a,b,t:V(a,float)*(1-t)+V(b,float)*t
    pel,wa,ch,nb,hd,fd=[V(P[k],float) for k in('pel','waist','chest','neck','head','face')]
    side=V(P['side'],float); side/=np.linalg.norm(side); fw=V(P['fw'],float); fw/=np.linalg.norm(fw)
    # torso: the shape of a jacket, copied as one piece with the body
    up=(ch-wa)/np.linalg.norm(ch-wa); u0=(wa-pel)/np.linalg.norm(wa-pel); SL,SR=V(P['sl'],float),V(P['sr'],float)
    for x in(-1,1):
        cone(pel-u0*.10+side*x*.075,wa+side*x*.055,.118,.098,.06,(fw,1.18)); cone(wa+side*x*.055,ch+side*x*.085,.098,.128,.07,(fw,1.18))
        cone(ch+side*x*.09,(SL if x>0 else SR)-up*.02,.115,.070,.08,(fw,1.1)); cone(nb-up*.02,lerp(nb,(SL if x>0 else SR),.8)+up*.01,.060,.048,.07)
    cone(ch,nb,.13,.075,.08); cone(pel-u0*.19-side*.10,pel-u0*.19+side*.10,.112,.112,.03,(fw,1.0))  # hem
    # neck and head: long skull, no face, only shallow dents where one used to be
    fd=(fd-hd)/np.linalg.norm(fd-hd); hu=V(P['headup'],float); hu-=fd*(hu@fd); hu/=np.linalg.norm(hu); hs=np.cross(hu,fd)
    cone(nb-up*.03,hd-hu*.05,.060,.052,.05)
    for s in(-1,1): cone(nb+side*s*.05,hd+side*s*.05,.014,.012,.025)
    for x in(-1,1): cone(hd+hs*x*.083+hu*.02-fd*.01,hd+hs*x*.088-hu*.025-fd*.005,.018,.012,.012)   # ears
    cone(hd+hu*.055-fd*.025,hd+hu*.075-fd*.01,.098,.095,.04,(hs,1.18)); cone(hd+hu*.05+fd*.03,hd-hu*.075+fd*.05,.080,.056,.05,(hs,1.08)); cone(hd-hu*.03+fd*.01,hd-hu*.055+fd*.055,.066,.05,.04)
    for s in(-1,1): cone(hd+hu*.045+fd*.128+hs*s*.036,hd+hu*.035+fd*.128+hs*s*.040,.020,.019,-.04)
    cone(hd-hu*.045+fd*.128,hd-hu*.085+fd*.118,.017,.015,-.035)
    # limbs
    def limb(j,r,k=.05):
        for i in range(len(j)-1): cone(j[i],j[i+1],r[i],r[i+1],k)
    for L in('ll','lr'):
        hp,kn,an,he,to=[V(q,float) for q in P[L]]; m=lerp(hp,kn,.4); c=lerp(kn,an,.28)
        limb([hp,m,kn],[.098,.090,.070],.05); limb([kn,c,an+(kn-an)*.06],[.069,.070,.066],.03); cone(an,an+(kn-an)*.12,.036,.036,.02); cone(an,he,.040,.046,.03); cone(an,to,.040,.040,.04)
        d=(to-he)/np.linalg.norm(to-he); lat=np.cross(d,[0,0,1.]); lat/=np.linalg.norm(lat)+1e-9
        cone(he,to,.044,.050,.04); cone(he,to+d*.07,.040,.046,.03)   # shoe
    for A,nf in(('al',5),('ar',7)):   # right hand was copied wrong: seven fingers
        sh,el,wr,hn=[V(q,float) for q in P[A]]; limb([sh,lerp(sh,el,.35),el],[.066,.060,.050],.045); limb([el,lerp(el,wr,.3),lerp(el,wr,.86)],[.049,.048,.043],.03); cone(lerp(el,wr,.8),wr,.024,.021,.015)
        d=hn-wr; d/=np.linalg.norm(d); n=V(P[A+'n'],float); lat=np.cross(d,n); lat/=np.linalg.norm(lat); n=np.cross(lat,d)
        pm=wr+d*.13; cone(wr,pm,.030,.040,.04,(n,1.5))
        rng=np.random.default_rng(4+nf)
        for i in range(nf):
            u=(i-(nf-1)/2)/((nf-1)/2); b=pm+lat*u*.052; dr=d+lat*u*.42+n*rng.uniform(-.12,.12); dr/=np.linalg.norm(dr); L=.36*(1-.22*u*u)*rng.uniform(.86,1.08)
            p1=b+dr*L*.42; d2=dr+n*rng.uniform(.18,.5); d2/=np.linalg.norm(d2); p2=p1+d2*L*.33; d3=d2+n*rng.uniform(.25,.6); d3/=np.linalg.norm(d3); p3=p2+d3*L*.27
            cone(b,p1,.0165,.013,.012); cone(p1,p1,.0155,.0155,.01); cone(p1,p2,.013,.0105,.01); cone(p2,p2,.0125,.0125,.008); cone(p2,p3,.0105,.004,.008)
        th=wr+d*.05-lat*.03; cone(th,th-lat*.10+d*.09,.017,.013,.02); cone(th-lat*.10+d*.09,th-lat*.12+d*.22+n*.04,.013,.004,.008)
    # skin worn thin: long shallow streaks running down the body
    rng=np.random.default_rng(1); n=rng.standard_normal(D.shape).astype(np.float32); n=gaussian_filter(n,(1.6,1.6,9)); D+=n/n.std()*.0016
    n=gaussian_filter(rng.standard_normal([(q+7)//8 for q in D.shape]).astype(np.float32),1.4); n=np.kron(n,np.ones((8,8,8),np.float32))[:D.shape[0],:D.shape[1],:D.shape[2]]; n=gaussian_filter(n,3); D+=n/n.std()*.0045
    v,f,_,_=measure.marching_cubes(D,0.,spacing=(h,h,h)); v+=lo; np.savez(out,v=v.astype(np.float32),f=f.astype(np.int32)); print(pose,D.shape,len(v),'height %.2f'%v[:,2].max())
POSES={
'run':dict(pel=(0,0,1.40),waist=(.02,-.15,1.64),chest=(.0,-.42,1.99),neck=(.02,-.66,2.23),head=(.07,-.86,2.34),face=(.14,-2.4,1.95),headup=(.28,-.3,1),side=(1,.22,0),fw=(0,-1,-.55),
  sl=(.27,-.44,2.15),sr=(-.27,-.60,2.17),
  ll=[(.11,0,1.33),(.16,-.62,.88),(.17,-.42,.12),(.17,-.34,.05),(.19,-.62,.045)],lr=[(-.11,0,1.33),(-.16,.35,.66),(-.20,1.05,.42),(-.20,1.12,.40),(-.21,1.00,.14)],
  al=[(.27,-.44,2.15),(.60,.06,1.70),(.86,-.18,1.02),(.92,-.34,.76)],aln=(-1,-.1,0),ar=[(-.27,-.60,2.17),(-.58,-.92,1.60),(-.40,-1.52,1.24),(-.33,-1.9,1.08)],arn=(.2,.35,-1)),
'stand':dict(pel=(0,0,1.62),waist=(.015,.02,1.90),chest=(.0,-.02,2.36),neck=(.03,-.10,2.66),head=(.11,-.20,2.80),face=(.16,-1.2,2.60),headup=(.62,-.1,1),side=(1,0,0),fw=(0,-1,-.05),
  sl=(.27,-.03,2.53),sr=(-.27,-.02,2.57),
  ll=[(.11,0,1.52),(.16,-.06,.80),(.18,.03,.11),(.18,.09,.05),(.21,-.18,.045)],lr=[(-.11,0,1.52),(-.14,-.03,.80),(-.18,.08,.11),(-.18,.14,.05),(-.22,-.12,.045)],
  al=[(.27,-.03,2.53),(.40,.03,1.76),(.37,-.10,1.00),(.36,-.14,.7)],aln=(-1,-.2,0),ar=[(-.27,-.02,2.57),(-.41,.04,1.74),(-.39,-.12,.90),(-.39,-.16,.6)],arn=(1,-.2,0)),
}
if __name__=='__main__': build(sys.argv[1],sys.argv[1]+'.npz',float(sys.argv[2]) if len(sys.argv)>2 else .011)
