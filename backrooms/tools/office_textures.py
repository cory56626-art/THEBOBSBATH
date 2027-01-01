# the one picture everything in the office wears (office_shapes.py): patches of plain material, and the few things with something printed on them.  Nothing bought or borrowed.
# python office_textures.py OUTDIR : office.png
import sys, os, math, numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
N = 1024; rnd = np.random.default_rng(5)
# 8 patches to a row, 128 pixels each: what a shape is painted with (PATCH in office_shapes.py)
PLAIN = dict(laminate=(178, 164, 142), plastic=(52, 52, 54), black=(20, 20, 21), beige=(192, 186, 168), steel=(126, 130, 134), chrome=(196, 198, 200), cloth=(58, 64, 74), putty=(152, 148, 134),
    white=(224, 225, 221), card=(160, 126, 86), leaf=(92, 84, 48), pot=(84, 66, 56), glass=(22, 25, 27), seat=(112, 62, 48), water=(158, 186, 198), tile=(206, 202, 190))
NAMES = list(PLAIN)
def soft(h, w, cells, amp):
    a = rnd.normal(0, 1, (cells + 1, cells + 1)); im = Image.fromarray(((a - a.min()) / (a.max() - a.min()) * 255).astype('u1')).resize((w, h), Image.BICUBIC)
    return (np.asarray(im, float) / 255 - .5) * 2 * amp
