# the Still Life's skeleton, in metres, the way it is sculpted: standing straight, arms out a little, jaw shut.  +x its left, -y the way it faces, z up
import numpy as np
from field import V, nz, rot
from head import P as HP, K, HINGE
D40 = lambda s, a=38.: V(s * np.sin(np.radians(a)), 0, -np.cos(np.radians(a)))
def chain(a, *steps):                                         # a point, then (direction, how far) again and again
    o = [np.array(a, float)]
    for d, l in steps: o.append(o[-1] + nz(d) * l)
    return o
HIP, KNEE, FOOT = 1.30, .70, .095
SPINE = [V(0, .01, 1.36), V(0, .015, 1.60), V(0, .005, 1.90), V(0, .0, 2.235), V(0, -.03, 2.42), V(0, -.05, 2.80)]
# its left arm is the long one: two elbows, and a hand as big as your head and shoulders
SL, SR = V(.285, .01, 2.105), V(-.285, .01, 2.105)
ARML = chain(SL, (D40(1), .52), (D40(1, 36), .50), (D40(1, 34), .56), (D40(1, 34), .20), (D40(1, 34), .20), (D40(1, 34), .21))
ARMR = chain(SR, (D40(-1), .43), (D40(-1, 35), .40), (D40(-1, 33), .125), (D40(-1, 33), .10), (D40(-1, 33), .095))
# the ones that don't belong: a second forearm out of its right elbow, an arm out of its ribs, a hand out of its collar
EXTRA = chain(ARMR[1] + V(-.01, -.02, .01), (V(-.35, -.95, -.25), .37), (V(-.30, -.95, -.42), .12), (V(-.25, -.9, -.6), .17))
RIB = chain(V(.17, -.10, 1.83), (V(.62, -.75, -.22), .25), (V(-.10, -.85, -.50), .27), (V(-.35, -.80, -.45), .105), (V(-.5, -.7, -.5), .16))
COLLAR = chain(V(-.055, -.060, 2.245), (V(.25, -.72, .10), .085), (V(.55, -.42, -.75), .10))
LEGL = [V(.115, .01, HIP), V(.175, -.03, KNEE), V(.215, .03, FOOT), V(.235, -.19, .035)]
LEGR = [V(-.115, .01, HIP), V(-.165, -.03, KNEE + .01), V(-.215, .02, FOOT), V(-.240, .235, .035)]          # this foot points backwards
TIE = [V(0, -.135, 2.14), V(.0, -.165, 1.86), V(.006, -.160, 1.56), V(.010, -.178, 1.27), V(.012, -.172, .99)]
J = HP(*HINGE)
# name: where it starts, where it ends, what it hangs on, and which way is its front
B = []
def bone(n, a, b, on, front): B.append(dict(n=n, a=np.array(a, float), b=np.array(b, float), on=on, f=np.array(front, float)))
F_, U_ = V(0, -1, 0), V(0, 0, 1)
for i, n in enumerate(('Hips', 'Waist', 'Chest', 'Neck', 'Head')): bone(n, SPINE[i], SPINE[i + 1], ('Root', 'Hips', 'Waist', 'Chest', 'Neck')[i], F_)
bone('Jaw', J, HP(0, -9, -10), 'Head', U_)
bone('EyeA', HP(3.2, -6.75, 0), HP(3.2, -9, 0), 'Head', U_); bone('EyeB', HP(-3.2, -6.75, 0), HP(-3.2, -9, 0), 'Head', U_)
from head import EYES, eye
p_, d_ = eye(EYES[2]); bone('EyeC', HP(*p_), HP(*(p_ + d_ * 2)), 'Head', U_)
def arm(side, pts, names, on, front):
    for i, n in enumerate(names): bone(side + n, pts[i], pts[i + 1], on if i == 0 else side + names[i - 1], front)
arm('Long', ARML, ('Upper', 'Middle', 'Lower', 'Palm', 'Fingers', 'Tips'), 'Chest', F_)
arm('Right', ARMR, ('Upper', 'Lower', 'Palm', 'Fingers', 'Tips'), 'Chest', F_)
arm('Extra', EXTRA, ('Lower', 'Palm', 'Fingers'), 'RightUpper', U_)
arm('Rib', RIB, ('Upper', 'Lower', 'Palm', 'Fingers'), 'Chest', U_)
arm('Collar', COLLAR, ('Palm', 'Fingers'), 'Chest', U_)
arm('Left', LEGL, ('Thigh', 'Shin', 'Foot'), 'Hips', F_); arm('Back', LEGR, ('Thigh', 'Shin', 'Foot'), 'Hips', F_)
arm('Tie', TIE, ('One', 'Two', 'Three', 'Four'), 'Chest', F_)
# a thumb of its own for the big hand
def handframe(pts, i, palm):                                  # wrist, along, the way the palm looks, and across (towards the thumb)
    d = nz(pts[i + 1] - pts[i]); n = np.array(palm, float); n = nz(n - d * (n @ d)); return pts[i], d, n, np.cross(d, n)
LW, LD, LN, LA = handframe(ARML, 3, V(-1, 0, -.6))
THUMB = [LW + LD * .07 - V(0, 1, 0) * .055, LW + LD * .17 - V(0, 1, 0) * .165, LW + LD * .25 - V(0, 1, 0) * .225]
bone('LongThumb', THUMB[0], THUMB[2], 'LongPalm', LN)
NAMES = [b['n'] for b in B]; ID = {n: i for i, n in enumerate(NAMES)}; NB = len(B); PARENT = [ID.get(b['on'], -1) for b in B]
for i, p in enumerate(PARENT): assert p < i
def frame(d, n): d = nz(d); b = nz(np.cross(d, n)); return np.stack([d, np.cross(b, d), b], 1)        # columns: along the bone, its front, its side
P0 = np.array([b['a'] for b in B]); Q0 = np.array([frame(b['b'] - b['a'], b['f']) for b in B]); LEN = np.array([np.linalg.norm(b['b'] - b['a']) for b in B])
if __name__ == '__main__':
    for b, l in zip(B, LEN): print('%-12s on %-11s %.2f m  %s' % (b['n'], b['on'], l, np.round(b['a'], 2)))
