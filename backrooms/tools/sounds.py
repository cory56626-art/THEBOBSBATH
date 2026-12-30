# Remainder's approved sounds as files Roblox can loop without a gap, plus the lamps' hum and your own soft steps.  python sounds.py OUTDIR
import sys, os, subprocess, numpy as np, soundfile as sf
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import butter, sosfiltfilt
out = sys.argv[1]; SR = 48000; src = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../remainder/sounds/'); r = np.random.default_rng(4)
bp = lambda x, a, b: sosfiltfilt(butter(2, [a, b], 'band', fs=SR, output='sos'), x)
def ogg(wav, name): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-c:a', 'libvorbis', '-q:a', '8', f'{out}/{name}.ogg'], check=True)
for a, b in (('remainder_scream_v3_loop', 'scream'), ('camera_drop', 'drop')): ogg(src + a + '.wav', b)
BASS = True                                                      # a test the user asked for.  False gives the steps back as they were; the volumes in Ears.luau (LOUD, LAST) go with it
def bass(x, T, L, much, drive, warm, mid, cut, top, hold, fall): # every step gets its boom, then the boom lets go before the next one lands: BOOM, BOOM, not one long rumble
    f = lambda y, k, c, o=2: sosfiltfilt(butter(o, c, k, fs=SR, output='sos'), y); n = len(x); y = np.r_[x, x, x]; low = f(y, 'low', cut, 3); rest = y - low; low = low / np.abs(low).max(); e = np.zeros(3 * n)
    for a in np.sort(np.r_[[np.asarray(T) + k * L for k in range(-1, 4)]].ravel()):
        i, j = max(0, int((a - .03) * SR)), min(3 * n, int((a + 1.6) * SR)); q = np.arange(i, j) / SR - a
        if j > i: e[i:j] = np.maximum(e[i:j], np.clip((q + .03) / .02, 0, 1) * np.exp(-np.maximum(q - hold, 0) / fall))
    boom = much * f(.95 * np.tanh(low * drive) * e, 'low', 170); h = f(f(np.maximum(np.tanh(low * 3.2), 0) ** 2 * e, 'high', 110), 'low', 340)   # h: the same bass an octave up, about as deep as a tablet goes
    return (boom + h / np.abs(h).max() * warm + rest * mid + f(y, 'high', 1200) * top)[n:2 * n]                                                 # the top of the step stays, or it would sound far off
# in the game he is quicker than in the videos: every step is the approved recording, untouched, only sooner; its tail hands over to the next one
from pace import RUN_X, WALK_X, PROWL_X; sys.path.insert(0, os.path.join(src, '../source')); from shots5 import RUN_T, RUN_L; from wshots import WT, WL
def closer(x, T, L, X, pre=.008, over=.045):
    n = len(x); m = int(round(L / X * SR)); y = np.zeros(m); xx = np.r_[x, x, x]; o = int(over * SR); h = int(.002 * SR)
    for i, t in enumerate(T):
        nx = T[i + 1] if i + 1 < len(T) else T[0] + L; j0, j1 = [int(round((q / X - pre) * SR)) for q in (t, nx)]; k = min(j1 - j0 + o // 4, int((nx - t) * SR)); i0 = n + int(round((t - pre) * SR)); w = np.ones(k); w[-o:] = np.cos(np.linspace(0, np.pi / 2, o)) ** 2; w[:h] = np.linspace(0, 1, h); np.add.at(y, (j0 + np.arange(k)) % m, xx[i0:i0 + k] * w)
    return y
def lid(x, gain, top=.93, rel=.05):                              # louder without cracking: it sees every peak coming
    k = int(.004 * SR); z = np.r_[x, x, x] * gain; g = minimum_filter1d(np.minimum(1, top / np.maximum(abs(z), 1e-9)), 2 * k + 1); a = np.exp(-1 / (rel * SR)); o = np.empty(len(g)); c = 1.
    for i, v in enumerate(g): c = v if v < c else v + (c - v) * a; o[i] = c
    return (z * uniform_filter1d(o, k))[len(x):2 * len(x)]
for a, last, B, two in (('remainder_sprint_v8_loop', 'slam', (RUN_T, RUN_L, 2, 8, .7, .55, 160, .9, .17, .08), (('run', RUN_T, RUN_L, RUN_X),)), ('remainder_sprint_v8_loop', None, (RUN_T, RUN_L, .8, 6, .45, .8, 150, .7, .2, .1), (('prowl', RUN_T, RUN_L, PROWL_X),)), ('remainder_walk_v6_loop', 'tread', (WT, WL, 1, 6, .4, .6, 130, .45, .26, .2), (('walk', WT, WL, WALK_X),))):
    x, sr = sf.read(src + a + '.wav'); assert sr == SR; x = x if x.ndim == 1 else x.mean(1)
    if BASS: x = bass(x, *B)
    if last and BASS: sf.write(f'{out}/{last}.wav', lid(x, 1.), SR); ogg(f'{out}/{last}.wav', last)
    elif last: ogg(src + a + '.wav', last)
    for b, T, L, X in two: sf.write(f'{out}/{b}.wav', lid(closer(x, T, L, X, over=.045 if b != 'prowl' else .26), 1.6 if b != 'prowl' and not BASS else 1.), SR); ogg(f'{out}/{b}.wav', b)
t = np.arange(8 * SR) / SR; hum = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((120, 1, .3), (240, .55, 1.), (360, .35, 2.), (480, .2, .4), (600, .16, 1.7), (1200, .05, .2))) * (1 + .12 * np.sin(2 * np.pi * .25 * t)); sf.write(f'{out}/hum.wav', hum / np.abs(hum).max() * .5, SR); ogg(f'{out}/hum.wav', 'hum')
y = np.zeros(int(8 * .5 * SR))                                   # eight soft carpet steps, half a second apart
for k in range(8):
    q = np.arange(int(.30 * SR)) / SR; f0 = r.uniform(62, 78); th = np.sin(2 * np.pi * (f0 * q + 14 * .03 * (1 - np.exp(-q / .03)))) * np.exp(-q / .050) * (1 - np.exp(-q / .006)); n = bp(r.standard_normal(len(q)), 140, 1100); n /= np.abs(n).max(); rub = n * (1 - np.exp(-q / .014)) * np.exp(-q / r.uniform(.045, .06)); s = th * .8 + rub * .5; i = int(k * .5 * SR) + 480; y[i:i + len(s)] += s * r.uniform(.85, 1.)
sf.write(f'{out}/steps.wav', y / np.abs(y).max() * .8, SR); ogg(f'{out}/steps.wav', 'steps')
