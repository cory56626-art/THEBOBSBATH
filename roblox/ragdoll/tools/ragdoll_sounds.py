"""Synthesise every sound in BONEBREAK from scratch (no samples), packed into 4 "sound sheets" (Roblox limits
audio uploads, so each sheet holds many sounds back to back and the game plays slices of it).

    python3 tools/ragdoll_sounds.py    # build/sounds/{hits,guns,world,ui}.ogg + regions.json
    python3 tools/upload_sounds.py     # uploads them and writes src/ReplicatedStorage/SoundBank.luau

Reuses the DSP helpers from ../skinwalker/tools/sounds.py.
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), "skinwalker", "tools"))

import sounds as S  # noqa: E402
from sounds import SR, bp, decay, env, hp, lp, noise, norm, peak, reverb, t, tanh_drive  # noqa: E402

S.OUT = os.path.join(ROOT, "build", "sounds")
rng = np.random.default_rng(7717)


def n_of(sec):
    return int(sec * SR)


def pad_to(x, sec):
    n = n_of(sec)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix_at(out, x, at):
    s = int(at * SR)
    k = min(len(x), len(out) - s)
    if k > 0:
        out[s:s + k] += x[:k]
    return out


def thump(f0, f1, tau, sec):
    """A sine that drops in pitch as it dies away: the body of any heavy hit."""
    tt = t(sec)
    f = f1 + (f0 - f1) * np.exp(-tt / (tau * 0.5))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(len(tt), tau)


def yard(x, wet=0.18, size=1.1):
    """Outdoors in a walled concrete yard: a short slap-back off the walls."""
    return reverb(x, size, wet, 3500)


# ----------------------------------------------------------------------------- hits
def punch():
    sec = 0.3
    n = n_of(sec)
    body = thump(rng.uniform(140, 170), rng.uniform(70, 85), 0.05, sec)
    slap = bp(noise(sec), 300, 2600) * decay(n, 0.012) * 0.8
    cloth = bp(noise(sec), 2000, 7000) * decay(n, 0.03) * 0.12
    return norm(yard(tanh_drive(body + slap + cloth, 1.6), 0.1, 0.5), 0.85)


def smack():
    """A bat or a sledgehammer on a body: a woody knock and a deep, heavy thump."""
    sec = 0.45
    n = n_of(sec)
    body = thump(rng.uniform(95, 115), rng.uniform(48, 56), 0.09, sec)
    knock = peak(noise(sec), rng.uniform(900, 1300), 9) * decay(n, 0.02) * 0.35
    slap = bp(noise(sec), 250, 2200) * decay(n, 0.015) * 0.7
    return norm(yard(tanh_drive(body * 1.2 + knock + slap, 2.0), 0.14, 0.7), 0.95)


def flesh():
    """A bullet into a body: a hard snap and a short wet thud."""
    sec = 0.28
    n = n_of(sec)
    snap = bp(noise(sec), 1500, 6000) * decay(n, 0.004)
    thud = thump(rng.uniform(150, 190), 90, 0.035, sec) * 0.8
    wet = bp(noise(sec), 400, 1600) * decay(n, 0.05) * (1 + 0.6 * np.sin(2 * np.pi * 38 * t(sec))) * 0.25
    return norm(yard(snap * 0.6 + thud + wet, 0.08, 0.4), 0.85)


def slash():
    """A blade: a fast swish that ends in a wet cut."""
    sec = 0.4
    n = n_of(sec)
    tt = t(sec)
    swish = np.zeros(n)
    src = noise(sec)
    for lo, hi, w in ((700, 1400, 0.4), (1400, 3200, 0.6), (3000, 7000, 0.5)):
        swish += bp(src, lo, hi) * w
    e = np.exp(-((tt - 0.12) / 0.05) ** 2)
    cut = bp(noise(sec), 500, 2400) * decay(n, 0.04)
    cut = np.roll(cut, n_of(0.14))
    cut[: n_of(0.14)] = 0
    return norm(yard(swish * e * 0.7 + cut * 0.6, 0.08, 0.4), 0.85)


def crack():
    """A bone breaking: a burst of tiny dry snaps (like green wood) over a crunchy body."""
    sec = 0.5
    n = n_of(sec)
    out = np.zeros(n)
    at = 0.0
    for i in range(rng.integers(5, 10)):
        at += rng.uniform(0.002, 0.018) if i else 0.0
        k = n_of(0.03)
        snap = hp(noise(0.03), rng.uniform(1500, 2800)) * decay(k, rng.uniform(0.0015, 0.004))
        snap = peak(snap, rng.uniform(2200, 4200), 6) * 0.6 + snap * 0.5
        mix_at(out, snap * rng.uniform(0.5, 1.0) * (1.0 if i == 0 else 0.7), at)
    body = peak(noise(sec), rng.uniform(700, 1100), 5) * decay(n, 0.03) * 0.5
    crunch = bp(noise(sec), 900, 4000) * decay(n, 0.06) * (rng.random(n) < 0.08) * 1.6
    low = thump(180, 110, 0.03, sec) * 0.45
    return norm(lp(yard(tanh_drive(out + body + crunch + low, 1.8), 0.1, 0.5), 6000), 0.95)


def body_thud(heavy=1.0):
    """A body hitting concrete: a deep thump, a slap and a little grit."""
    sec = 0.55
    n = n_of(sec)
    body = thump(rng.uniform(85, 105) / heavy, rng.uniform(42, 50), 0.11 * heavy, sec)
    slap = bp(noise(sec), 200, 1600) * decay(n, 0.02) * 0.8
    grit = bp(noise(sec), 2500, 8000) * decay(n, 0.05) * 0.1
    return norm(yard(tanh_drive(body * 1.3 + slap + grit, 2.2), 0.16, 0.8), 0.95)


def whoosh(pitch=1.0):
    sec = 0.36
    tt = t(sec)
    src = noise(sec)
    x = bp(src, 300 * pitch, 900 * pitch) * 0.6 + bp(src, 900 * pitch, 2600 * pitch) * 0.4
    e = np.exp(-((tt - 0.15) / 0.07) ** 2)
    return norm(x * e, 0.7)


# ----------------------------------------------------------------------------- guns
def gunshot(boom_f=95, body=0.06, size=1.5):
    sec = 1.2
    n = n_of(sec)
    crack_ = noise(sec) * decay(n, 0.0025)
    bod = lp(noise(sec), 2400) * decay(n, body)
    low = thump(boom_f * 1.8, boom_f, body * 1.4, sec)
    x = tanh_drive(crack_ * 0.9 + bod * 0.8 + low * 0.9, 3.0)
    return norm(reverb(x, size, 0.3, 2500), 0.95)


def pistol():
    return gunshot(rng.uniform(100, 120), 0.05, 1.3)


def shotgun():
    x = gunshot(70, 0.11, 1.8)
    # and the pump: chk-chk
    for at in (0.55, 0.7):
        k = n_of(0.06)
        clk = peak(hp(noise(0.06), 1200), 3200, 5) * decay(k, 0.006)
        mix_at(x, clk * 0.35, at)
    return norm(x, 0.95)


def rocket():
    sec = 1.3
    n = n_of(sec)
    tt = t(sec)
    pop = thump(160, 60, 0.06, sec)
    hiss = bp(noise(sec), 400, 4000) * env(n, 0.03, True, 1.6)
    roar = lp(noise(sec), 500) * env(n, 0.05, True, 2.0) * (1 + 0.3 * np.sin(2 * np.pi * 23 * tt))
    return norm(reverb(tanh_drive(pop + hiss * 0.6 + roar * 0.8, 1.8), 1.2, 0.25, 3000), 0.95)


def boom():
    """An explosion out in the open: a crack, a deep punch, a long rolling rumble and falling grit."""
    sec = 3.2
    n = n_of(sec)
    crack_ = lp(noise(sec), 4000) * decay(n, 0.004)
    punch_ = thump(110, 32, 0.25, sec)
    rumble = lp(noise(sec), 320, 4) * decay(n, 0.9)
    grit = bp(noise(sec), 1800, 6000) * decay(n, 0.5) * (rng.random(n) < 0.03) * 0.8
    grit = np.roll(grit, n_of(0.2))
    x = tanh_drive(crack_ * 0.7 + punch_ * 1.2 + rumble * 1.4 + grit * 0.4, 2.5)
    return norm(reverb(x, 2.2, 0.32, 1500), 0.98)


def ricochet():
    sec = 0.45
    tt = t(sec)
    f = rng.uniform(2600, 3400) * np.exp(-tt * 3.5) + 700
    tone = np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(len(tt), 0.15)
    hit = hp(noise(sec), 2000) * decay(len(tt), 0.004)
    return norm(yard(tone * 0.6 + hit * 0.5, 0.2, 0.9), 0.6)


def throw_():
    x = whoosh(1.2)
    k = n_of(0.05)
    pin = peak(hp(noise(0.05), 2500), 5200, 8) * decay(k, 0.01)
    out = np.zeros(len(x) + n_of(0.05))
    mix_at(out, pin * 0.5, 0)
    mix_at(out, x, 0.05)
    return norm(out, 0.7)


def gust():
    sec = 0.9
    n = n_of(sec)
    src = noise(sec)
    x = bp(src, 150, 900) * 0.8 + bp(src, 900, 3000) * 0.35
    e = env(n, 0.06, True, 1.4)
    thunk = thump(120, 60, 0.05, sec) * 0.6
    return norm(x * e + thunk, 0.9)


# ----------------------------------------------------------------------------- world
def grab():
    sec = 0.4
    n = n_of(sec)
    tt = t(sec)
    hum_ = (np.sin(2 * np.pi * 220 * tt) + 0.5 * np.sin(2 * np.pi * 331 * tt)) * (0.6 + 0.4 * np.sin(2 * np.pi * 30 * tt))
    hum_ *= env(n, 0.01, True, 2.0)
    zap = bp(noise(sec), 2000, 6000) * decay(n, 0.02) * 0.4
    return norm(hum_ * 0.5 + zap + thump(140, 80, 0.04, sec) * 0.4, 0.6)


def fling():
    sec = 0.6
    tt = t(sec)
    src = noise(sec)
    x = bp(src, 400, 2500) * np.exp(-((tt - 0.12) / 0.08) ** 2)
    f = 200 + 900 * tt / sec
    zip_ = np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(len(tt), 0.12) * 0.3
    return norm(x + zip_, 0.75)


def heal():
    """A bandage ripped off the roll, then a soft rising chime."""
    sec = 1.1
    out = np.zeros(n_of(sec))
    k = n_of(0.22)
    rip = bp(noise(0.22), 1500, 6000) * (rng.random(k) < 0.35) * env(k, 0.01, True, 1.0)
    mix_at(out, rip * 0.6, 0)
    for i, f in enumerate((660, 880, 1320)):
        kk = n_of(0.6)
        tt = t(0.6)
        tone = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt)) * decay(kk, 0.18)
        mix_at(out, tone * 0.3, 0.25 + i * 0.09)
    return norm(reverb(out, 0.8, 0.2, 6000), 0.6)


def metal(base, bright, sec=0.6):
    n = n_of(sec)
    tt = t(sec)
    x = np.zeros(n)
    for k, r in ((1.0, 1.0), (2.76, 0.6), (5.4, 0.4 * bright), (8.93, 0.25 * bright)):
        x += np.sin(2 * np.pi * base * k * tt) * r * decay(n, 0.25 / k ** 0.5)
    x += hp(noise(sec), 2000) * decay(n, 0.004) * 0.5
    return x


def cannon_load():
    sec = 0.9
    out = np.zeros(n_of(sec))
    mix_at(out, metal(160, 0.7, 0.6) * 0.5, 0)
    mix_at(out, thump(90, 50, 0.08, 0.5) * 0.9, 0.18)
    mix_at(out, metal(210, 0.5, 0.5) * 0.3, 0.32)
    return norm(yard(out, 0.15, 0.7), 0.8)


def cannon():
    sec = 3.0
    n = n_of(sec)
    crack_ = lp(noise(sec), 3000) * decay(n, 0.005)
    punch_ = thump(90, 28, 0.32, sec)
    rumble = lp(noise(sec), 260, 4) * decay(n, 0.8)
    x = tanh_drive(crack_ * 0.6 + punch_ * 1.4 + rumble * 1.1, 2.8)
    return norm(reverb(x, 2.4, 0.35, 1400), 0.98)


def chain():
    """The wrecking ball let go: a chain rattling out and a long creak."""
    sec = 1.6
    out = np.zeros(n_of(sec))
    at = 0.0
    while at < 1.0:
        mix_at(out, metal(rng.uniform(900, 1600), 1.0, 0.12) * rng.uniform(0.15, 0.35), at)
        at += rng.uniform(0.02, 0.07)
    tt = t(1.4)
    f = 90 + 40 * np.sin(2 * np.pi * 0.7 * tt)
    creak = bp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * (rng.random(len(tt)) < 0.5), 300, 2500)
    mix_at(out, creak * env(len(tt), 0.1, True, 1.5) * 0.25, 0.2)
    return norm(yard(out, 0.2, 1.0), 0.8)


def boing():
    sec = 0.7
    n = n_of(sec)
    tt = t(sec)
    f = 120 + 150 * (1 - np.exp(-tt * 10)) + 18 * np.sin(2 * np.pi * 14 * tt)
    spring = np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(n, 0.22)
    fabric = lp(noise(sec), 600) * decay(n, 0.03)
    return norm(spring * 0.7 + fabric * 0.6 + thump(110, 60, 0.05, sec) * 0.5, 0.8)


def pad():
    sec = 0.9
    n = n_of(sec)
    hiss = bp(noise(sec), 1200, 6000) * env(n, 0.005, True, 2.5) * 0.6
    thunk = thump(130, 55, 0.07, sec)
    clank = metal(240, 0.5, sec) * 0.25
    return norm(yard(tanh_drive(hiss * 0.5 + thunk + clank, 1.8), 0.15, 0.8), 0.9)


# ----------------------------------------------------------------------------- interface
def tone(f, sec, tau, harm=0.25):
    tt = t(sec)
    return (np.sin(2 * np.pi * f * tt) + harm * np.sin(2 * np.pi * 2 * f * tt)) * decay(len(tt), tau) * env(len(tt), 0.004, False)


def seq(notes, step, tau, sec):
    out = np.zeros(n_of(sec))
    for i, f in enumerate(notes):
        mix_at(out, tone(f, sec - i * step, tau), i * step)
    return out


def coin():
    return norm(seq((1320, 1760), 0.07, 0.07, 0.3), 0.5)


def level_up():
    x = seq((523, 659, 784, 1047, 1319), 0.08, 0.35, 1.3)
    sparkle = hp(noise(1.3), 6000) * decay(n_of(1.3), 0.25) * 0.05
    return norm(reverb(x + sparkle, 0.9, 0.2, 7000), 0.7)


def quest():
    return norm(reverb(seq((880, 1175, 1760), 0.09, 0.25, 0.9), 0.7, 0.15, 7000), 0.6)


def ui_click():
    sec = 0.05
    return norm(hp(noise(sec), 2000) * decay(n_of(sec), 0.003) + tone(2200, sec, 0.01) * 0.3, 0.4)


def buy():
    x = metal(2400, 1.0, 0.7) * 0.4
    for i in range(6):
        mix_at(x, metal(rng.uniform(3000, 4200), 0.8, 0.1) * 0.15, 0.08 + i * 0.035)
    return norm(x, 0.6)


def deny():
    tt = t(0.32)
    f = np.where(tt < 0.14, 240, 190)
    x = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * env(len(tt), 0.005, True, 1.0)
    return norm(lp(x, 1800), 0.35)


def daily():
    x = seq((659, 784, 988, 1319, 1568, 1976), 0.07, 0.4, 1.5)
    return norm(reverb(x, 1.0, 0.2, 7000), 0.7)


def ko():
    """Lights out: a hollow, dull bell."""
    sec = 1.0
    tt = t(sec)
    n = len(tt)
    x = np.zeros(n)
    for f, r, tau in ((196, 1.0, 0.4), (467, 0.5, 0.25), (823, 0.25, 0.15)):
        x += np.sin(2 * np.pi * f * tt) * r * decay(n, tau)
    return norm(reverb(x, 0.8, 0.15, 5000), 0.6)


def main():
    hits = [*[(f"Punch{i}", punch()) for i in range(1, 4)],
            *[(f"Smack{i}", smack()) for i in range(1, 3)],
            *[(f"Flesh{i}", flesh()) for i in range(1, 3)],
            *[(f"Slash{i}", slash()) for i in range(1, 3)],
            *[(f"Crack{i}", crack()) for i in range(1, 5)],
            *[(f"Thud{i}", body_thud(h)) for i, h in enumerate((1.0, 1.15, 0.9, 1.3), 1)],
            ("Whoosh1", whoosh(1.0)), ("Whoosh2", whoosh(0.8))]
    guns = [("Pistol1", pistol()), ("Pistol2", pistol()), ("Shotgun", shotgun()), ("Rocket", rocket()),
            ("Boom1", boom()), ("Boom2", boom()), ("Ricochet1", ricochet()), ("Ricochet2", ricochet()),
            ("Throw", throw_()), ("Gust", gust())]
    world = [("Grab", grab()), ("Fling", fling()), ("Heal", heal()), ("CannonLoad", cannon_load()),
             ("Cannon", cannon()), ("Chain", chain()), ("Boing", boing()), ("Pad", pad())]
    ui = [("Coin", coin()), ("LevelUp", level_up()), ("Quest", quest()), ("Click", ui_click()), ("Buy", buy()),
          ("Deny", deny()), ("Daily", daily()), ("Ko", ko())]
    regions = {"Hits": S.sheet("hits", hits), "Guns": S.sheet("guns", guns), "World": S.sheet("world", world),
               "Ui": S.sheet("ui", ui)}
    with open(os.path.join(S.OUT, "regions.json"), "w") as fh:
        json.dump(regions, fh, indent=1)


if __name__ == "__main__":
    main()
