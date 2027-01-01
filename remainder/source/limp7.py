# a stand-in for the game's Limp and Eyes, only for looking at kill7 (the game's own are src/client/Limp.luau and Eyes.luau): metres, his frame
import numpy as np; from kill7 import *
from kill6 import keys
S = 1 / 3.
def T(p): m = np.eye(4); m[:3, 3] = p; return m
def R(ax, a):
    c, s = np.cos(a), np.sin(a); m = np.eye(4); i, j = dict(x=(1, 2), y=(2, 0), z=(0, 1))[ax]; m[i, i] = m[j, j] = c; m[i, j] = -s; m[j, i] = s; return m
# you look at him: your front is -x, your right is +y
BASE = np.array([[0, -1, 0, 0], [-1, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1.]]) @ np.diag([-1, 1, 1, 1.])
def limp(u):
    L = lens(np.array([u]))[0]; off = u >= RIP; q = BODY(np.array([u]))[0]; kick = float(ss((u - .2) / .2) * (1 - ss((u - RIP) / .1))); tip = 0.
    if u > LET: t = u - LET; h = q[2]; z = max(1.0, h - .5 * 26 * t * t); f = float(np.clip((t - .16) / .62, 0, 1)) ** 2; tip = f * np.pi / 2; z = 1.0 * np.cos(tip) + .18 * np.sin(tip) if z <= 1.0 else z; q = np.array([q[0] + .9 * np.sin(tip), q[1], z])
    M = T(q) @ R('y', tip); o = {}; o['Torso'] = (M, (1 * S, 2 * S, 2 * S)); hm = T(L + [0.02, 0, -.0]) if off else T(q + [-.0, 0, .5]); o['Head'] = (hm, (.36, .36, .36))
    for s, n in ((1, 'R'), (-1, 'L')):
        a = .9 * kick * np.sin(u * 15 + s) - .2 - .5 * tip; o[n + 'A'] = (M @ T([0, s * .5, .22]) @ R('y', -a - 1.6 * kick * .5) @ T([0, 0, -.22]), (S, S, 2 * S)); l = .5 * kick * np.sin(u * 14 + s * 1.5); o[n + 'L'] = (M @ T([0, s * .1667, -1 / 3.]) @ R('y', l) @ T([0, 0, -1 / 3.]), (S, S * .99, 2 * S))
    return o
def eye(u, head):
    p = lens(np.array([u]))[0]; b = limp(u)['Torso'][0][:3, 3]; w = float(ss((u - RIP - .10) / .24) * (1 - ss((u - FACE) / .26))); to = (head + np.array([0, 0, -.02])) * (1 - w) + (b + [0, 0, .1]) * w; roll = .35 * float(np.exp(-((u - RIP - .1) / .12) ** 2)) + .12 * float(ss((u - .5) / .6)); return p, to, roll, 66 - 8 * float(ss((u - .6) / .5)) + 14 * float(ss((u - RIP) / .08) * (1 - ss((u - FACE) / .3)))
