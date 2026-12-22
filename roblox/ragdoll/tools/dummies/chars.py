"""The characters: what each one is built from and how it is painted. chars.py <name...>"""
import numpy as np, sys, os
sys.path[:0] = [__import__('os').path.dirname(__import__('os').path.abspath(__file__))]
from field import *; from rig import J, V, SOLE; import kit as K, head as H, factory as X_; from kit import R, ss; from factory import solid, Piece, noise, fbm, hexc, unit
from PIL import Image, ImageDraw, ImageFont; from scipy.ndimage import gaussian_filter
FONT = os.environ.get('DUMMY_FONTS', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts')); MIR = V(-1, 1, 1)
def text(lines, font='BlackOpsOne.ttf', px=96, gap=1.12):
    """white-on-nothing coverage picture of some words, and its width over height"""
    path = next((os.path.join(r, f) for r, _, fs in os.walk(FONT) for f in fs if f == font), None); ft = ImageFont.truetype(path, px) if path else ImageFont.load_default(px); L = lines.split('\n'); bx = [ft.getbbox(l) for l in L]
    w = max(b[2] for b in bx) + 8; h = int(px * gap * len(L)) + 8; im = Image.new('L', (w, h)); d = ImageDraw.Draw(im); [d.text(((w - b[2]) / 2, 4 + i * px * gap), l, 255, ft) for i, (l, b) in enumerate(zip(L, bx))]; bb = im.getbbox(); im = im.crop((bb[0] - 4, bb[1] - 4, bb[2] + 4, bb[3] + 4)); return np.asarray(im, np.float32) / 255
line = lambda d, w: np.exp(-(d / w) ** 2)
# ------------------------------------------------------------------ the dummy underneath everyone
def body(k, bolts=True, waist=True):
    """vinyl shells over a rubber core, steel pivots, trainers"""
    g, M, S = k.g, k.M, k.S; c = k.c; rib = np.where(np.abs(c['Y']) < .3, .020 * np.cos(2 * np.pi * c['Y'] / .108), 0)
    Z = np.minimum.reduce([k.zone('E', .125), k.zone('W', .040), k.zone('S', .016), k.zone('K', .135), k.zone('A', .055), k.zone('Y', .150)]).astype(np.float32); lip = .015 * np.exp(-((Z - .035) / .028) ** 2)
    skin = smax(S - lip, -Z, .035); core = gaussian_filter(S, 2.2) + .058 + rib; core = np.where(k.arm & (g.y < -.8), core + .03, core)
    q = np.sqrt((g.x / 1.06) ** 2 + (g.z - .035) ** 2); S1 = gaussian_filter(S, 2.0); skin = smax(skin, -smax(q - .300, .9 - g.y, .02), .03); skin = smax(skin, g.y - 1.52, .02)
    skin = smin(skin, np.where(g.y > .9, np.sqrt((q - .312) ** 2 + (S1 + .012) ** 2) - .040, 1), .04); core = np.where(q < .7, smax(core, g.y - 1.16, .03), core)
    neck = smax(q - (.222 + .024 * np.cos(2 * np.pi * (g.y - 1.2) / .104)), np.abs(g.y - 1.32) - .27, .02); core = np.minimum(core, neck); steel = k.far
    if bolts:
        for p, r, half in ((R['Elbow'], .088, .044), (R['Knee'], .118, .050)):
            for sg in (1, -1):
                ax = V(1, 0, 0); t = np.linspace(0, .9, 180); d = t[np.argmax(g.sample(S, p + t[:, None] * ax * sg) > 0)]; cc = p + ax * sg * (d - .038); steel = np.minimum(steel, disc(M, cc, ax, r, half)); steel = np.minimum(steel, disc(M, cc + ax * sg * half, ax, r * .52, .018))
        steel = np.minimum(steel, np.where(k.near(R['Wrist'], .4) & k.arm, smax(S + .020, np.abs(c['W']) - .026, .01), k.far))
    ft = g.y > -3.22; skin, core = np.where(ft, smax(skin, -(steel - .013), .012), 9), np.where(g.y > -3.36, core, 9)
    return dict(skin=skin, rubber=core, steel=steel, shoe=k.shoe(), sole=k.sole())
def headpieces(cap='cap', brows=True, tri=(1750, 330, 80)):
    g = H.grid(); F = H.head_fields(g); face = {'skin': F['head']}
    if cap: face[cap] = F['cap']
    g.base = F['base']; ps = [solid('head', g, face, tri[0], bone='Head', room=1.45), solid('jaw', g, {'skin': F['jaw']}, tri[1], bone='Jaw', room=1.45)]
    if brows: ps.append(solid('brow', g, {'brow': F['brow']}, tri[2] * 2, bone='Brow'))
    def two(nm, mat, bone, fn, **k):
        v, f = [], []; n = 0
        for c in (H.EYE, H.EYE * MIR): a, b = fn(c); b = H.fix(a, b, c); sg = np.sign(c[0]); a[:, 0] = sg * np.maximum(a[:, 0] * sg, .002); v.append(a); f.append(b + n); n += len(a)
        ps.append(Piece(nm, np.concatenate(v), np.concatenate(f), mat=mat, bone=bone, **k))
    two('eye', 'eye', 'Eye', lambda c: H.eye(c, nu=10, nv=6), room=1.8); two('lid', 'skin', 'Lid', lambda c: H.lid(c, H.EYE_R + .004, .013, H.LID['up'], 10, 4)); two('low', 'skin', 'Low', lambda c: H.lid(c, H.EYE_R + .004, .013, H.LID['low'], 10, 3))
    tv, tf = H.teeth(1.572, 1.672, n=10); ps.append(Piece('teeth', tv, H.fix(tv, tf, V(0, 1.62, 0)), mat='tooth', bone='Head')); tv, tf = H.teeth(1.500, 1.585, z0=-.365, half=.120, n=8, t=.03); ps.append(Piece('teeth2', tv, H.fix(tv, tf, V(0, 1.54, 0)), mat='tooth', bone='Jaw'))
    v, f = H.sphere_cap(V(0, 0, 0), 1, (10, 170), 88, 8, 6); v = v * [.092, .034, .13] + [0, 1.515, -.215]; ps.append(Piece('tongue', v, H.fix(v, f, V(0, 1.45, -.215)), mat='tongue', bone='Jaw')); return ps
# ------------------------------------------------------------------ shared paint
def wear(X, on, seed=0, amount=1., dark='#1a1510'):
    """soft shade in the creases, scuffs, and grime toward the feet"""
    p = X.p; n1 = fbm(p, .55, 4, seed); low = ss(-1.2, -3.6, X.y); face = X.on('head', 'jaw', 'lid', 'low') & (X.z < -.15) & (X.y < 2.3); X.put(on * np.clip((1 - X.ao) * np.where(face, .30, .85), 0, .75), dark); X.put(on * np.clip(ss(.10, .55, n1 + .25 * low) * (.10 + .30 * low) * amount, 0, .5), '#4a3f30', rough=.75)
    q = p * [1, .22, 1] + fbm(p, .4, 2, seed + 3)[:, None] * .05; scr = ss(.80, .93, noise(q, .035, seed + 9)) * ss(.05, .35, noise(p, .5, seed + 5)); X.put(on * scr * .5 * amount, '#efe9da', rough=.7)
def marker(X, c, right, up, r, on, a='#111113', b='#f4f1e6', ring=True, **k):
    u, v, ok = X.flat(c, right, up, **k); d = np.hypot(u, v); w = ok & on; sm = .006; disc_ = ss(r + sm, r - sm, d) * w
    X.put(disc_, b, rough=.45); quad = np.tanh(u / sm) * np.tanh(v / sm); X.put(disc_ * ss(-.5, .5, quad), a, rough=.45)
    if ring: X.put(ss(sm * 1.6, 0, np.abs(d - r * 1.0) - r * .06) * w, a, rough=.45)
def eyes(X, iris='#3f86a8', white='#f3f0e8', r=.054, on=None):
    e = X.m('eye') if on is None else on; X.put(e, white, rough=.12); c = np.where(X.x[:, None] >= 0, H.EYE, H.EYE * MIR).astype(np.float32); d = unit(X.p - c); ang = np.arccos(np.clip(-d[:, 2], -1, 1)) * H.EYE_R; th = np.arctan2(d[:, 1], d[:, 0])
    X.put(e * ss(.06, .20, ang) * .35, '#c9988a'); X.put(e * ss(r + .007, r, ang), '#1d2a33'); X.put(e * ss(r - .003, r - .010, ang), hexc(iris)[None] * (.75 + .35 * np.abs(np.sin(th * 11 + 3 * np.sin(th * 5))))[:, None] * (1.25 - .5 * (ang / r))[:, None]); X.put(e * ss(.027, .023, ang), '#050506')
    hx = c + V(-.030, .036, 0).astype(np.float32); X.put(e * (X.z < H.EYE[2]) * ss(.017, .012, np.hypot(X.x - hx[:, 0], X.y - hx[:, 1])), '#ffffff', rough=.05)
def mouth(X, g):
    inside = X.on('head', 'jaw') & (g.sample(g.base, X.p) < -.022) & (X.z < .02) & (X.ax < .185); X.put(inside, '#2a0d0c', rough=.6); X.put(X.m('tongue'), '#b04a48', rough=.35); X.put(X.m('tooth'), '#efe8d2', rough=.25)
    t = X.m('tooth'); X.put(t * line(np.mod(X.x + .5 * .036, .036) - .018, .0022) * .8, '#8d8468')
def eyelids(X):
    """a lash line on the edge that closes, a soft fold above it"""
    c = np.where(X.x[:, None] >= 0, H.EYE, H.EYE * MIR).astype(np.float32); d = X.p - c; el = np.degrees(np.arctan2(d[:, 1], -d[:, 2])); u, lo = X.on('lid'), X.on('low'); a, b = H.LID['up'][0], H.LID['low'][0]
    X.put(u * line(el - a - 26, 5) * .35, '#000000'); X.put(u * ss(a + 9, a + 6, el), '#141012', rough=.6); X.put(lo * ss(b - 6, b - 3.5, el) * .7, '#2a1c1a', rough=.6)
def face_paint(X, brow='#151517', lip=None):
    g = next(q.g for q in X.src if q.name == 'head'); X.put(X.m('brow'), brow, rough=.85); eyes(X); mouth(X, g); eyelids(X); l = X.on('head', 'jaw') * line(X.y - (1.592 + .95 * X.x ** 2), .028) * ss(.17, .12, X.ax) * (X.z < -.25)
    if lip: X.put(l * .55, lip, rough=.35)
def shoes(X, top='#23242a', sole='#e9e6dd', lace='#f2efe6', stripe=None):
    s, b = X.m('shoe'), X.m('sole'); X.put(s, top, rough=.7); X.put(b, sole, rough=.7); u = X.ax - R['Ankle'][0]; toe = ss(-.44, -.50, X.z + .10 * (np.abs(u) / .2) ** 2); X.put(s * toe, sole, rough=.55)
    tongue = (X.n[:, 1] > .25) * (X.z < -.10) * ss(.085, .070, np.abs(u - .01)) * ss(-.46, -.42, X.z) * (X.y > -3.55); X.put(s * tongue, np.array(hexc(top)) * .6); X.put(s * tongue * ss(.0, .35, np.cos(2 * np.pi * (X.z + X.y * .7) / .066)), lace, rough=.8)
    if stripe: X.put(s * (np.abs(X.n[:, 0]) > .5) * ss(.028, .020, np.abs(X.z + .06 + (X.y + 3.4) * .7)) * (X.y > -3.53), stripe)
    X.put(b * line(X.y - (SOLE + .075), .008) * .7, '#8e8a80'); X.put((s | b) * ss(-3.45, -3.64, X.y) * .35 * (.6 + .6 * fbm(X.p, .2, 3, 2)), '#4b4030')
def rubber_steel(X):
    r, s = X.m('rubber'), X.m('steel'); X.put(r, '#1a1a1d', rough=.72); X.put(r * ss(-.004, .012, X.h) * .35, '#3a3a40'); X.put(r * np.clip((1 - X.ao) * .7, 0, .6), '#050506'); X.put(s, '#a9aeb5', rough=.34, metal=1.); X.put(s * np.clip(1 - X.ao, 0, .7), '#2a2620', rough=.7, metal=.3)
def rib_bump(X, p):
    """ribs of the rubber sleeves"""
    j = K.joints(np.abs(p[:, 0]), p[:, 1], p[:, 2]); r = X.m('rubber') * 1.; y = p[:, 1]; out = 0
    for k, per, amp, ok in (('E', .070, .013, (y > -.30) & (y < .60)), ('K', .078, .014, (y < -1.8) & (y > -2.5)), ('A', .055, .009, y < -3.05), ('S', .06, .006, (y > .36) & (y < 1.4) & (np.abs(p[:, 0]) > .5) & (np.abs(j['E']) > .3))): out = out + ok * (np.abs(j[k]) < .22) * amp * np.cos(2 * np.pi * j[k] / per)
    return r * out
def vinyl_lines(p):
    """mould and panel seams of the bare dummy: distance to the nearest one, body and head apart"""
    x, y, z = p.T; ax = np.abs(x); j = K.joints(ax, y, z); tor = (y > -.42) & (y < 1.25) & (ax < .74); d = np.full(len(p), 9., np.float32)
    f = lambda m, q: np.where(m, np.minimum(d, np.abs(q)), d); d = f(tor & (z < 0) & (y < 1.02), x); d = f(tor & (z < 0), y - .30 - .35 * ax ** 2); d = f(tor & (z > 0) & (y > .1), y - .52 + .2 * ax); d = f((y > -.42) & (y < .9) & (ax < .80) & (ax > .45), z - .03)
    leg = (y < -1.1) & (y > -3.2) & (ax < .78); d = f(leg & (ax > R['Knee'][0]), z - .02); d = f(leg & (ax < R['Knee'][0]), z - .02); am = (ax > .82) & (y < .95) & (y > -.68); d = f(am, z - (.05 - .06 * (1 - y) * .5)); h = np.full(len(p), 9., np.float32); hd = y > 1.42
    h = np.where(hd & (z > -.33), np.abs(y - 2.165 - .10 * (z + .1)), h); h = np.where(hd & (y < 2.16) & (z > .1), np.minimum(h, ax), h); return d, h
# ------------------------------------------------------------------ 1. the crash-test dummy
def crash(k):
    L = body(k); ps = [solid('body', k.g, L, 3300, soft=K.STIFF)] + headpieces()
    def bump(X, p):
        s = X.m('skin'); d, h = vinyl_lines(p); b, hd = X.on('body') & s, X.on('head', 'jaw') & s; return rib_bump(X, p) - b * .009 * line(d, .009) - hd * .008 * line(h, .008) + s * .0011 * noise(p, .035, 1) + X.m('sole') * .006 * np.sign(np.cos(2 * np.pi * p[:, 2] / .07)) * (p[:, 1] < SOLE + .05)
    def paint(X):
        X.src = ps; s = X.m('skin'); X.tint(s, .40); rubber_steel(X); d, h = vinyl_lines(X.p); b, hd = X.on('body') & s, X.on('head', 'jaw', 'lid', 'low') & s; X.put(b * line(d, .008) * .75, '#15120d', rough=.8); X.put((X.on('head') & s) * line(h, .007) * .75, '#15120d', rough=.8); 
        f, bk = dict(face=(0, 0, -1)), dict(face=(0, 0, 1)); marker(X, (0, .70, -.45), (-1, 0, 0), (0, 1, 0), .200, b, **f)
        ink = '#17171a'; T = text('CS7-014'); X.put(X.decal(T, (0, .385, -.45), (-1, 0, 0), (0, 1, 0), .46, .115, b, **f) * .92, ink); T = text('SITE 7 IMPACT LAB\nDO NOT HUG'); X.put(X.decal(T, (0, .02, -.45), (-1, 0, 0), (0, 1, 0), .62, .125, b, **f) * .85, ink)
        X.put(X.decal(text('CRASH\nSITE 7'), (0, .80, .5), (1, 0, 0), (0, 1, 0), .74, .40, b, **bk) * .92, ink); X.put(X.decal(text('IF FOUND, PLEASE\nTHROW BACK'), (0, .30, .5), (1, 0, 0), (0, 1, 0), .60, .135, b, **bk) * .85, ink); X.put(X.decal(text('07'), (0, 2.02, .5), (1, 0, 0), (0, 1, 0), .30, .25, hd, **bk) * .9, ink)
        for sg in (1, -1):
            m = V(sg, 1, 1); out = (sg, 0, 0); o = dict(face=out, lean=.35); rt = (0, 0, 1) if sg > 0 else (0, 0, -1); rt = (0, 0, sg); marker(X, V(1.02, .72, .02) * m, rt, (0, 1, 0), .095, b, **o); marker(X, V(.70, -1.42, .02) * m, rt, (0, 1, 0), .120, b, **o)
            marker(X, V(.345, -2.42, -.25) * m, (-1, 0, 0), (0, 1, 0), .085, b, face=(0, 0, -1)); X.put(X.decal(text('L' if sg < 0 else 'R'), V(.345, -1.42, -.3) * m, (-1, 0, 0), (0, 1, 0), .12, .15, b, face=(0, 0, -1)) * .9, ink)
            cp = X.m('cap') & (np.sign(X.x) == sg); X.put(cp, '#26262b', rough=.55); marker(X, V(.45, 1.895, .07) * m, rt, (0, 1, 0), .108, cp, a='#111113', b='#f2b81d', face=out, lean=.6); X.put(cp * (np.hypot(X.y - 1.895, X.z - .07) < .043), '#a9aeb5', rough=.3, metal=1.)
        tb = X.on('head') & s & (X.z > -.1); wear(X, s, 1); shoes(X); face_paint(X, lip='#7a2f22')
    return ps, paint, bump, dict(size=2048, soft=K.STIFF)
CHARS = dict(crash=crash)
if __name__ == '__main__':
    k = K.Kit()
    for nm in sys.argv[1:]: ps, paint, bump, o = CHARS[nm](k); X_.build(nm, ps, paint, bump, **o)
