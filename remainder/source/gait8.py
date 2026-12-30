# He throws himself at you.  Same feet at the same moments as the approved run, but every landing goes through all of him: he drops into it, folds, and is flung up again.
# Measured against the chase clips of the best: their heads fall 13% of their height on every step, and the arms go from above the shoulders to under the knees.
from gait5 import *; import gait5 as G
sharp=lambda p,k=.55:np.cos(PI2*p+k*np.sin(PI2*p))                                                       # quick one way, slow the other
class Run8(Run):
    HOLD=.12; WIDE=.150
    KNEE,FOLD,REACH=D(26),D(26),D(16)                                                                     # how much higher the knee, how much tighter the heel, how much further the foot reaches out before it slams down
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); h=lambda d,k=.5:sharp(2*(ph-d),k); j=lambda d,w=5:two(ph,d,w); w=lambda d:np.cos(PI2*(ph-d)+.45*np.sin(PI2*(ph-d))); A=lambda q,k=.2:1+k*N(q,.6)
        big=1+.30*N(41,.33)                                                                               # some strides are wilder than others
        # hips: he falls into every landing and is thrown off it again
        P['z']=1.345+.115*big*h(.415,.45)-.02*N(42,.4); P['y']=.125*A(31)*c(.17)+.03*N(1,.4); P['proll']=D(15)*A(33)*c(.15); P['pyaw']=-D(26)*c(.05)
        # the back folds over each step from the bottom up, and whips open in the air
        P['p0']=D(22+3*N(2))+D(12)*big*j(.12,4)-D(4); P['p1']=D(33+4*N(3))+D(24)*big*j(.17,3.4)-D(8); P['p2']=D(43+4*N(4))+D(33)*big*j(.225,3)-D(12)
        P['r0']=D(8)*c(.18); P['r1']=D(18)*A(34)*c(.24)+D(4)*N(5); P['r2']=D(26)*A(34)*c(.30)+D(5)*N(6); P['syaw']=D(44)*A(35)*c(.085)+D(-4)
        P['np']=D(48+5*N(8))+D(17)*j(.30,3); P['nr']=D(16+7*N(9,.4))+D(24)*A(36,.3)*c(.43)
        # the long right hand: always coming for you.  It lunges out as he lands, rakes down, and is out again before you know it
        a=A(37,.25); P['R1p']=D(46)+D(24)*a*w(.62)-D(6)*j(.24)+D(4)*N(10); P['R1q']=D(24)+D(14)*w(.40)+D(4)*N(11)
        P['R2p']=D(76)+D(23)*a*w(.71)-D(9)*j(.29)+D(4)*N(12); P['R2q']=D(-14)+D(13)*w(.49)+D(4)*N(13)
        P['R3p']=D(76)+D(24)*a*w(.80)-D(12)*j(.34)+D(5)*N(14); P['R3q']=D(-10)+D(14)*w(.57); P['Rc']=D(30)+D(26)*w(.55)+D(6)*N(15,1.1); P['Rt']=D(74)+D(16)*w(.66)+D(8)*N(16)
        # the left: up and out over his head behind him, and then the whole length of it comes round, open handed
        a=A(38,.22); P['L1p']=D(-32)-D(80)*a*w(.03)+D(5)*N(17); P['L1q']=D(50)+D(26)*w(.05)+D(5)*N(18); P['L2p']=D(-2)-D(74)*a*w(.14)+D(6)*N(19); P['L2q']=D(26)+D(32)*w(.14)
        P['L3p']=D(-4)-D(74)*a*w(.25)+D(7)*N(20); P['L3q']=D(8)+D(28)*w(.24); P['Lc']=D(24)+D(22)*w(.02); P['Lt']=D(20)+D(22)*w(.24)
    def legs(s):                                                                                          # the same legs, on feet set wider, with the knee brought up and the foot thrown out in front
        th,sh,w0=G.TH,G.SH,None
        q=lambda p,c0,k:np.exp(k*(np.cos(PI2*(np.asarray(p)-c0))-1))
        G.TH=lambda p:th(p)+s.KNEE*q(p,.72,7); G.SH=lambda p:sh(p)-s.FOLD*q(p,.56,6)+s.REACH*q(p,.90,14)
        globals_=Run.legs.__globals__; old={k:globals_[k] for k in('TH','SH')}; globals_['TH'],globals_['SH']=G.TH,G.SH
        try: Run.legs(s)
        finally: globals_.update(old); G.TH,G.SH=th,sh
        for sg in(1,-1): s.an[sg][:,1]+=sg*(s.WIDE-.115)
class Lope8(Run8):                                                                                        # looking for you: nearly on all fours, dragging himself along by the carpet, one shoulder and then the other dropping under him
    HOLD=.18; WIDE=.165
    KNEE,FOLD,REACH=D(17),D(12),D(8)
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); h=lambda d,k=.5:sharp(2*(ph-d),k); j=lambda d,w=4:two(ph,d,w); w=lambda d:np.cos(PI2*(ph-d)+.4*np.sin(PI2*(ph-d))); A=lambda q,k=.2:1+k*N(q,.45); big=1+.28*N(41,.25)
        P['z']=1.275+.090*big*h(.42,.4)-.02*N(42,.3); P['y']=.140*A(31)*c(.18)+.03*N(1,.3); P['proll']=D(17)*A(33)*c(.17); P['pyaw']=-D(24)*c(.06)
        P['p0']=D(32+3*N(2))+D(10)*big*j(.14)-D(4); P['p1']=D(49+4*N(3))+D(17)*big*j(.20)-D(6); P['p2']=D(64+4*N(4))+D(20)*big*j(.27)-D(8)
        P['r0']=D(9)*c(.20); P['r1']=D(20)*A(34)*c(.27)+D(4)*N(5); P['r2']=D(28)*A(34)*c(.34)+D(5)*N(6); P['syaw']=D(38)*A(35)*c(.10)+D(-3)
        P['np']=D(68+6*N(8))+D(12)*j(.38); P['nr']=D(12+9*N(9,.3))+D(24)*A(36,.3)*c(.50)
        a=A(37,.25); P['R1p']=D(26)+D(38)*a*w(.03)+D(4)*N(10); P['R1q']=D(19)-D(12)*c(.10)+D(4)*N(11); P['R2p']=D(26)+D(46)*a*w(.13)-D(5)*j(.32); P['R2q']=D(0)-D(12)*c(.20)
        P['R3p']=D(16)+D(56)*a*w(.24)-D(7)*j(.38); P['R3q']=D(-2)-D(12)*c(.30); P['Rc']=D(18)-D(20)*c(.27)+D(5)*N(15,.9); P['Rt']=D(34)+D(20)*c(.2)+D(8)*N(16)
        a=A(38,.25); P['L1p']=D(16)-D(44)*a*w(.03)+D(4)*N(17); P['L1q']=D(23)+D(14)*c(.09)+D(4)*N(18); P['L2p']=D(18)-D(50)*a*w(.13)-D(5)*j(.32); P['L2q']=D(5)+D(14)*c(.18)
        P['L3p']=D(10)-D(58)*a*w(.24)-D(7)*j(.38); P['L3q']=D(0)+D(14)*c(.29); P['Lc']=D(20)+D(20)*c(.27)+D(5)*N(20,.9); P['Lt']=D(20)-D(16)*c(.2)
