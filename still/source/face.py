# its face: one staff photo of somebody who never existed, printed twice on the same sheet.  The second print slipped: a bit down, a bit sideways.  So there are two pairs of
# eyes right under each other and two smiles right under each other, and your own eyes keep trying to make one face out of it.
# Made here: the photo it becomes, how far every spot of it stands out (from 478 points Google's MediaPipe measured on the photo), and where the eyes and mouths are.
# python face.py PICTURES  ->  PICTURES/face.npz and face.png
import numpy as np, sys; from PIL import Image, ImageDraw; from scipy.fft import dctn, idctn; from scipy.ndimage import gaussian_filter, map_coordinates
S, CX, CY = 36., 507.5, 455.                                  # dots in one centimetre; where the middle of it is, between the upper eyes
H, W = 1210, 1024; TEETH = (360, 660)
# the prints: from which row of the photo, how far down, how far to the side, how much turned (degrees, round its own middle)
LAYERS = [dict(dy=0, dx=0, r=0, at=(512, 450)), dict(dy=100, dx=-12, r=2.2, at=(512, 452)), dict(dy=62, dx=-4, r=.6, at=(512, 590)), dict(dy=202, dx=12, r=-2.6, at=(512, 750))]
def seams(x):                                                 # the rows where one print ends and the next begins
    u = (x - 512) / 130; return [498 + 0 * x, 612 - 12 * np.minimum(np.abs(u), 1.6) ** 2, 880 - 56 * np.minimum(np.abs(u), 1.3) ** 2]
EYE = [[33, 7, 163, 144, 145, 153, 154, 155, 133, 173, 157, 158, 159, 160, 161, 246], [263, 249, 390, 373, 374, 380, 381, 382, 362, 398, 384, 385, 386, 387, 388, 466]]   # its right one, its left one
IRIS = [[468, 469, 470, 471, 472], [473, 474, 475, 476, 477]]
INNER = [78, 95, 88, 178, 87, 14, 317, 402, 318, 324, 308, 415, 310, 311, 312, 13, 82, 81, 80, 191]
OUTER = [61, 146, 91, 181, 84, 17, 314, 405, 321, 375, 291, 409, 270, 269, 267, 0, 37, 39, 40, 185]
OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109]
def back(l, x, y):                                            # a spot on the new picture -> on the photo
    c, s = np.cos(np.radians(l['r'])), np.sin(np.radians(l['r'])); X, Y = x - l['dx'] - l['at'][0], y - l['dy'] - l['at'][1]; return X * c + Y * s + l['at'][0], -X * s + Y * c + l['at'][1]
def forth(l, x, y):
    c, s = np.cos(np.radians(l['r'])), np.sin(np.radians(l['r'])); X, Y = x - l['at'][0], y - l['at'][1]; return X * c - Y * s + l['at'][0] + l['dx'], X * s + Y * c + l['at'][1] + l['dy']
def poisson(gx, gy):                                          # the picture with these steps in it
    h, w = gx.shape; d = np.zeros((h, w)); d[:, :-1] += gx[:, :-1]; d[:, 1:] -= gx[:, :-1]; d[:-1] += gy[:-1]; d[1:] -= gy[:-1]
    f = dctn(d, norm='ortho'); k = 2 * (np.cos(np.pi * np.arange(w) / w)[None] - 1) + 2 * (np.cos(np.pi * np.arange(h) / h)[:, None] - 1); k[0, 0] = 1; f /= k; f[0, 0] = 0; return idctn(f, norm='ortho')
def merge(pick, src):                                         # src: the same spot in every print.  pick: whose it is
    gx = np.zeros(src[0].shape); gy = np.zeros(src[0].shape)
    for l, s in enumerate(src): m = pick == l; a = np.zeros_like(s); a[:, :-1] = s[:, 1:] - s[:, :-1]; b = np.zeros_like(s); b[:-1] = s[1:] - s[:-1]; gx[m] = a[m]; gy[m] = b[m]
    o = poisson(gx, gy); return o + (src[0][:400] - o[:400]).mean()
def shape(L):                                                 # how far towards you every spot is (centimetres, less is nearer), smooth through the measured points
    skip = set(INNER) | set(sum(IRIS, [])); k = np.array([i for i in range(478) if i not in skip]); p = np.stack([(L[k, 0] - CX) / S, (L[k, 1] - CY) / S], -1); z = L[k, 2] / S
    U = lambda d2: np.where(d2 > 1e-12, d2 * np.log(np.maximum(d2, 1e-12)), 0); n = len(p); K = U(((p[:, None] - p[None]) ** 2).sum(-1)) + np.eye(n) * .06; Q = np.c_[np.ones(n), p]; X = np.linalg.solve(np.block([[K, Q], [Q.T, np.zeros((3, 3))]]), np.r_[z, np.zeros(3)])
    gx, gy = np.meshgrid((np.arange(0, W + 1, 8) - CX) / S, (np.arange(0, 1025, 8) - CY) / S); g = np.stack([gx.ravel(), gy.ravel()], -1); o = np.concatenate([U(((s[:, None] - p[None]) ** 2).sum(-1)) @ X[:n] + np.c_[np.ones(len(s)), s] @ X[n:] for s in np.array_split(g, 20)]).reshape(gx.shape)
    y, x = np.mgrid[:1024, :W] / 8.; return map_coordinates(o, [y, x], order=3, mode='nearest')
