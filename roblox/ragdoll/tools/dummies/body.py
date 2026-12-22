"""Fits the public-domain (CC0) Blender Studio "stylized male" base body to the dummies' skeleton:
every vertex keeps its place along its limb and around it, the limbs get new lengths and thicknesses."""
import numpy as np, scipy.sparse as sp, scipy.sparse.linalg as sla, sys
sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from rig import J, V, SOLE
d = np.load('w/base.npz'); v = d['body_v'].copy(); F = d['body_f']; FS = d['body_fs']
v[:, 0] += 0.2703433334827423
P = np.c_[-v[:, 0], v[:, 2], v[:, 1]]           # to x right, y up, z back
n = len(P)
E = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 3]], F[:, [3, 0]]]), 1), axis=0)
A = sp.coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), (n, n)); A = (A + A.T).tocsr()
L = sp.diags(np.asarray(A.sum(1)).ravel()) - A
def verts(*ids): m = np.zeros(n, bool); m[np.unique(F[np.isin(FS, ids)])] = True; return m
def harmonic(one, zero):
    """a smooth 0..1 blend over the surface between two fixed regions"""
    fix = one | zero; x = np.where(one, 1., 0.); fr = ~fix
    x[fr] = sla.spsolve(L[fr][:, fr].tocsc(), -(L[fr][:, fix] @ x[fix])); return x
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
side = np.where(P[:, 0] >= 0, 1., -1.); Q = P * np.c_[side, np.ones(n), np.ones(n)]   # fold onto the right side
head = verts(27, 28, 29, 37, 44, 45, 46, 47, 48, 49); neck = verts(6)
arm = verts(263, 262, 273, 272, 274, 275, 276, 277, 278, 279, 280, 281, 282, 283, 284, 285, 286, 359); sho = verts(260)
leg = verts(256, 257, 288, 316, 317, 318, 319, 320, 321, 322); pel = verts(258)

def frame(dirv):
    y = -dirv / np.linalg.norm(dirv); x = V(1, 0, 0) - y * y[0]; x /= np.linalg.norm(x); return np.c_[x, y, np.cross(x, y)]
class Seg:
    """maps the base limb from joint b0 to b1 onto the new limb r0 to r1; gx, gz = thickness"""
    def __init__(s, b0, b1, r0, r1, gx, gz, ly=None):
        s.b, s.r = b0, r0; s.B, s.C = frame(b1 - b0), frame(r1 - r0)
        s.l = ly or np.linalg.norm(r1 - r0) / np.linalg.norm(b1 - b0); s.g = V(gx, s.l, gz)
    def __call__(s, q): return ((q - s.b) @ s.B * s.g) @ s.C.T + s.r
    def t(s, q, b1): a = b1 - s.b; return (q - s.b) @ a / (a @ a)
bS, bE, bW, bH = V(.165, 1.372, .02), V(.318, 1.147, .03), V(.402, .935, 0), V(.415, .72, -.02)
bHip, bK, bA = V(.078, .86, -.008), V(.087, .487, -.008), V(.102, .085, .002)
R = {k[5:]: J[k] for k in J if k.startswith('Right')}
def torso(q): return np.c_[q[:, 0] * 4.9, (q[:, 1] - .86) * 3.93 - 1.0, (q[:, 2] + .012) * 4.0 + .05]
def headm(q): return np.c_[q[:, 0] * 3.25 * 1.17, 2.446 - (1.794 - q[:, 1]) * 3.25, (q[:, 2] + .03) * 3.25 + .02]
def fit():
    aU = Seg(bS, bE, R['Shoulder'], R['Elbow'], 4.7, 4.7); aL = Seg(bE, bW, R['Elbow'], R['Wrist'], 4.6, 4.5)
    aH = Seg(bW, bH, R['Wrist'], R['Wrist'] + V(-.02, -.7, -.06), 4.3, 4.0, 3.45)
    lU = Seg(bHip, bK, R['Hip'], R['Knee'], 4.75, 4.3); lL = Seg(bK, bA, R['Knee'], R['Ankle'], 4.9, 4.4)
    def foot(q): return np.c_[(q[:, 0] - bA[0]) * 4.0 + R['Ankle'][0] - .01, (q[:, 1]) * 3.67 + SOLE, (q[:, 2] - bA[2]) * 4.25 + R['Ankle'][2] - .02]
    wArm = harmonic(arm, ~(arm | sho | leg) | (sho & (Q[:, 0] < .135)) | leg); wLeg = harmonic(leg & (Q[:, 1] < .80), ~(leg | pel) | (pel & (Q[:, 1] > .93)))
    wHead = harmonic(head & (Q[:, 1] > 1.50), ~(head | neck))
    tE = (Q - bE) @ (bW - bS) / np.linalg.norm(bW - bS); tW = (Q - bW) @ (bH - bE) / np.linalg.norm(bH - bE)
    e, w = ss(-.05, .05, tE), ss(-.03, .03, tW); k, a = ss(.06, -.06, Q[:, 1] - bK[1]), ss(.045, -.03, Q[:, 1] - bA[1])
    armP = aU(Q) * ((1 - e) * (1 - w))[:, None] + aL(Q) * (e * (1 - w))[:, None] + aH(Q) * w[:, None]
    legP = lU(Q) * ((1 - k) * (1 - a))[:, None] + lL(Q) * (k * (1 - a))[:, None] + foot(Q) * a[:, None]
    base = torso(Q) * (1 - wHead)[:, None] + headm(Q) * wHead[:, None]
    X = base * (1 - wArm - wLeg)[:, None] + armP * wArm[:, None] + legP * wLeg[:, None]
    return X * np.c_[side, np.ones(n), np.ones(n)], dict(arm=wArm, leg=wLeg, head=wHead)
def eyes():
    out = []
    for k in ('eyeL', 'eyeR'):
        e = d[k + '_v'].copy(); e[:, 0] += 0.2703433334827423; e = np.c_[-e[:, 0], e[:, 2], e[:, 1]]; out.append((headm(e), d[k + '_f']))
    return out
if __name__ == '__main__':
    X, W = fit(); np.savez_compressed('w/body.npz', v=X, f=F, fs=FS, **{'w_' + k: x for k, x in W.items()})
    print(X.min(0).round(3), X.max(0).round(3))
    out = {'v': X, 'f': F}
    es = eyes(); out['ev'] = np.concatenate([e[0] for e in es]); out['ef'] = np.concatenate([es[0][1], es[1][1] + len(es[0][0])])
    np.savez('w/clay.npz', **out)
