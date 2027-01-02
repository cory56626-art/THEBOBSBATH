# the film of each of them, out of the pictures reel.py has drawn: how an old tape looks, twelve to a sheet, how bright each of them is, and what there is to hear.
#   python reel_pack.py DIR            makes DIR/sheets/KIND_NN.png        (then tools/upload_reels.py)
#   python reel_pack.py DIR module     writes src/shared/Reels.luau: needs assets/reels.json (the ids) for the pictures
import sys, os, json, glob, math, numpy as np; from PIL import Image, ImageFilter
D = os.path.abspath(sys.argv[1]); HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); W, H, FPS, N = 341, 256, 12, 12
# which shots, in this order, and from which picture to which.  gain: a small camera turns itself up in the dark
FILMS = dict(him=[('r1', 0, 99), ('r3', 0, 99), ('r2', 0, 101), ('r4', 0, 92)], still=[('s1', 0, 143), ('s3', 0, 96), ('s2', 0, 99)], friend=[('f1', 0, 83), ('f2', 0, 89), ('f3', 0, 95)])
CUT = 3                                                                # pictures of nothing but noise between two shots
LEAD = 1.6                                                             # as in Films.luau
E_ = json.load(open(f'{D}/edit.json')) if os.path.exists(f'{D}/edit.json') else {}
rnd = np.random.default_rng(5)
def noise(h, w, k): return np.asarray(Image.fromarray((rnd.random((h, max(1, w // k))) * 255).astype(np.uint8)).resize((w, h), Image.BILINEAR), float) / 255 - .5      # smeared along the line
def tear(a, hard):
    o = a.copy(); y = rnd.integers(0, H)
    for k in range(int(6 + 26 * hard)):
        r = (y + k) % H; o[r] = np.roll(o[r], int(rnd.normal(0, 26 * hard)), 0); o[r] = o[r] * .7 + .3 * (rnd.random((W, 1)) > .6)
    return o
def vhs(im, t, gain, wild):
    a = np.asarray(im, float) / 255; y = a @ [.299, .587, .114]; c = a - y[..., None]
    c = np.stack([np.asarray(Image.fromarray(((c[..., k] + .5) * 255).clip(0, 255).astype(np.uint8)).resize((W // 6, H // 2), Image.BILINEAR).resize((W, H), Image.BILINEAR), float) / 255 - .5 for k in range(3)], -1); c = np.roll(c, 3, 1)      # the colours are much coarser, and late
    y = np.asarray(Image.fromarray((y * 255).astype(np.uint8)).resize((240, H), Image.BILINEAR).resize((W, H), Image.BICUBIC), float) / 255; e = y - np.roll(y, 2, 1); y = y + .28 * e                      # soft, with a hard edge drawn round everything
    y = y * gain; y = 1 - np.exp(-y * 1.9) if gain > 1 else y; y = .035 + .93 * y
    a = y[..., None] + c * .9 * (1 + .4 * (gain - 1))
    a += (noise(H, W, 4) * (.07 + .07 * max(0, gain - 1)) + noise(H, W, 40) * .03)[..., None]; a[:, :, 2] += noise(H, W, 12) * .05; a[:, :, 0] += noise(H, W, 12) * .04
    w = np.sin(np.arange(H) / 31 + t * 3.1) * .6 + np.sin(np.arange(H) / 7 + t * 9) * .25; a = a[np.arange(H)[:, None], (np.arange(W)[None] + np.round(w)[:, None].astype(int)) % W]
    b = H - 7; a[b:] = np.roll(a[b:], int(rnd.integers(4, 30)), 1) * .6 + .4 * rnd.random((7, W // 3 + 1, 1)).repeat(3, 1)[:, :W]                                         # the head switches over, at the bottom
    a[::2] *= .965
    if rnd.random() < .12: r = rnd.integers(0, H); x = rnd.integers(0, W - 90); a[r, x:x + rnd.integers(20, 90)] = .9
    if wild > 0: a = tear(a, wild)
    return a.clip(0, 1)
def snow(): a = .12 + .6 * np.asarray(Image.fromarray((rnd.random((H, W // 2 + 1)) * 255).astype(np.uint8)).resize((W, H), Image.BILINEAR), float) / 255; return tear(np.stack([a] * 3, -1) * [.96, .98, 1.04], 1)
def length(s, a, b): return min(b, len(json.load(open(f'{D}/{s}.json'))['shots'][0]['frames'])) - a
def shots(kind): return [(s, *E_.get(s, [a, b])) for s, a, b in FILMS[kind]]
if len(sys.argv) < 3:
    os.makedirs(f'{D}/sheets', exist_ok=True); glow = {}
    for kind in FILMS:
        if os.environ.get('ONLY', kind) != kind: continue
        out = []
        for k, (s, a, b) in enumerate(shots(kind)):
            n = length(s, a, b); F = [Image.open(f'{D}/f_{s}/{i:04d}.jpg').convert('RGB') for i in range(a, a + n)]
            if k: out += [snow() for _ in range(CUT)]
            g = 1
            for i, f in enumerate(F):
                m = float(np.percentile(np.asarray(f.convert('L'), float) / 255, 72)); want = min(3.4, max(1, .30 / max(.02, m))); g = want if i == 0 else g + (want - g) * .12                                      # it takes a moment to find out how dark it is
                out.append(vhs(f, i / FPS, g, .9 if i < 2 and k else .25 if rnd.random() < .012 else 0))
        glow[kind] = ''.join(str(int(round(min(1, float(x.mean()) / .55) * 9))) for x in out)
        for i in range(0, len(out), N):
            s = np.zeros((1024, 1024, 3))
            for j, x in enumerate(out[i:i + N]): s[j // 3 * H:j // 3 * H + H, j % 3 * W:j % 3 * W + W] = x
            Image.fromarray((s * 255).astype(np.uint8)).save(f'{D}/sheets/{kind}_{i // N:02d}.png')
        print(kind, len(out), 'pictures', len(range(0, len(out), N)), 'sheets', len(out) / FPS, 's')
    old = json.load(open(f'{D}/glow.json')) if os.path.exists(f'{D}/glow.json') else {}; old.update(glow); json.dump(old, open(f'{D}/glow.json', 'w'))
else:
    ids = json.load(open(HERE + '/assets/reels.json')); glow = json.load(open(f'{D}/glow.json')); r = lambda x: ('%.3f' % x).rstrip('0').rstrip('.') or '0'
    L = ['--!strict', '-- made by tools/reel_pack.py: the films of shared Films.  sheets: their pictures, twelve on each.  glow: how bright each picture is, 0 to 9.', '-- cues: what there is to hear: which, from where in it, how fast, from when, until when, round and round or not, and when it is how loud', 'type Cue = { any }', 'return {']
    for kind in FILMS:
        t0, cues = LEAD, []
        for k, (s, a, b) in enumerate(shots(kind)):
            n = length(s, a, b); long = n / FPS; t0 += CUT / FPS if k else 0
            for q in json.load(open(f'{D}/{s}.json'))['shots'][0]['sounds']:
                on, off = max(q['t'], a / FPS), min(q['stop'], (a + n) / FPS)
                K = [(t, v) for t, v in q['keys'] if on - 1e-6 <= t <= off + 1e-6]
                if off - on < .05 or not K or max(v for _, v in K) < .02: continue
                # only the corners of the curve
                keep = [0, len(K) - 1]; todo = [(0, len(K) - 1)]
                while todo:
                    i, j = todo.pop(); d = [abs(K[m][1] - (K[i][1] + (K[j][1] - K[i][1]) * (K[m][0] - K[i][0]) / max(1e-6, K[j][0] - K[i][0]))) for m in range(i + 1, j)]
                    if d and max(d) > max(.04, .09 * max(v for _, v in K)): m = i + 1 + int(np.argmax(d)); keep.append(m); todo += [(i, m), (m, j)]
                z = lambda t: r(t0 + t - a / FPS); cues.append('\t\t\t{ %d, %s, %s, %s, %s, %d, { %s } },' % (q['id'], r(q['from'] + (on - q['t']) * q['rate']), r(q['rate']), z(on), z(off), 1 if q['loop'] else 0, ', '.join(z(K[i][0]) + ', ' + r(K[i][1]) for i in sorted(set(keep)))))
            t0 += long
        L += ['\t%s = {' % kind, '\t\tsheets = { %s },' % ', '.join(map(str, ids.get(kind, []))), '\t\tglow = "%s",' % glow[kind], '\t\tcues = {'] + cues + ['\t\t} :: { Cue },', '\t},']
        print(kind, len(cues), 'sounds', round(t0, 1), 's', len(ids.get(kind, [])), 'sheets')
    open(HERE + '/src/shared/Reels.luau', 'w').write('\n'.join(L) + '\n} :: { [string]: { sheets: { number }, glow: string, cues: { Cue } } }\n')
