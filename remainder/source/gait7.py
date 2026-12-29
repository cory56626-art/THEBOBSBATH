# Looser.  The same legs and the same steps as the approved run and walk, but the rest of him hangs on them: the hips throw the back about,
# every part of the back is later than the one below it, both arms sweep wide and the hands come last, and the head rolls after all of it.
# The game adds the weight on top (backrooms/src/client/Loose.luau), so here everything only has to go to the right places.
from gait5 import *; from walk5 import Walk
class Run7(Run):
    HOLD=.30
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); c2=lambda d:np.cos(2*PI2*(ph-d)); j=lambda d:two(ph,d,5); w=lambda d:np.cos(PI2*(ph-d)+.35*np.sin(PI2*(ph-d))); A=lambda q,k=.16:1+k*N(q,.55)      # no two strides are as big as each other
        P['y']=.080*A(31)*c(.17)+.02*N(1,.4); P['z']=1.366+.080*A(32,.12)*c2(.415)+.014*np.cos(4*PI2*(ph-.40)); P['proll']=D(10.5)*A(33)*c(.17); P['pyaw']=-D(20)*c(.06)
        P['p0']=D(26+3*N(2)+5*j(.13)-2*j(.38)); P['p1']=D(41+4*N(3)+10*j(.19)-5*j(.43)); P['p2']=D(54+4*N(4)+13*j(.25)-7*j(.49))
        P['r0']=D(5.5)*c(.20); P['r1']=D(12.5)*A(34)*c(.265)+D(3)*N(5); P['r2']=D(18)*A(34)*c(.33)+D(3.5)*N(6); P['syaw']=D(33)*A(35)*c(.095)+D(-6)
        P['np']=D(61+4*N(8)+8*c2(.33)); P['nr']=D(25+5*N(9,.4))+D(15)*A(36,.25)*c(.44)
        # right: reaches out as far as it goes, then claws all of it back past his hip
        a=A(37,.12); P['R1p']=D(28)+D(43)*a*w(.03)+D(3)*N(10); P['R1q']=D(22)-D(15)*c(.05)+D(4)*N(11); P['R2p']=D(54)+D(36)*a*w(.115)-D(6)*j(.29); P['R2q']=D(-6)-D(15)*c(.13)+D(4)*N(13)
        P['R3p']=D(50)+D(44)*a*w(.205)-D(9)*j(.34); P['R3q']=D(-6)-D(15)*c(.23); P['Rc']=D(25)-D(18)*c(.25)+D(6)*N(15,1.1); P['Rt']=D(58)+D(22)*c(.12)+D(8)*N(16)
        # left: thrown up behind him and whipped through
        a=A(38,.2); P['L1p']=D(-25)-D(68)*a*w(.04)+D(4)*N(17); P['L1q']=D(31)+D(24)*w(.05)+D(4)*N(18); P['L2p']=D(6)-D(64)*a*w(.13)+D(5)*N(19); P['L2q']=D(14)+D(26)*w(.12)
        P['L3p']=D(8)-D(70)*a*w(.22)+D(6)*N(20); P['L3q']=D(2)+D(22)*w(.21); P['Lc']=D(26)+D(17)*w(.29); P['Lt']=D(20)+D(16)*w(.2)
