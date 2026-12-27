# Remainder's approved sounds as files Roblox can loop without a gap, plus the lamps' hum and your own soft steps.  python sounds.py OUTDIR
import sys, os, subprocess, numpy as np, soundfile as sf
from scipy.signal import butter, sosfiltfilt
out = sys.argv[1]; SR = 48000; src = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../remainder/sounds/'); r = np.random.default_rng(4)
bp = lambda x, a, b: sosfiltfilt(butter(2, [a, b], 'band', fs=SR, output='sos'), x)
def ogg(wav, name): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-c:a', 'libvorbis', '-q:a', '8', f'{out}/{name}.ogg'], check=True)
for a, b in (('remainder_sprint_v8_loop', 'run'), ('remainder_walk_v6_loop', 'walk'), ('remainder_scream_v2_loop', 'scream'), ('camera_drop', 'drop')): ogg(src + a + '.wav', b)
t = np.arange(8 * SR) / SR; hum = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((120, 1, .3), (240, .55, 1.), (360, .35, 2.), (480, .2, .4), (600, .16, 1.7), (1200, .05, .2))) * (1 + .12 * np.sin(2 * np.pi * .25 * t)); sf.write(f'{out}/hum.wav', hum / np.abs(hum).max() * .5, SR); ogg(f'{out}/hum.wav', 'hum')
y = np.zeros(int(8 * .5 * SR))                                   # eight soft carpet steps, half a second apart
for k in range(8):
    q = np.arange(int(.30 * SR)) / SR; f0 = r.uniform(62, 78); th = np.sin(2 * np.pi * (f0 * q + 14 * .03 * (1 - np.exp(-q / .03)))) * np.exp(-q / .050) * (1 - np.exp(-q / .006)); n = bp(r.standard_normal(len(q)), 140, 1100); n /= np.abs(n).max(); rub = n * (1 - np.exp(-q / .014)) * np.exp(-q / r.uniform(.045, .06)); s = th * .8 + rub * .5; i = int(k * .5 * SR) + 480; y[i:i + len(s)] += s * r.uniform(.85, 1.)
sf.write(f'{out}/steps.wav', y / np.abs(y).max() * .8, SR); ogg(f'{out}/steps.wav', 'steps')
