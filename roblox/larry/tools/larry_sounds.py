"""Synthesise Raise a Larry's sounds (no samples): build/sounds/larry.ogg (effects) and larry_music.ogg (loops),
plus regions.json. Meows are additive voices: harmonics of a pitch curve shaped by moving formants.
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

SR = S.SR
S.OUT = os.path.join(ROOT, "build", "sounds")
rng = np.random.default_rng(1894)


def tt(sec):
    return np.arange(int(round(sec * SR))) / SR


def mix(parts, total):
    out = np.zeros(int(round(total * SR)))
    for start, x in parts:
        a = int(start * SR)
        n = min(len(x), len(out) - a)
        if n > 0:
            out[a:a + n] += x[:n]
    return out


def tone(f, sec, tau=0.3, harm=((1, 1.0),), attack=0.004):
    t = tt(sec)
    x = sum(a * np.sin(2 * np.pi * f * r * t) for r, a in harm)
    return x * np.exp(-t / tau) * np.minimum(1, t / attack)


def bell(f, sec=0.8):
    return tone(f, sec, 0.35, ((1, 1), (2.76, 0.4), (5.4, 0.2)))


def note(name):
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    semis = names[name[0]] + (1 if "#" in name else 0) - (1 if name[1:2] == "b" else 0)
    return 440 * 2 ** ((semis + 12 * (int(name[-1]) - 4)) / 12)


def curve(points, n):
    """Piecewise-linear curve through (fraction, value) points, sampled n times."""
    xs = [p[0] for p in points]
    ys = [p[1] for p in points]
    return np.interp(np.linspace(0, 1, n), xs, ys)


# ----------------------------------------------------------------------------- the cat's voice
def voice(sec, f0_pts, f1_pts, f2_pts, amp_pts, breath=0.05, vibrato=6.0, rough=0.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    f0 = curve(f0_pts, n) * (1 + 0.012 * np.sin(2 * np.pi * vibrato * t)) * (1 + 0.006 * rng.standard_normal(n).cumsum() / 300)
    f1, f2 = curve(f1_pts, n), curve(f2_pts, n)
    amp = curve(amp_pts, n)
    ph = 2 * np.pi * np.cumsum(f0) / SR
    out = np.zeros(n)
    for k in range(1, 16):
        fk = f0 * k
        env = (np.exp(-((fk - f1) / 260) ** 2) * 1.0 + np.exp(-((fk - f2) / 420) ** 2) * 0.55
               + np.exp(-((fk - 3300) / 700) ** 2) * 0.12) / k ** 0.3
        out += env * np.sin(k * ph)
    if rough > 0:
        out *= 1 + rough * np.sign(np.sin(2 * np.pi * 30 * t))
    noise = S.bp(rng.standard_normal(n), 1500, 6000) * breath
    return (out / 6 + noise) * amp


def meow1():
    return S.norm(voice(0.62, [(0, 520), (0.35, 760), (1, 470)], [(0, 350), (0.2, 950), (0.75, 800), (1, 550)],
                        [(0, 2300), (0.2, 1700), (0.75, 1300), (1, 950)],
                        [(0, 0), (0.06, 1), (0.7, 0.9), (1, 0)]), 0.8)


def meow2():
    return S.norm(voice(0.85, [(0, 600), (0.3, 900), (0.8, 640), (1, 520)], [(0, 400), (0.25, 1000), (1, 600)],
                        [(0, 2400), (0.25, 1800), (1, 1000)], [(0, 0), (0.08, 0.9), (0.6, 1), (1, 0)], breath=0.07), 0.8)


def mrrp():
    x = voice(0.3, [(0, 380), (0.6, 540), (1, 600)], [(0, 450), (1, 800)], [(0, 1200), (1, 1900)],
              [(0, 0), (0.1, 1), (0.85, 0.9), (1, 0)], rough=0.6)
    return S.norm(x, 0.75)


def purr():
    sec = 2.4
    t = tt(sec)
    base = S.lp(rng.standard_normal(len(t)), 300)
    n = len(t)
    base = np.concatenate([base[n // 2:], base[:n // 2]])  # rotate so the loop seam is mid-noise
    pulses = 0.35 + 0.65 * np.abs(np.sin(np.pi * 25 * t)) ** 3
    breath = 0.55 + 0.45 * np.sin(2 * np.pi * t / sec - np.pi / 2) ** 2
    hum = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((50, 0.5), (100, 0.3), (150, 0.15)))
    x = (S.norm(base) * 0.8 + hum * 0.4) * pulses * breath
    return S.norm(x, 0.7)


def hiss():
    sec = 0.9
    t = tt(sec)
    x = S.bp(rng.standard_normal(len(t)), 2200, 8000) * np.minimum(1, t / 0.02) * np.exp(-t / 0.45)
    spit = S.hp(rng.standard_normal(len(t)), 3000) * np.exp(-t / 0.03) * 0.6
    return S.norm(x + spit, 0.75)


def boop():
    sec = 0.16
    t = tt(sec)
    f = 900 * np.exp(-t / 0.05) + 380
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.05) * np.minimum(1, t / 0.002)
    return S.norm(x, 0.7)


def combo():
    seq = [note("C6"), note("E6"), note("G6"), note("C7")]
    return S.norm(S.reverb(mix([(i * 0.06, bell(f, 0.6)) for i, f in enumerate(seq)], 0.9), 0.5, 0.2), 0.75)


def pour():
    sec = 1.0
    parts = []
    k = 0
    while k < 70:
        at = rng.uniform(0, 0.85) ** 1.3
        f = rng.uniform(2500, 6000)
        parts.append((at, tone(f, 0.03, 0.006, ((1, 1), (1.7, 0.5))) * rng.uniform(0.3, 1)))
        k += 1
    rattle = mix(parts, sec)
    shake = S.bp(rng.standard_normal(int(sec * SR)), 3000, 8000) * np.exp(-tt(sec) / 0.6) * 0.15
    return S.norm(rattle + shake, 0.7)


def crunch():
    sec = 0.25
    parts = [(rng.uniform(0, 0.15), S.bp(rng.standard_normal(int(0.03 * SR)), 1500, 5000) * np.exp(-tt(0.03) / 0.008))
             for _ in range(6)]
    return S.norm(mix(parts, sec), 0.55)


def cash():
    coins = mix([(0.03 * k, bell(rng.uniform(2600, 4300), 0.3) * 0.4) for k in range(6)], 0.9)
    ding = mix([(0, bell(note("E6"), 0.7)), (0.1, bell(note("B6"), 0.7) * 0.8)], 0.9)
    return S.norm(S.reverb(ding + coins, 0.5, 0.15), 0.75)


def swish():
    sec = 0.45
    n = int(sec * SR)
    t = tt(sec)
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    for i, f in enumerate(np.geomspace(800, 4000, 10)):
        a, b = int(i * n / 10), int((i + 1) * n / 10)
        out[a:b] = S.bp(noise, f * 0.6, f * 1.4)[a:b]
    sparkle = mix([(0.25 + 0.04 * k, bell(rng.uniform(3500, 6000), 0.25) * 0.15) for k in range(4)], sec)
    return S.norm(out * np.sin(np.pi * t / sec) + sparkle, 0.65)


def hack():
    """A hairball coming up: three throaty hacks and a 'ptoo'."""
    parts = []
    for k in range(3):
        sec = 0.16
        x = voice(sec, [(0, 260), (1, 200)], [(0, 500), (1, 450)], [(0, 1100), (1, 1000)],
                  [(0, 0), (0.15, 1), (1, 0)], breath=0.4, rough=0.8)
        parts.append((k * 0.24, x))
    pop = tone(500, 0.12, 0.04) * 0.6 + S.bp(rng.standard_normal(int(0.12 * SR)), 800, 3000) * np.exp(-tt(0.12) / 0.03) * 0.5
    parts.append((0.85, pop))
    return S.norm(mix(parts, 1.1), 0.8)


def thud():
    sec = 0.9
    t = tt(sec)
    low = S.lp(rng.standard_normal(len(t)), 200) * np.exp(-t / 0.08)
    crack = sum(tone(f, sec, 0.15, ((1, 1), (2.3, 0.4))) * a for f, a in ((900, 0.4), (1400, 0.3), (2100, 0.2)))
    dirt = S.bp(rng.standard_normal(len(t)), 1000, 5000) * np.exp(-t / 0.3) * 0.3
    return S.norm(S.norm(low) + S.norm(crack) * 0.5 + dirt, 0.8)


def whoosh():
    sec = 0.6
    n = int(sec * SR)
    t = tt(sec)
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    for i, f in enumerate(np.geomspace(400, 3000, 10)):
        a, b = int(i * n / 10), int((i + 1) * n / 10)
        out[a:b] = S.bp(noise, f * 0.6, f * 1.4)[a:b]
    return S.norm(out * np.sin(np.pi * t / sec) ** 1.5, 0.7)


def scratch():
    sec = 1.4
    parts = []
    for k in range(6):
        d = rng.uniform(0.12, 0.2)
        tk = tt(d)
        x = S.bp(rng.standard_normal(len(tk)), 1500, 6000) * np.sin(np.pi * tk / d) * (1 + 0.5 * np.sin(2 * np.pi * 60 * tk))
        parts.append((k * 0.22 + rng.uniform(0, 0.05), x * rng.uniform(0.6, 1)))
    return S.norm(S.reverb(mix(parts, sec), 0.6, 0.25, 3000), 0.7)


def sting():
    sec = 2.2
    t = tt(sec)
    cluster = sum(np.sin(2 * np.pi * f * t) for f in (55, 58.3, 82.4, 87.3)) * np.exp(-t / 1.2)
    f = 1800 * (2600 / 1800) ** (t / sec)
    screech = np.sin(2 * np.pi * np.cumsum(f) / SR) * (1 + 0.3 * np.sin(2 * np.pi * 7 * t)) * np.exp(-t / 0.7) * 0.15
    return S.norm(S.reverb(cluster * 0.5 + screech, 1.4, 0.35, 2500), 0.8)


def drone():
    """Creepy loop (seamless): detuned low tones and breathing noise."""
    sec = 8.0
    t = tt(sec)
    x = np.zeros(len(t))
    for f, a in ((41.25, 0.6), (41.5, 0.5), (61.875, 0.3), (82.5, 0.25), (123.75, 0.08)):
        x += a * np.sin(2 * np.pi * f * t)
    breath = S.bp(rng.standard_normal(len(t)), 200, 900)
    n = len(t)
    breath = breath * (0.5 + 0.5 * np.sin(2 * np.pi * t / 4) ** 2)
    xfade = np.minimum(1, np.minimum(t, sec - t) / 0.5)
    breath = breath * xfade + np.concatenate([breath[n // 2:], breath[:n // 2]]) * (1 - xfade)
    return S.norm(x * 0.7 + S.norm(breath) * 0.25, 0.6)


def tap():
    return S.norm(mix([(0, tone(1200, 0.06, 0.015)), (0, tone(2400, 0.04, 0.008) * 0.3)], 0.06), 0.45)


def splat():
    sec = 0.35
    t = tt(sec)
    f = 300 * np.exp(-t / 0.08) + 90
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.09)
    wet = S.bp(rng.standard_normal(len(t)), 500, 2500) * np.exp(-t / 0.05) * 0.5
    return S.norm(x + wet, 0.6)


# ----------------------------------------------------------------------------- music: a cozy lo-fi loop
def epiano(f, sec):
    t = tt(sec)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) + 0.08 * np.sin(2 * np.pi * 3 * f * t)
    trem = 1 + 0.08 * np.sin(2 * np.pi * 4.5 * t)
    return x * trem * np.exp(-t / 1.6) * np.minimum(1, t / 0.008)


def marimba(f, sec=0.6):
    t = tt(sec)
    return (np.sin(2 * np.pi * f * t) + 0.25 * np.sin(2 * np.pi * 4 * f * t) * np.exp(-t / 0.05)) * np.exp(-t / 0.28) \
        * np.minimum(1, t / 0.002)


def music():
    bpm = 84
    beat = 60 / bpm
    bars = 16
    total = bars * 4 * beat
    n = int(round(total * SR))
    out = np.zeros(n)

    def add(at, x, gain=1.0):
        a = int(at * SR) % n
        m = len(x)
        end = a + m
        if end <= n:
            out[a:end] += x * gain
        else:
            out[a:] += x[:n - a] * gain
            out[:end - n] += x[n - a:] * gain

    chords = [["F3", "A3", "C4", "E4"], ["E3", "G3", "B3", "D4"], ["D3", "F3", "A3", "C4"], ["C3", "E3", "G3", "B3"]]
    roots = ["F2", "E2", "D2", "C2"]
    for bar in range(bars):
        ch = chords[(bar // 2) % 4]
        t0 = bar * 4 * beat
        for hit in (0, 2.5):
            for i, nm in enumerate(ch):
                add(t0 + hit * beat + i * 0.012, epiano(note(nm), 2.2), 0.16)
        bass = roots[(bar // 2) % 4]
        for b in (0, 1.5, 2.5):
            t = tt(0.7)
            add(t0 + b * beat, np.sin(2 * np.pi * note(bass) * t) * np.exp(-t / 0.35) * np.minimum(1, t / 0.01), 0.42)
        # drums: kick, soft snare, swung hats
        for b in (0, 2.0, 2.75):
            t = tt(0.3)
            f = 120 * np.exp(-t / 0.03) + 45
            add(t0 + b * beat, np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.12), 0.55)
        for b in (1, 3):
            t = tt(0.25)
            add(t0 + b * beat, S.bp(rng.standard_normal(len(t)), 1200, 6000) * np.exp(-t / 0.06), 0.18)
        for k in range(8):
            swing = 0.08 if k % 2 else 0
            t = tt(0.06)
            add(t0 + (k * 0.5 + swing) * beat, S.hp(rng.standard_normal(len(t)), 7000) * np.exp(-t / 0.015),
                0.06 if k % 2 else 0.09)
    # a playful melody in the second half (pentatonic)
    mel = ["A5", "C6", "D6", "C6", "A5", "G5", "F5", "G5", "A5", "C6", "F6", "E6", "D6", "C6", "A5", "C6"]
    for i, nm in enumerate(mel):
        add(8 * 4 * beat + i * 2 * beat + (beat * 0.5 if i % 3 == 2 else 0), marimba(note(nm)), 0.2)
    # vinyl crackle
    crack = np.zeros(n)
    idx = rng.integers(0, n, 900)
    crack[idx] = rng.uniform(-1, 1, len(idx))
    out += S.lp(crack, 4000) * 0.15
    # circular reverb so the loop stays seamless
    tiled = np.concatenate([out, out, out])
    wet = S.reverb(tiled, 0.6, 0.18, 3500)
    return S.norm(wet[n:2 * n], 0.6)


def main():
    fx = [("Meow1", meow1()), ("Meow2", meow2()), ("Mrrp", mrrp()), ("Purr", purr()), ("Hiss", hiss()), ("Boop", boop()),
          ("Combo", combo()), ("Pour", pour()), ("Crunch", crunch()), ("Cash", cash()), ("Swish", swish()),
          ("Hack", hack()), ("Thud", thud()), ("Whoosh", whoosh()), ("Scratch", scratch()), ("Sting", sting()),
          ("Tap", tap()), ("Splat", splat())]
    loops = [("Music", music()), ("Drone", drone())]
    r1 = S.sheet("larry", fx)
    r2 = S.sheet("larry_music", loops)
    with open(os.path.join(S.OUT, "regions.json"), "w") as fh:
        json.dump({"Larry": r1, "LarryMusic": r2}, fh, indent=1)


if __name__ == "__main__":
    main()