def calm(im):                                                 # no lamps on his forehead, and less of the photographer's light
    L = im @ [.3, .59, .11]; B = gaussian_filter(im, (24, 24, 0)); LB = B @ [.3, .59, .11]; hot = gaussian_filter(np.clip((L - LB - .025) / .10, 0, 1) * (LB > .45), 2)[..., None]; return im * (1 - hot * .8) + (B + (im - gaussian_filter(im, (3, 3, 0)))) * hot * .8
def dead(im):                                                 # no blood left in him: the purple round his eyes goes brown and black
    im = np.clip(im, 0, 1); L = (im @ [.3, .59, .11])[..., None]; red = gaussian_filter(np.clip((im[..., 0] - im[..., 1]) * 9 - .5, 0, 1) * (L[..., 0] < .5), 3)[..., None]; c = L * [1.03, .99, .93]; im = im * .55 + c * .45; return im * (1 - red * .8) + np.minimum(L, .5) ** 1.25 * [.92, .78, .70] * red * .8
def make(pics):
    im = np.asarray(Image.open(pics + '/staff.png').convert('RGB'), float) / 255; L = np.load(pics + '/staff.npy'); im = dead(calm(im)); Z = shape(L); y, x = np.mgrid[:H, :W].astype(float); pick = sum((y > s).astype(int) for s in seams(x)); src = []; dep = []
    for l in LAYERS: u, v = back(l, x, y); src.append(np.stack([map_coordinates(im[..., i], [v, u], order=3, mode='nearest') for i in range(3)], -1)); dep.append(map_coordinates(Z, [v, u], order=1, mode='nearest'))
    pic = np.stack([merge(pick, [np.log(np.clip(s[..., i], .012, 1)) for s in src]) for i in range(3)], -1); pic = np.clip(np.exp(pic), 0, 1)
    # the same light everywhere on it
    lo = [forth(LAYERS[3], L[i, 0], L[i, 1]) for i in OVAL if L[i, 1] > 560]; hi = [(L[i, 0], L[i, 1]) for i in OVAL if L[i, 1] <= 560]; c = np.array(lo + hi); a = np.argsort(np.arctan2(c[:, 1] - 640, c[:, 0] - 507)); m = Image.new('L', (W, H)); ImageDraw.Draw(m).polygon([tuple(q) for q in c[a]], fill=1); m = np.asarray(m).astype(float); LL = pic @ [.3, .59, .11]; m *= LL > .3
    B = gaussian_filter(LL * m, 55) / np.maximum(gaussian_filter(m, 55), 1e-3); pic = np.clip(pic * (np.clip(.60 / np.maximum(B, .2), .6, 1.5) ** .8)[..., None], 0, 1); far = gaussian_filter(merge(pick, dep), 2.5)
    cm = lambda l, ids: np.stack([(lambda q: (q[0] - CX) / S)(forth(l, L[ids, 0], L[ids, 1])), (lambda q: (CY - q[1]) / S)(forth(l, L[ids, 0], L[ids, 1]))], -1)
    d = dict(pic=pic.astype(np.float32), far=far.astype(np.float32))
    for i, l in enumerate((0, 0, 1, 1)): d['eye%d' % i] = cm(LAYERS[l], EYE[i % 2]); d['iris%d' % i] = cm(LAYERS[l], IRIS[i % 2])
    for i, l in enumerate((2, 3)): d['inner%d' % i] = cm(LAYERS[l], INNER); d['outer%d' % i] = cm(LAYERS[l], OUTER)
    d['oval0'] = cm(LAYERS[0], OVAL); d['oval3'] = cm(LAYERS[3], OVAL); np.savez(pics + '/face.npz', **d); Image.fromarray((pic * 255 + .5).astype(np.uint8)).save(pics + '/face.png'); return d
if __name__ == '__main__':
    d = make(sys.argv[1]); far = d['far']; print('nearest', far.min(), 'chin', d['oval3'][:, 1].min(), 'nose at', np.unravel_index(far.argmin(), far.shape))
    f = far; gx, gy = np.gradient(f)[1] * S, np.gradient(f)[0] * S; n = 1 / np.sqrt(1 + gx ** 2 + gy ** 2); s = np.clip((.6 - .5 * gx - .6 * gy) * n, 0, 1); Image.fromarray((s * 255).astype(np.uint8)).save(sys.argv[1] + '/face_shape.png')
