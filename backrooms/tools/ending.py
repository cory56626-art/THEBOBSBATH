# The sound of the end: everything up to the drag in one piece, the carpet under you, his foot on the lens.  python ending.py OUTDIR
# His weight is always his own approved steps; cloth, carpet and plastic are short pieces kept in remainder/sounds/ending.
import sys, os, subprocess, numpy as np, soundfile as sf
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, sosfiltfilt, resample_poly
out = sys.argv[1]; SR = 48000; src = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../remainder/sounds/'); r = np.random.default_rng(9)
sys.path.insert(0, os.path.join(src, '../source')); from shots5 import RUN_T; from wshots import WT
def wav(f):
    x, sr = sf.read(src + f + '.wav'); x = x if x.ndim == 1 else x.mean(1); return x if sr == SR else resample_poly(x, SR // sr, 1)
def fil(x, kind, f): return sosfiltfilt(butter(2, f, kind, fs=SR, output='sos'), x)
def slow(x, k): return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)           # k < 1: slower and deeper
def env(x, a, b): n = len(x); w = np.ones(n); i, j = int(a * SR), int(b * SR); w[:i] = np.sin(np.linspace(0, np.pi / 2, i)) ** 2; w[n - j:] *= np.cos(np.linspace(0, np.pi / 2, j)) ** 2; return x * w
walk, run = wav('remainder_walk_v6_loop'), wav('remainder_sprint_v8_loop')
from deep import bass; from shots5 import RUN_L; from wshots import WL
run, walk = bass(run, RUN_T, RUN_L, 1.4, 8, .7, .9, 160, .6, .17, .08), bass(walk, WT, WL, 1.2, 6, .4, .9, 130, .4, .34, .26)   # the same boom his steps have, held a little longer: these are the ones that hit you
P = {k: wav('ending/' + k) for k in ('thud', 'cloth', 'carpet', 'nails', 'yank', 'crunch')}
def step(x, t, s): i = int((t - .006) * SR); return env(x[i:i + int(s * SR)], .002, s * .5)
def put(y, x, t, g=1.): i = int(t * SR); n = min(len(x), len(y) - i); y[i:i + n] += x[:n] * g
def firm(x, p=.8): e = np.sqrt(uniform_filter1d(x ** 2, int(.012 * SR)) + 1e-6); y = x / e ** p; return y / abs(y).max()     # plastic: no single click sticks out
def lid(x, top=.97): low = fil(x, 'low', 150); k = np.tanh(low * 5) * .9 + np.tanh((x - low) * 3.8) * .36; return k / max(1e-9, abs(k).max()) * top   # the boom and the crunch each get their own room, so neither hides the other
def write(y, name): sf.write(f'{out}/{name}.wav', y, SR); subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', f'{out}/{name}.wav', '-c:a', 'libvorbis', '-q:a', '8', f'{out}/{name}.ogg'], check=True)
SLAM = 2.0; a, b, c, d = (np.zeros(int(3.85 * SR)) for _ in range(4))
# he hits you at full speed, and up you go
put(a, step(run, RUN_T[4], .42), 0, 1.); put(a, slow(step(walk, WT[1], .8), .92), 0, .7); put(a, P['thud'], 0, .5)
put(b, P['cloth'], .03, .55); put(b, P['yank'], .30, .30)
# nothing.  Then the air goes, and the floor comes
t = np.arange(int(.36 * SR)) / SR; q = t / .36; air = fil(r.standard_normal(len(t)), 'band', [90, 700]); put(b, env(air / abs(air).max() * q ** 3, .05, .004), SLAM - .36, .32)
put(c, slow(step(walk, WT[5], .72), .74), SLAM, 1.15); put(c, step(walk, WT[3], .9), SLAM, .8); put(c, slow(step(run, RUN_T[7], .42), .8), SLAM, .9); put(c, P['thud'], SLAM, 1.1)
t = np.arange(int(.75 * SR)) / SR; put(c, np.sin(2 * np.pi * (31 * t + 30 * .07 * (1 - np.exp(-t / .07)))) * np.exp(-t / .20) * (1 - np.exp(-t / .004)), SLAM, .95)
put(c, P['thud'], SLAM + .17, .40); put(c, P['cloth'], SLAM + .02, .35)
# the camera, over and over, and still
for t, g, k in ((2.41, .62, 1.7), (2.655, .36, 2.1)): put(d, slow(P['thud'], k), t, g); put(d, slow(step(walk, WT[2], .25), k), t, g * .8); put(d, env(P['crunch'][:int(.16 * SR)], .001, .13), t, g * .4)
# your hand on the carpet.  His hand on your leg
put(d, P['nails'], 2.80, .22); put(d, P['yank'], 3.24, .62); put(d, P['carpet'][:int(.30 * SR)] * np.linspace(0, 1, int(.30 * SR)) ** 2, 3.55, .5)
write(np.r_[lid(a + b)[:int(1.62 * SR)] * .93, lid(b + c + d)[int(1.62 * SR):]] , 'kill')
# dragged: goes round without a seam
x = P['carpet']; n, o = int(2.4 * SR), int(.25 * SR); y = x[:n].copy(); w = np.sin(np.linspace(0, np.pi / 2, o)); y[:o] = y[:o] * w + x[n:n + o] * np.sqrt(1 - w ** 2)
e = np.sqrt(uniform_filter1d(y ** 2, int(.14 * SR), mode='wrap') + 1e-5); y = y / e ** .5; y /= y.std(); low = fil(np.r_[y, y, y], 'low', 220)[n:2 * n]; y = (y + low / low.std() * .3) * .2; y = np.tanh(y * 1.2) / 1.2; write(y / abs(y).max() * .9, 'drag')
# his foot, your camera, and the tape stops in the middle of it
y = np.zeros(int(.5 * SR)); put(y, slow(step(walk, WT[6], .36), .9), 0, 1.1); put(y, step(run, RUN_T[10], .3), 0, .8); put(y, env(firm(fil(P['crunch'], 'high', 500))[:int(.42 * SR)], .001, .02), .03, 2.6); y = lid(y); k = int(.40 * SR); y[k:k + 240] *= np.linspace(1, 0, 240); y[k + 240:] = 0; write(y, 'stomp')
