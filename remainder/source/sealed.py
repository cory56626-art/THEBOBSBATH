# He has no mouth.  This is his approved scream (v2, untouched) coming out of a face that is only skin: through his throat, his chest and his nose.
# Same voice, same pitch, same length, and it still never stops for breath.  python sealed.py  ->  sounds/remainder_scream_v3_loop.wav
import os, numpy as np, soundfile as sf
from scipy.signal import butter, sosfiltfilt, iirpeak, tf2sos; from scipy.ndimage import minimum_filter1d, uniform_filter1d
SR = 48000; S = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../sounds/')
lp = lambda y, f, o: sosfiltfilt(butter(o, f, 'low', fs=SR, output='sos'), y); hp = lambda y, f: sosfiltfilt(butter(2, f, 'high', fs=SR, output='sos'), y)
bump = lambda y, f, q, g: y + (10 ** (g / 20) - 1) * sosfiltfilt(tf2sos(*iirpeak(f, q, fs=SR)), y)
def lid(y, top=.93, rel=.05):                                 # no crackle: it sees every peak coming
    k = int(.004 * SR); z = np.r_[y, y, y]; g = minimum_filter1d(np.minimum(1, top / np.maximum(abs(z), 1e-9)), 2 * k + 1); a = np.exp(-1 / (rel * SR)); o = np.empty(len(g)); c = 1.
    for i, v in enumerate(g): c = v if v < c else v + (c - v) * a; o[i] = c
    return (z * uniform_filter1d(o, k))[len(y):2 * len(y)]
def sealed(x):
    n = len(x); y = np.tanh(np.r_[x, x, x] * 2.6)             # he pushes, and nothing gives
    a = bump(bump(lp(y, 820, 3), 270, 1.6, 7), 480, 2.5, 3); a = a - .55 * sosfiltfilt(butter(1, [620, 820], 'band', fs=SR, output='sos'), a); a = a / a.std(); y = a + .05 * hp(lp(y, 2600, 2), 1400) / a.std()
    t = np.arange(len(y)) / SR; r = np.random.default_rng(3); q = r.uniform(-1, 1, 59); w = np.interp(t % (n / SR), np.linspace(0, n / SR, 60), np.r_[q, q[0]]); y = hp(y * (1 + .16 * np.sin(2 * np.pi * np.cumsum(31 + 5 * w) / SR) + .12 * w), 90)   # the strain shakes him
    e = np.sqrt(uniform_filter1d(y * y, int(.18 * SR), mode='wrap')); y = y * (e.mean() / np.maximum(e, e.mean() * .2)) ** .85
    k = int(.12 * SR); f = np.sin(np.linspace(0, np.pi / 2, k)); z = y[n:2 * n].copy(); z[:k] = z[:k] * f + y[2 * n:2 * n + k] * np.sqrt(1 - f * f); return lid(z / z.std() * .36)
if __name__ == '__main__':
    x, _ = sf.read(S + 'remainder_scream_v2_loop.wav'); y = sealed(x if x.ndim == 1 else x.mean(1)); sf.write(S + 'remainder_scream_v3_loop.wav', y, SR); print('%.3f s, %.1f dB, ends meet within %.3f' % (len(y) / SR, 20 * np.log10(y.std()), abs(y[0] - y[-1])))