def draw():
    A = np.zeros((N, N, 3))
    for k, n in enumerate(NAMES):
        x, y = k % 8 * 128, k // 8 * 128; c = np.array(PLAIN[n], float); q = soft(128, 128, 5, .05) + soft(128, 128, 14, .03) + rnd.normal(0, .012, (128, 128))
        if n in ('laminate', 'card'): q += soft(128, 128, 40, .02) + np.repeat(rnd.normal(0, .018, (128, 1)), 128, 1)
        if n in ('cloth', 'seat'): q += rnd.normal(0, .05, (128, 128))
        if n in ('white', 'beige', 'putty'): q -= np.clip(soft(128, 128, 4, .12), 0, 1) * .6       # grime of twenty years
        A[y:y + 128, x:x + 128] = np.clip(c * (1 + q[..., None]), 0, 255)
    im = Image.fromarray(A.astype('u1')); d = ImageDraw.Draw(im)
    F = lambda s: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', s)
    # KEYS 0 256 512 170
    d.rectangle((0, 256, 511, 425), fill=(176, 170, 152))
    for r, (n, off) in enumerate(((15, 0), (14, 6), (13, 12), (12, 20))):
        for k in range(n): x = 10 + off + k * 24; d.rounded_rectangle((x, 268 + r * 30, x + 20, 268 + r * 30 + 25), 3, fill=(206, 201, 186) if (r, k) not in ((1, 3), (2, 7), (0, 11)) else (120, 114, 100), outline=(140, 135, 120))
    d.rounded_rectangle((90, 390, 262, 414), 3, fill=(206, 201, 186), outline=(140, 135, 120))
    for r in range(5):
        for k in range(4): x = 400 + k * 26; d.rounded_rectangle((x, 268 + r * 29, x + 22, 268 + r * 29 + 24), 3, fill=(196, 190, 174), outline=(140, 135, 120))
    # PHONE 512 256 128 128: the buttons
    d.rectangle((512, 256, 639, 383), fill=(40, 40, 42))
    for r in range(4):
        for k in range(3): x = 530 + k * 26; d.rounded_rectangle((x, 268 + r * 26, x + 20, 268 + r * 26 + 18), 3, fill=(176, 176, 172))
    d.rectangle((610, 268, 630, 300), fill=(90, 98, 84))
    # CLOCK 640 256 256 256
    d.rectangle((640, 256, 895, 511), fill=(222, 220, 210)); c = (768, 384)
    for k in range(60):
        a = k * math.pi / 30; r0 = 98 if k % 5 else 90; d.line([(c[0] + math.sin(a) * r0, c[1] - math.cos(a) * r0), (c[0] + math.sin(a) * 110, c[1] - math.cos(a) * 110)], fill=(30, 30, 30), width=2 if k % 5 else 6)
    # the numbers run the wrong way round
    for k in range(1, 13): a = -k * math.pi / 6; d.text((c[0] + math.sin(a) * 74, c[1] - math.cos(a) * 74), str(k), font=F(22), fill=(28, 28, 28), anchor='mm')
    d.line([c, (c[0] - 40, c[1] - 24)], fill=(18, 18, 18), width=8); d.line([c, (c[0] + 22, c[1] - 78)], fill=(18, 18, 18), width=5); d.ellipse((c[0] - 6, c[1] - 6, c[0] + 6, c[1] + 6), fill=(18, 18, 18))
    # EXIT 896 256 128 64: an arrow to both sides
    d.rectangle((896, 256, 1023, 319), fill=(22, 120, 62)); d.text((960, 288), 'EXIT', font=F(30), fill=(226, 244, 230), anchor='mm')
    for g in (-1, 1): d.polygon([(960 + g * 58, 288), (960 + g * 48, 280), (960 + g * 48, 296)], fill=(226, 244, 230))
    # DRAWER LABEL 896 320 128 64
    d.rectangle((896, 320, 1023, 383), fill=(214, 206, 180))
    for k in range(3): d.line([(908, 336 + k * 14), (908 + [90, 70, 40][k], 336 + k * 14 + rnd.integers(-2, 3))], fill=(60, 64, 90), width=3)
    # PAPER 0 448 256 320 and 256 448 256 320: two printed sheets that say the same line over and over
    for s in (0, 1):
        x0, y0 = s * 256, 448; d.rectangle((x0, y0, x0 + 255, y0 + 319), fill=(228, 226, 216))
        for k in range(24):
            y = y0 + 26 + k * 12; w = x0 + 24
            for _ in range(9 if s == 0 else 6):
                l = [22, 9, 31, 14, 26, 11, 18, 24, 12][_]; d.rectangle((w, y, w + l, y + 4), fill=(96, 96, 98)); w += l + 6
                if w > x0 + 226: break
    # VENDING 512 512 256 512: rows of bottles behind glass, lit
    d.rectangle((512, 512, 767, 1023), fill=(206, 214, 210)); d.rectangle((524, 524, 704, 900), fill=(236, 242, 236)); d.rectangle((716, 540, 756, 760), fill=(60, 64, 66))
    for r in range(5):
        y = 524 + r * 75; d.rectangle((524, y + 68, 704, y + 74), fill=(120, 126, 126))
        for k in range(6):
            x = 530 + k * 29
            if (r * 6 + k) % 7 in (2, 5): continue                       # sold out
            d.rounded_rectangle((x, y + 18, x + 20, y + 67), 4, fill=(226, 214, 186)); d.rectangle((x + 6, y + 8, x + 14, y + 18), fill=(190, 176, 140)); d.rectangle((x, y + 34, x + 20, y + 52), fill=(150, 104, 62))
    d.rectangle((722, 552, 750, 580), fill=(120, 210, 150))
    for r in range(4):
        for k in range(3): d.rectangle((722 + k * 10, 600 + r * 14, 729 + k * 10, 609 + r * 14), fill=(190, 192, 190))
    d.rectangle((530, 930, 700, 1000), fill=(26, 28, 30)); d.rectangle((536, 936, 694, 950), fill=(70, 74, 76))
    # BOARD 768 512 256 192: somebody has wiped it, not very well
    b = Image.new('RGB', (256, 192), (226, 228, 226)); q = ImageDraw.Draw(b)
    for k in range(9): y = 24 + k * 17; q.line([(20 + 3 * math.sin(i * .5 + k) + i * 8, y + 4 * math.sin(i * 1.7 + k * 2)) for i in range(4 + int(rnd.integers(6, 22)))], fill=(70, 84, 130), width=2)
    for _ in range(14): x, y = rnd.integers(0, 256), rnd.integers(0, 192); q.line([(x, y), (x + rnd.integers(-90, 90), y + rnd.integers(-26, 26))], fill=(214, 217, 219), width=int(rnd.integers(10, 26)))
    b = b.filter(ImageFilter.GaussianBlur(.8)); im.paste(b, (768, 512)); d = ImageDraw.Draw(im)
    for k, (x, y, r) in enumerate(((880, 604, 34), (880, 604, 20))): d.ellipse((x - r, y - r, x + r, y + r), outline=(150, 40, 36), width=4)
    # COPIER 768 704 256 128: its buttons
    d.rectangle((768, 704, 1023, 831), fill=(86, 88, 90)); d.rectangle((790, 722, 880, 770), fill=(70, 92, 78))
    for r in range(3):
        for k in range(4): d.ellipse((900 + k * 26, 722 + r * 26, 918 + k * 26, 740 + r * 26), fill=(190, 190, 184))
    d.ellipse((800, 784, 830, 814), fill=(60, 150, 80))
    a = np.asarray(im, float); a *= 1 + rnd.normal(0, .012, a.shape[:2])[..., None]
    return Image.fromarray(np.clip(a, 0, 255).astype('u1'))
if __name__ == '__main__': draw().save(os.path.join(sys.argv[1], 'office.png')); print('office.png')
