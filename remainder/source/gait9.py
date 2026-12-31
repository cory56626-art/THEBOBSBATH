# Stiffer.  The user found gait8 too fluid and wanted it like the Headhunter, whose chase was gone through frame by frame: the trunk is one block that hardly
# bends, the legs come through nearly straight, like posts, and the arms hang on it like hooks: they go round from the shoulder all in one piece, get there early
# and stay there until the next step.  What bends on him bends once, hard, and stops.  Feet, steps and the long right hand that reaches for you are as they were.
from gait8 import *
snap=lambda p,k=1.7:np.tanh(k*np.cos(PI2*p))/np.tanh(k)                                                  # over quickly, then it holds
class Run9(Run8):
    HOLD=.12; WIDE=.140
    KNEE,FOLD,REACH=D(3),D(-22),D(17)
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); h=lambda d,k=.5:sharp(2*(ph-d),k); j=lambda d,w=9:two(ph,d,w); w=lambda d,k=1.7:snap(ph-d,k); A=lambda q,k=.10:1+k*N(q,.5); big=1+.12*N(41,.33)
        P['z']=1.352+.078*big*h(.415,.55)-.012*N(42,.4); P['y']=.105*A(31)*c(.17)+.02*N(1,.4); P['proll']=D(9)*A(33)*w(.15,1.3); P['pyaw']=-D(19)*w(.05,1.2)
        # the trunk: one piece.  It leans at you and jolts when a foot lands
        P['p0']=D(24+1.5*N(2))+D(3)*big*j(.10); P['p1']=D(38+2*N(3))+D(6)*big*j(.115); P['p2']=D(51+2*N(4))+D(8)*big*j(.13)
        P['r0']=D(5)*w(.15,1.3); P['r1']=D(8)*A(34)*w(.16,1.3)+D(2)*N(5); P['r2']=D(9.5)*A(34)*w(.17,1.3)+D(2)*N(6); P['syaw']=D(25)*A(35)*w(.07,1.4)+D(-5)
        # the head sits on it a little crooked and doesn't come along
        P['np']=D(55+2.5*N(8))+D(6)*j(.15); P['nr']=D(21+4*N(9,.3))+D(5)*w(.2,1.3)
        # right: held out at you, the whole arm locked.  It only jabs
        a=A(37,.12); q=D(13)*a*w(.60); P['R1p']=D(48)+q-D(3)*j(.14)+D(2)*N(10); P['R1q']=D(24)+D(5)*w(.5)+D(2)*N(11)
        P['R2p']=D(77)+q*.75-D(4)*j(.15)+D(2)*N(12); P['R2q']=D(-13)+D(4)*w(.5)+D(2)*N(13)
        P['R3p']=D(78)+q*.75-D(5)*j(.16)+D(3)*N(14); P['R3q']=D(-10)+D(4)*w(.52); P['Rc']=D(34)+D(9)*w(.55)+D(5)*N(15,1.6); P['Rt']=D(74)+D(5)*w(.6)+D(5)*N(16)
        # left: a hook.  Elbow out, hand hanging, swung from the shoulder in one piece
        a=A(38,.12); q=-D(38)*a*w(.03); P['L1p']=D(-16)+q+D(2)*N(17); P['L1q']=D(34)+D(5)*w(.05)+D(2)*N(18); P['L2p']=D(12)+q*1.02+D(2.5)*N(19); P['L2q']=D(9)+D(6)*w(.05)
        P['L3p']=D(3)+q*1.05-D(4)*j(.15)+D(3)*N(20); P['L3q']=D(-3)+D(5)*w(.06); P['Lc']=D(34)+D(6)*w(.03)+D(4)*N(21,1.4); P['Lt']=D(16)+D(6)*w(.06)
class Lope9(Lope8):                                                                                       # looking for you: the same low crawl, but stalking, limb by limb, each put down and left there
    HOLD=.18; WIDE=.155
    KNEE,FOLD,REACH=D(3),D(-14),D(10)
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); h=lambda d,k=.5:sharp(2*(ph-d),k); j=lambda d,w=8:two(ph,d,w); w=lambda d,k=1.7:snap(ph-d,k); A=lambda q,k=.10:1+k*N(q,.4); big=1+.12*N(41,.25)
        P['z']=1.300+.050*big*h(.42,.5)-.012*N(42,.3); P['y']=.118*A(31)*c(.18)+.02*N(1,.3); P['proll']=D(11)*A(33)*w(.17,1.3); P['pyaw']=-D(18)*w(.06,1.2)
        P['p0']=D(33+1.5*N(2))+D(3)*big*j(.12); P['p1']=D(53+2*N(3))+D(5)*big*j(.14); P['p2']=D(69+2*N(4))+D(6)*big*j(.16)
        P['r0']=D(6)*w(.17,1.3); P['r1']=D(10.5)*A(34)*w(.19,1.3)+D(2)*N(5); P['r2']=D(12)*A(34)*w(.21,1.3)+D(2.5)*N(6); P['syaw']=D(26)*A(35)*w(.09,1.4)+D(-3)
        P['np']=D(74+3*N(8))+D(4)*j(.2); P['nr']=D(16+5*N(9,.25))+D(6)*w(.25,1.3)
        a=A(37,.12); q=D(33)*a*w(.03); P['R1p']=D(26)+q+D(2)*N(10); P['R1q']=D(20)-D(5)*w(.06)+D(2)*N(11); P['R2p']=D(28)+q*1.1-D(3)*j(.16); P['R2q']=D(-1)-D(5)*w(.07)
        P['R3p']=D(18)+q*1.2-D(4)*j(.17); P['R3q']=D(-3)-D(5)*w(.08); P['Rc']=D(26)-D(8)*w(.08)+D(4)*N(15,1.2); P['Rt']=D(32)+D(7)*w(.1)+D(5)*N(16)
        a=A(38,.12); q=-D(34)*a*w(.03); P['L1p']=D(14)+q+D(2)*N(17); P['L1q']=D(23)+D(6)*w(.06)+D(2)*N(18); P['L2p']=D(19)+q*1.1-D(3)*j(.16); P['L2q']=D(4)+D(6)*w(.07)
        P['L3p']=D(11)+q*1.2-D(4)*j(.17); P['L3q']=D(-1)+D(6)*w(.08); P['Lc']=D(27)+D(8)*w(.08)+D(4)*N(20,1.2); P['Lt']=D(18)-D(7)*w(.1)