class Lope7(Run):                                                                                                                      # looking for you: low, long, swinging from side to side, knuckles near the carpet
    HOLD=.35
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); c2=lambda d:np.cos(2*PI2*(ph-d)); j=lambda d:two(ph,d,4); A=lambda q,k=.18:1+k*N(q,.45)
        P['y']=.100*A(31)*c(.18)+.02*N(1,.3); P['z']=1.318+.060*A(32,.12)*c2(.42); P['proll']=D(12)*A(33)*c(.18); P['pyaw']=-D(17)*c(.07)
        P['p0']=D(34+3*N(2)+4*j(.15)); P['p1']=D(54+4*N(3)+8*j(.21)-4*j(.46)); P['p2']=D(69+4*N(4)+9*j(.28)-5*j(.52))
        P['r0']=D(7)*c(.21); P['r1']=D(15)*A(34)*c(.29)+D(3)*N(5); P['r2']=D(21)*A(34)*c(.37)+D(4)*N(6); P['syaw']=D(27)*A(35)*c(.11)+D(-3)
        P['np']=D(78+5*N(8)+6*c2(.38)); P['nr']=D(17+7*N(9,.3))+D(16)*A(36,.25)*c(.50)
        a=A(37,.22); P['R1p']=D(24)+D(27)*a*c(.05)+D(3)*N(10); P['R1q']=D(15)-D(8)*c(.10)+D(3)*N(11); P['R2p']=D(28)+D(36)*a*c(.15)-D(5)*j(.32); P['R2q']=D(0)-D(9)*c(.20)
        P['R3p']=D(20)+D(47)*a*c(.26)-D(7)*j(.38); P['R3q']=D(-2)-D(10)*c(.30); P['Rc']=D(20)-D(15)*c(.31)+D(5)*N(15,.9); P['Rt']=D(34)+D(18)*c(.2)+D(8)*N(16)
        a=A(38,.22); P['L1p']=D(14)-D(33)*a*c(.05)+D(3)*N(17); P['L1q']=D(19)+D(11)*c(.09)+D(3)*N(18); P['L2p']=D(20)-D(40)*a*c(.15)-D(5)*j(.32); P['L2q']=D(5)+D(12)*c(.18)
        P['L3p']=D(14)-D(50)*a*c(.26)-D(7)*j(.38); P['L3q']=D(0)+D(12)*c(.29); P['Lc']=D(22)+D(15)*c(.31)+D(5)*N(20,.9); P['Lt']=D(20)-D(14)*c(.2)
class Walk7(Walk):                                                                                                                     # every step is a fall he catches: the hip drops, the back snakes after it, the arms arrive last
    HOLD=.45
    def shape(s,P,ph,N):
        c=lambda d:np.cos(PI2*(ph-d)); c2=lambda d:np.cos(2*PI2*(ph-d)); j=lambda d,w=9:two(ph,d,w); A=lambda q,k=.16:1+k*N(q,.22)
        P['y']=.098*A(31)*c(.31)+.014*N(1); P['z']=1.452+.044*c2(.31)-.040*j(.085,10); P['pyaw']=-D(12)*c(.03); P['proll']=D(10)*A(33)*c(.27)
        P['p0']=D(6+1.4*N(2)+3*j(.12)); P['p1']=D(12+2*N(3)+5*j(.17)-2*j(.40)); P['p2']=D(25+2*N(4)+7*j(.22)-3*j(.45))
        P['r0']=-D(5)*c(.35); P['r1']=-D(10)*A(34)*c(.43)+D(1.5)*N(5); P['r2']=-D(13.5)*A(34)*c(.52)+D(2)*N(6)+D(3); P['syaw']=D(18)*A(35)*c(.07)+D(3)*N(7)
        P['np']=D(31+3*N(8)+5*c2(.34)); P['nr']=D(48+4*N(9,.2))+D(9)*A(36,.25)*c(.66)
        a=A(37,.2); P['R1p']=D(8)+D(22)*a*c(.075)-D(2)*j(.24); P['R1q']=D(12)+D(5)*c(.45)+D(1.5)*N(10); P['R2p']=D(18)+D(29)*a*c(.17)-D(4)*j(.29); P['R2q']=D(3)+D(6)*c(.54); P['R3p']=D(13)+D(35)*a*c(.28)-D(7)*j(.34); P['R3q']=D(1)+D(7)*c(.64); P['Rc']=D(17)+D(12)*c(.36)+D(5)*N(11); P['Rt']=D(16)+D(10)*c(.2)
        a=A(38,.2); P['L1p']=D(4)-D(21)*a*c(.085)-D(2)*j(.24); P['L1q']=D(15)-D(5)*c(.45)+D(1.5)*N(13); P['L2p']=D(15)-D(28)*a*c(.18)-D(4)*j(.29); P['L2q']=D(5)-D(5)*c(.54); P['L3p']=D(11)-D(34)*a*c(.29)-D(7)*j(.34); P['L3q']=D(1)-D(7)*c(.64); P['Lc']=D(18)-D(12)*c(.37)+D(5)*N(14); P['Lt']=D(13)-D(9)*c(.2)
