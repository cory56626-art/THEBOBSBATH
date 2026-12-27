# turns a moment into what the renderer needs
import os; HERE=os.path.dirname(os.path.abspath(__file__))+'/'
import numpy as np,json; from gait5 import *
LAMPS={q:json.load(open(HERE+f'web/lamps{q}.json')) for q in 'CD'}
def view(eye,tgt,roll,fov,asp,near=.05,far=90.):
    e=np.array(eye,float); f=nz(np.array(tgt,float)-e); r=nz(np.cross(f,U)); u=np.cross(r,f); r,u=r*np.cos(roll)+u*np.sin(roll),u*np.cos(roll)-r*np.sin(roll); Vm=np.eye(4); Vm[0,:3],Vm[1,:3],Vm[2,:3]=r,u,-f; Vm[:3,3]=-Vm[:3,:3]@e; t=1/np.tan(D(fov)/2); Pm=np.array([[t/asp,0,0,0],[0,t,0,0],[0,0,-(far+near)/(far-near),-2*far*near/(far-near)],[0,0,-1,0]]); return Pm@Vm
def frame_json(S,room,eye,tgt,roll,fov,asp,name,ex=1.,hide=False):
    R,p=bones(S); b=[]
    for i in range(len(R)): m=np.eye(4); m[:3,:3]=R[i]; m[:3,3]=p[i]; b+=m.T.ravel().tolist()
    seg=[(S['pel'],S['waist'],.17),(S['waist'],S['chest'],.19),(S['chest'],S['neck'],.18),(S['neck'],S['head']+S['headup']*.08,.10)]+[q for s in 'lr' for q in((S['l'+s][0],S['l'+s][1],.12),(S['l'+s][1],S['l'+s][2],.088),(S['l'+s][2]-V(0,0,.05)-(S['l'+s][3]-S['l'+s][2])*.15,S['l'+s][3]+(S['l'+s][3]-S['l'+s][2])*.25-V(0,0,.005),.062),(S['a'+s][0],S['a'+s][1],.082),(S['a'+s][1],S['a'+s][2],.058),(S['a'+s][2],S['a'+s][4],.05))]+[(S['chest'],S['chest']+V(0,0,.01),.02)]
    L=sorted(LAMPS[room],key=lambda l:-l[2]/((l[0]-S['chest'][0])**2+(l[1]-S['chest'][1])**2+2.))[:6]; r4=lambda a:[round(float(x),5) for x in np.asarray(a).ravel()]
    return dict(name=name,vp=r4(view(eye,tgt,roll,fov,asp).T),eye=r4(eye),mid=r4(S['chest']*.5+S['pel']*.5),b=r4(b),ca=r4([[*a,r] for a,_,r in seg]),cb=r4([[*c,r] for _,c,r in seg]),lp=r4([[l[0],l[1],3.03,l[2]] for l in L]),ex=ex,hide=hide)
