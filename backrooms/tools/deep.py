# the approved boom under his steps, for sounds.py and ending.py
import numpy as np
from scipy.signal import butter, sosfiltfilt
SR = 48000
def bass(x, T, L, much, drive, warm, mid, cut, top, hold, fall): # every step gets its boom, then the boom lets go before the next one lands: BOOM, BOOM, not one long rumble
    f = lambda y, k, c, o=2: sosfiltfilt(butter(o, c, k, fs=SR, output='sos'), y); n = len(x); y = np.r_[x, x, x]; low = f(y, 'low', cut, 3); rest = y - low; low = low / np.abs(low).max(); e = np.zeros(3 * n)
    for a in np.sort(np.r_[[np.asarray(T) + k * L for k in range(-1, 4)]].ravel()):
        i, j = max(0, int((a - .03) * SR)), min(3 * n, int((a + 1.6) * SR)); q = np.arange(i, j) / SR - a
        if j > i: e[i:j] = np.maximum(e[i:j], np.clip((q + .03) / .02, 0, 1) * np.exp(-np.maximum(q - hold, 0) / fall))
    boom = much * f(.95 * np.tanh(low * drive) * e, 'low', 170); h = f(f(np.maximum(np.tanh(low * 3.2), 0) ** 2 * e, 'high', 110), 'low', 340)   # h: the same bass an octave up, about as deep as a tablet goes
    return (boom + h / np.abs(h).max() * warm + rest * mid + f(y, 'high', 1200) * top)[n:2 * n]                                                 # the top of the step stays, or it would sound far off
