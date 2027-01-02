# the pictures in your tapes (client Shelf): a video tape with an empty label, and one still of each of them, off its own film.   python shelf_pictures.py DIR OUT     (DIR: as in reel_pack.py)
import sys, os, numpy as np; from PIL import Image, ImageDraw, ImageFilter
D, O = map(os.path.abspath, sys.argv[1:3]); os.makedirs(O, exist_ok=True); rnd = np.random.default_rng(3); K = 3; W, H = 512 * K, 282 * K
def R(x0, y0, x1, y1): return [int(x0 * W), int(y0 * H), int(x1 * W), int(y1 * H)]
def lay(im, box, r, col, edge=None, w=0): ImageDraw.Draw(im).rounded_rectangle(R(*box), r * K, fill=col, outline=edge, width=w * K)
def rough(h, w, k, a): return np.asarray(Image.fromarray((rnd.random((max(2, h // k), max(2, w // k))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255 * a - a / 2
im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); lay(im, (.004, .006, .996, .994), 9, (24, 24, 25, 255), (64, 64, 66, 255), 2); lay(im, (.014, .026, .986, .974), 7, (31, 31, 32, 255), (17, 17, 18, 255), 1)
d = ImageDraw.Draw(im)
for k in range(9): y = .55 + k * .042; d.line(R(.455, y, .545, y), fill=(18, 18, 19, 255), width=3 * K); d.line(R(.455, y + .012, .545, y + .012), fill=(52, 52, 54, 255), width=K)      # where your fingers hold it
for x0, full in ((.06, .88), (.585, .5)):                         # a window on each side, and the tape behind it
    x1 = x0 + .355; lay(im, (x0, .53, x1, .93), 8, (12, 12, 13, 255), (58, 58, 60, 255), 2); m = Image.new('L', (W, H), 0); ImageDraw.Draw(m).rounded_rectangle(R(x0 + .008, .544, x1 - .008, .916), 6 * K, fill=255)
    g = Image.new('RGBA', (W, H), (20, 18, 17, 255)); q = ImageDraw.Draw(g); cx, cy = (x0 + x1) / 2 * W, .73 * H; r = .2 * W * full
    for k in range(int(r), int(.078 * W), -2 * K): v = 30 + 9 * ((k // (2 * K)) % 3); q.ellipse((cx - k, cy - k, cx + k, cy + k), fill=(v + 12, v + 3, v - 4, 255))
    r = .078 * W; q.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(214, 211, 201, 255), outline=(150, 147, 138, 255), width=2 * K); r = .05 * W; q.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(22, 22, 23, 255))
    for k in range(6): a = k * np.pi / 3 + .3; p, n = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)]); c = np.array([cx, cy]); q.polygon([tuple(c + p * r * s + n * r * t) for s, t in ((1.05, -.16), (.62, -.11), (.62, .11), (1.05, .16))], fill=(214, 211, 201, 255))
    q.polygon([(x0 * W, .53 * H), ((x0 + .13) * W, .53 * H), ((x0 + .04) * W, .93 * H), (x0 * W, .93 * H)], fill=(58, 57, 55, 255)) if 0 else None
    im.paste(g, (0, 0), m); s = Image.new('RGBA', (W, H), (0, 0, 0, 0)); ImageDraw.Draw(s).polygon([((x0 + .05) * W, .544 * H), ((x0 + .13) * W, .544 * H), ((x0 + .07) * W, .916 * H), ((x0 - .01) * W, .916 * H)], fill=(255, 255, 255, 26)); s.putalpha(Image.fromarray(np.minimum(np.asarray(s.split()[3]), np.asarray(m)))); im = Image.alpha_composite(im, s)
# the label: paper that has gone yellow, a line to write on, a red stripe
L = Image.new('RGBA', (W, H), (0, 0, 0, 0)); q = ImageDraw.Draw(L); q.rounded_rectangle(R(.06, .075, .94, .455), 4 * K, fill=(222, 212, 184, 255)); q.rectangle(R(.06, .385, .94, .425), fill=(160, 62, 44, 255)); q.line(R(.1, .33, .9, .33), fill=(150, 142, 122, 255), width=K)
a = np.asarray(L, float).copy(); n = rough(H, W, 90 * K, 26) + rough(H, W, 14 * K, 12) + rough(H, W, 2, 9); a[..., :3] += n[..., None]; a[..., 2] -= np.abs(rough(H, W, 60 * K, 40)); L = Image.fromarray(a.clip(0, 255).astype(np.uint8)).rotate(.35, Image.BICUBIC); im = Image.alpha_composite(im, L)
a = np.asarray(im, float).copy(); a[..., :3] += (rough(H, W, 2, 13) + rough(H, W, 70 * K, 12))[..., None]
s = Image.new('L', (W, H), 0); q = ImageDraw.Draw(s)
for _ in range(46): x, y, t, l = rnd.random() * W, rnd.random() * H, rnd.normal(0, .5) + (rnd.random() < .4) * 1.3, rnd.exponential(26) * K; q.line((x, y, x + np.cos(t) * l, y + np.sin(t) * l), fill=int(rnd.integers(14, 52)), width=int(rnd.integers(1, K + 1)))
a[..., :3] += np.asarray(s, float)[..., None]; y = np.linspace(1.08, .86, H)[:, None, None]; a[..., :3] *= y
Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((512, 282), Image.LANCZOS).save(f'{O}/cassette.png')
# one picture of each, out of the sheets of its film (reel_pack.py): which sheet, and which of the twelve on it
P = dict(him=(3, 2), still=(0, 0), friend=(0, 0)); J = f'{D}/stills.json'
import json
if os.path.exists(J): P.update(json.load(open(J)))
for kind, (s, i) in P.items():
    f = f'{D}/sheets/{kind}_{s:02d}.png'
    if os.path.exists(f): x, y = i % 3 * 341, i // 3 * 256; Image.open(f).convert('RGB').crop((x + 2, y + 2, x + 339, y + 247)).resize((674, 490), Image.BICUBIC).save(f'{O}/shot_{kind}.png')
