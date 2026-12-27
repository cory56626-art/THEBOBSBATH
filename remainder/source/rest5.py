# the same Remainder, heavier: thicker legs, arms and chest, bigger feet.  same height, same head, same seven fingers
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
import sys,types,numpy as np
src=open(HERE+'body.py').read()
def r(a,b):
    global src; assert src.count(a)==1,(a,src.count(a)); src=src.replace(a,b)
r('lat*u*.42','lat*u*.26')
r("cone(pel-u0*.10+side*x*.075,wa+side*x*.055,.118,.098,.06,(fw,1.18)); cone(wa+side*x*.055,ch+side*x*.085,.098,.128,.07,(fw,1.18))","cone(pel-u0*.10+side*x*.095,wa+side*x*.07,.150,.132,.07,(fw,1.12)); cone(wa+side*x*.07,ch+side*x*.115,.132,.178,.08,(fw,1.10))")
r("(SL if x>0 else SR)-up*.02,.115,.070,.08,(fw,1.1))","(SL if x>0 else SR)-up*.03,.160,.104,.09,(fw,1.06))"); r("+up*.01,.060,.048,.07)","+up*.01,.088,.074,.08)")
r("cone(ch,nb,.13,.075,.08); cone(pel-u0*.19-side*.10,pel-u0*.19+side*.10,.112,.112,.03,(fw,1.0))","cone(ch,nb,.175,.105,.09); cone(pel-u0*.17-side*.12,pel-u0*.17+side*.12,.142,.142,.05,(fw,1.0))")
r("cone(nb-up*.03,hd-hu*.05,.060,.052,.05)","cone(nb-up*.03,hd-hu*.05,.084,.066,.05)")
r("limb([hp,m,kn],[.098,.090,.070],.05); limb([kn,c,an+(kn-an)*.06],[.069,.070,.066],.03); cone(an,an+(kn-an)*.12,.036,.036,.02); cone(an,he,.040,.046,.03); cone(an,to,.040,.040,.04)","limb([hp,m,kn],[.146,.134,.098],.06); limb([kn,c,an+(kn-an)*.06],[.097,.108,.080],.04); cone(an,an+(kn-an)*.12,.056,.060,.03); cone(an,he,.056,.062,.03); cone(an,to,.056,.052,.05)")
r("cone(he,to,.044,.050,.04); cone(he,to+d*.07,.040,.046,.03)","cone(he,to,.060,.070,.04); cone(he,to+d*.09,.052,.062,.03)")
r("limb([sh,lerp(sh,el,.35),el],[.066,.060,.050],.045); limb([el,lerp(el,wr,.3),lerp(el,wr,.86)],[.049,.048,.043],.03); cone(lerp(el,wr,.8),wr,.024,.021,.015)","limb([sh,lerp(sh,el,.35),el],[.100,.088,.068],.06); limb([el,lerp(el,wr,.3),lerp(el,wr,.86)],[.067,.070,.052],.035); cone(lerp(el,wr,.8),wr,.046,.036,.03)")
r("cone(wr,pm,.030,.040,.04,(n,1.5))","cone(wr,pm,.042,.054,.04,(n,1.4))")
r("cone(b,p1,.0165,.013,.012); cone(p1,p1,.0155,.0155,.01); cone(p1,p2,.013,.0105,.01); cone(p2,p2,.0125,.0125,.008); cone(p2,p3,.0105,.004,.008)","cone(b,p1,.0205,.0165,.012); cone(p1,p1,.0195,.0195,.01); cone(p1,p2,.0165,.0135,.01); cone(p2,p2,.0155,.0155,.008); cone(p2,p3,.0135,.005,.008)")
r("+lat*u*.052;","+lat*u*.060;")
B=types.ModuleType('B'); exec(compile(src.split("if __name__")[0],'body5','exec'),B.__dict__)
a=np.radians(40); dl=np.array([np.sin(a),0,-np.cos(a)]); dr=dl*[-1,1,1]
sl,sr=np.array([.30,-.03,2.52]),np.array([-.30,-.02,2.55]); el=sl+dl*.783; wl=el+dl*.772; hl=wl+dl*.30; er=sr+dr*.844; wr=er+dr*.856; hr=wr+dr*.30
P=dict(pel=(0,0,1.62),waist=(0,.02,1.90),chest=(0,-.02,2.36),neck=(0,-.08,2.66),head=(0,-.12,2.85),face=(0,-2.,2.80),headup=(0,0,1),side=(1,0,0),fw=(0,-1,-.05),sl=sl,sr=sr,
 ll=[(.145,0,1.52),(.275,-.03,.81),(.39,.03,.12),(.39,.10,.065),(.41,-.18,.062)],lr=[(-.145,0,1.52),(-.275,-.03,.81),(-.39,.03,.12),(-.39,.10,.065),(-.41,-.18,.062)],
 al=[sl,el,wl,hl],aln=(-np.cos(a),0,-np.sin(a)),ar=[sr,er,wr,hr],arn=(np.cos(a),0,-np.sin(a)))
if __name__=='__main__': B.POSES['rest']=P; B.build('rest','rest5.npz',.0125)
