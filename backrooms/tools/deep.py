# the approved boom under his steps, and louder(), for sounds.py and ending.py
import numpy as np
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import butter, sosfiltfilt
SR = 48000
def bass(x, T, L, much, drive, warm, mid, cut, top, hold, fall): # every step gets its boom, then the boom lets go before the next one lands: BOOM, BOOM, not one long rumble
    f = lambda y, k, c, o=2: sosfiltfilt(butter(o, c, k, fs=SR, output='sos'), y); n = len(x); y = np.r_[x, x, x]; low = f(y, 'low', cut, 3); rest = y - low; low = low / np.abs(low).max(); e = np.zeros(3 * n)
    for a in np.sort(np.r_[[np.asarray(T) + k * L for k in range(-1, 4)]].ravel()):
        i, j = max(0, int((a - .03) * SR)), min(3 * n, int((a + 1.6) * SR)); q = np.arange(i, j) / SR - a
        if j > i: e[i:j] = np.maximum(e[i:j], np.clip((q + .03) / .02, 0, 1) * np.exp(-np.maximum(q - hold, 0) / fall))
    boom = much * f(.95 * np.tanh(low * drive) * e, 'low', 170); h = f(f(np.maximum(np.tanh(low * 3.2), 0) ** 2 * e, 'high', 110), 'low', 340)   # h: the same bass an octave up, about as deep as a tablet goes
    return (boom + h / np.abs(h).max() * warm + rest * mid + f(y, 'high', 1200) * top)[n:2 * n]                                                 # the top of the step stays, or it would sound far off
def lid(x, gain, top=.93, rel=.05):                              # louder without cracking: it sees every peak coming
    k = int(.004 * SR); z = np.r_[x, x, x] * gain; g = minimum_filter1d(np.minimum(1, top / np.maximum(abs(z), 1e-9)), 2 * k + 1); a = np.exp(-1 / (rel * SR)); o = np.empty(len(g)); c = 1.
    for i, v in enumerate(g): c = v if v < c else v + (c - v) * a; o[i] = c
    return (z * uniform_filter1d(o, k))[len(x):2 * len(x)]
# Everything was already as loud as a file can be, but the two lowest octaves took all of the room, and a tablet or a phone can't play those: on them the scream alone was 7 dB
# louder than the scream with the steps.  Here the lowest part gives some of its room away: to the same boom an octave or two up, where a tablet can play it, and to the step itself.
# cut: Hz, below it is the lowest part.  deep, boom, body, top: how much of each, the part from cut to 420 Hz is 1.  Found by trying 450 mixes: the loudest one on a tablet that
# still falls quiet between two steps, isn't sharper than before (no slapping, no hissing) and doesn't crackle.  The walk keeps more of its bass: with less it sounded like gunshots
LOUDER = dict(run=(130, .46, 1.54, 3.77, 1.33, 1.04), walk=(130, .6, 1.2, 2.2, 1.2, 1.3), prowl=(100, .15, .7, 3.48, 2.37, 2.13)); LOUDER.update(slam=LOUDER['run'], tread=LOUDER['walk'])
def louder(x, name):
    f = lambda y, k, c, o=2: sosfiltfilt(butter(o, c, k, fs=SR, output='sos'), y); cut, deep, boom, body, top, drive = LOUDER[name]; n = len(x); y = np.r_[x, x, x]
    s = f(y, 'low', 150, 3); s = s / abs(s).max(); h = f(f(np.tanh(s * 5) * abs(s) ** .35, 'high', 150, 3), 'low', 620); h = h / abs(h).max(); up = f(y, 'high', 420)
    z = (f(y, 'low', cut) * deep + f(f(y, 'high', cut), 'low', 420) + h * boom + f(up, 'low', 2600) * body + f(y, 'high', 2600) * top)[n:2 * n]; return lid(z / abs(z).max(), drive)
