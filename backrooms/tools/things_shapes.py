# small things people hold and use: so far the flashlight (client Torch).  All of it worked out here, nothing bought or borrowed.
# python things_shapes.py OUT.glb OUT.json   Studs
import os; from shapes import *
S = {}
def shape(k): s = S[k] = Shape(); return s
def lay(s):                                                       # turned on a lathe standing up; now it points ahead, to -z
    s.p = [[x, z, -y] for x, y, z in s.p]; s.n = [[x, z, -y] for x, y, z in s.n]; return s
# THE FLASHLIGHT.  Held in the middle of the tube, which is at 0, 0, 0.  A tube with rings to grip, a collar, the head, and a button on top
s = shape('Torch'); p = [(.0, -.62), (.13, -.62), (.175, -.58), (.19, -.53), (.19, -.43), (.165, -.415)]
y = -.40
while y < .30: p += [(.165, y), (.178, y + .012), (.178, y + .034), (.165, y + .046)]; y += .062
p += [(.165, .36), (.20, .39), (.20, .45), (.18, .47), (.18, .52), (.255, .70), (.29, .74), (.29, .80), (.275, .81), (.275, .845), (.29, .855), (.29, .95), (.27, .975), (.245, .975), (.235, .93)]
lay(lathe(s, (0, 0, 0), p, 22))
t = Shape(); lathe(t, (0, 0, 0), [(.055, 0), (.055, .03), (.045, .04), (.0, .042)], 12); s.add([[x, y + .195, z - .415] for x, y, z in t.p], t.n, t.t, t.i)
box(s, (0, .165, -.415), (.17, .07, .22), .02)
if __name__ == '__main__': write(S, sys.argv[1], sys.argv[2])
