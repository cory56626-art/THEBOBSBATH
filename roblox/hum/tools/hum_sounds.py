"""Synthesise every sound in THE HUM from scratch (no samples), packed into 4 "sound sheets" (Roblox limits audio
uploads, so each sheet holds many sounds back to back and the game plays slices of it).

    python3 tools/hum_sounds.py        # build/sounds/{steps,ui,entity,world}.ogg + regions.json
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
from sounds import SR, bp, decay, env, hp, jitter, lp, noise, norm, peak, reverb, saw, t, tanh_drive  # noqa: E402

S.OUT = os.path.join(ROOT, "build", "sounds")
rng = np.random.default_rng(4417)


def room(x, wet=0.22, size=0.9):
    """The Yellow Rooms: a dry, low-ceilinged office space with a carpet that eats the highs."""
    return reverb(x, size, wet, 2200)


def mix_at(out, x, at):
    s = int(at * SR)
    n = min(len(x), len(out) - s)
    if n > 0:
        out[s:s + n] += x[:n]
    return out


# ----------------------------------------------------------------------------- steps
def carpet_step(kind="walk"):
    """A shoe on damp office carpet: a dull padded thud and a faint fibre scuff, no click."""
    n = int(0.3 * SR)
    loud = {"walk": 0.7, "run": 1.0, "crouch": 0.3}[kind]
    tt = t(0.3)
    thud = np.sin(2 * np.pi * np.cumsum(rng.uniform(70, 95) * np.exp(-tt * 11) + 40) / SR) * decay(n, 0.03)
    pad = lp(bp(noise(0.3), 120, 700), 900) * decay(n, 0.022)
    fibre = bp(noise(0.3), 1500, 4500) * decay(n, 0.04) * (0.08 if kind != "crouch" else 0.03)
    x = thud * 0.9 + pad + fibre
    if kind == "run":
        x = mix_at(x, (pad * 0.5 + thud * 0.4)[: n - int(0.04 * SR)], 0.04)
    return norm(room(lp(x, 2200), 0.12, 0.4), 0.9 * loud)


def wet_step():
    """Soaked carpet: a squelch (water pushed out of the pile) and a few bubbly pops."""
    n = int(0.42 * SR)
    tt = t(0.42)
    squelch = bp(noise(0.42), 300, 1800) * env(n, 0.03, True, 2.4)
    squelch *= 1 + 0.6 * np.sin(2 * np.pi * np.cumsum(30 + 40 * np.exp(-tt * 9)) / SR)
    thud = np.sin(2 * np.pi * np.cumsum(80 * np.exp(-tt * 10) + 40) / SR) * decay(n, 0.03)
    x = squelch * 0.8 + thud * 0.6
    for _ in range(rng.integers(2, 5)):
        f = rng.uniform(700, 1600)
        m = int(0.05 * SR)
        pop = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.6, m)) / SR) * decay(m, 0.01) * 0.3
        x = mix_at(x, pop, rng.uniform(0.04, 0.25))
    return norm(room(lp(x, 4000), 0.14, 0.4), 0.85)


# ----------------------------------------------------------------------------- ui / camera
def shutter():
    """A small film camera: mirror slap, shutter clack, then the wind lever ratchet."""
    out = np.zeros(int(0.75 * SR))
    for at, f, amp in ((0.0, 2600, 1.0), (0.045, 1800, 0.8)):
        m = int(0.06 * SR)
        imp = np.zeros(m)
        imp[0] = 1
        clack = peak(imp, f, 9) * 3 + peak(imp, f * 0.42, 5) * 2 + bp(noise(0.06), 2000, 8000) * decay(m, 0.004)
        out = mix_at(out, clack * decay(m, 0.012) * amp, at)
    for k in range(7):  # ratchet
        m = int(0.03 * SR)
        imp = np.zeros(m)
        imp[0] = 1
        tick = peak(imp, 3400 + k * 60, 14) * decay(m, 0.004)
        out = mix_at(out, tick * 0.5, 0.25 + k * 0.045)
    out = mix_at(out, bp(noise(0.3), 400, 2500) * env(int(0.3 * SR), 0.1, True, 2) * 0.12, 0.24)
    return norm(room(out, 0.12, 0.3), 0.8)


def cloth(length=0.25, up=True):
    n = int(length * SR)
    x = bp(noise(length), 600 if up else 400, 3500) * np.sin(np.pi * np.linspace(0, 1, n)) ** 2
    return norm(x, 0.35)


def sting():
    """A hit for being caught: a low boom, a detuned cluster and a scrape."""
    n = int(2.4 * SR)
    tt = t(2.4)
    boom = np.sin(2 * np.pi * np.cumsum(55 * np.exp(-tt * 3) + 32) / SR) * decay(n, 0.5)
    cluster = sum(saw(np.full(n, f) * jitter(n, 4, 0.006)) for f in (146.8, 155.6, 207.7, 220.0, 311.1))
    cluster = lp(cluster, 2400) * env(n, 0.02, True, 2.5) * 0.5
    scrape = bp(noise(2.4), 2500, 7000) * decay(n, 0.2) * 0.5
    return norm(room(boom + cluster + scrape, 0.3, 1.4), 0.95)


def logged():
    """A pen scratch and a soft paper tick: it's in the book."""
    out = np.zeros(int(0.6 * SR))
    for k in range(3):
        m = int(0.08 * SR)
        s = bp(noise(0.08), 2500 + k * 500, 7000) * np.sin(np.pi * np.linspace(0, 1, m)) ** 2 * 0.5
        out = mix_at(out, s, 0.05 + k * 0.09)
    m = int(0.25 * SR)
    chime = (np.sin(2 * np.pi * 880 * t(0.25)) + 0.4 * np.sin(2 * np.pi * 1320 * t(0.25))) * decay(m, 0.08) * 0.35
    out = mix_at(out, chime, 0.32)
    return norm(room(out, 0.2, 0.6), 0.6)


# ----------------------------------------------------------------------------- entities
def sonar_click():
    """The Listener's click: a hard tongue click that rings down the halls."""
    n = int(0.2 * SR)
    imp = np.zeros(n)
    imp[0] = 1
    x = peak(imp, 2900, 10) * 3 + peak(imp, 1100, 5) * 2 + peak(imp, 5200, 16)
    x = x * decay(n, 0.018) + bp(noise(0.2), 1500, 6000) * decay(n, 0.003) * 0.5
    return norm(reverb(x, 2.2, 0.55, 3500), 0.95)


def plastic_creak(length=0.5):
    """A mannequin joint taking weight: stiff plastic, a dry stick-slip squeak."""
    n = int(length * SR)
    rate = 38 * jitter(n, 6, 0.35)
    pulses = (np.sin(2 * np.pi * np.cumsum(rate) / SR) > 0.93).astype(float)
    body = np.zeros(n)
    for f, q in ((420, 6), (1150, 9), (2300, 12)):
        body += peak(pulses, f * rng.uniform(0.9, 1.1), q)
    body *= np.sin(np.pi * np.linspace(0, 1, n)) ** 0.8
    return norm(room(lp(body, 4000), 0.15, 0.4), 0.7)


def bare_thump(heavy=1.0):
    """The Pacer's bare feet slapping the carpet at a flat-out sprint."""
    n = int(0.35 * SR)
    tt = t(0.35)
    thud = np.sin(2 * np.pi * np.cumsum(60 * np.exp(-tt * 9) + 34) / SR) * decay(n, 0.06) * heavy
    slap = bp(noise(0.35), 400, 2600) * decay(n, 0.012) * 0.9
    return norm(room(thud + slap, 0.2, 0.6), 0.95)


def soft_step():
    n = int(0.25 * SR)
    x = lp(bp(noise(0.25), 90, 500), 600) * decay(n, 0.03) + bp(noise(0.25), 800, 2400) * decay(n, 0.01) * 0.15
    return norm(room(x, 0.15, 0.4), 0.6)


def wheeze(length=1.9):
    """A ragged, whistling gasp in, a wet rattle out."""
    n = int(length * SR)
    tt = t(length)
    half = n // 2
    inhale = bp(noise(length), 900, 4200) * np.r_[np.linspace(0, 1, half) ** 1.5, np.zeros(n - half)]
    whistle = np.sin(2 * np.pi * np.cumsum(np.linspace(1350, 1650, n) * jitter(n, 9, 0.03)) / SR)
    whistle *= np.r_[np.linspace(0, 0.35, half), np.zeros(n - half)]
    exhale = bp(noise(length), 250, 1600) * np.r_[np.zeros(half), env(n - half, 0.08, True, 1.5)]
    rattle = 1 + 0.7 * np.sign(np.sin(2 * np.pi * np.cumsum(26 * jitter(n, 6, 0.3)) / SR))
    x = inhale + whistle + exhale * (0.6 + 0.4 * rattle)
    return norm(room(x, 0.25, 0.8), 0.9)


def breath_slow():
    return S.breath("out", 1.6, 0.6)


# ----------------------------------------------------------------------------- the building
def hum_loop(length=31.0):
    """THE HUM: fluorescent ballasts (120 Hz and its harmonics), a thin buzz, the air handling far away."""
    n = int(length * SR)
    tt = t(length)
    mains = sum(np.sin(2 * np.pi * f * tt + rng.uniform(0, 6)) * a
                for f, a in ((60, 0.25), (120, 0.6), (180, 0.18), (240, 0.3), (360, 0.08), (480, 0.05)))
    mains *= 1 + 0.08 * np.sin(2 * np.pi * 0.07 * tt)
    buzz = bp(noise(length), 2800, 4200) * 0.05 * (1 + 0.5 * np.sin(2 * np.pi * 0.23 * tt))
    air = lp(noise(length), 180) * 2.2
    x = mains * 0.35 + buzz + air * 0.5
    x = room(x, 0.2, 1.2)[:n]
    fade = int(2 * SR)
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[n - fade:] * np.linspace(1, 0, fade)
    return norm(x[: n - fade], 0.6)


def buzz(length=1.2):
    """A tube about to go: a stuttering electrical buzz."""
    n = int(length * SR)
    tt = t(length)
    tone = tanh_drive(np.sin(2 * np.pi * 120 * tt) + 0.5 * np.sin(2 * np.pi * 240 * tt), 4) * 0.5
    tone += bp(noise(length), 2000, 6000) * 0.3
    gate = np.repeat(rng.random(int(length * 30) + 1) > 0.35, int(SR / 30) + 1)[:n]
    return norm(room(lp(tone * gate, 6000), 0.15, 0.5), 0.75)


def power_down():
    """A relay clunks and the ballasts wind down."""
    n = int(1.6 * SR)
    tt = t(1.6)
    clunk = S.metal_clank(120, 0.2)[: int(0.4 * SR)] * 0.8
    f = 120 * np.exp(-tt * 1.6) + 20
    wind = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 2) * 0.6
    x = mix_at(wind, clunk, 0)
    return norm(room(x, 0.3, 1.0), 0.85)


def bang():
    """Something heavy falling, far away in the rooms."""
    n = int(2.0 * SR)
    tt = t(2.0)
    x = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-tt * 6) + 30) / SR) * decay(n, 0.15)
    x += lp(noise(2.0), 900) * decay(n, 0.08) * 0.8
    return norm(reverb(lp(x, 1500), 2.0, 0.55, 1500), 0.9)


def distant_door():
    x = S.metal_clank(95, 0.1)
    return norm(reverb(lp(x, 1200), 1.8, 0.6, 1400), 0.7)


def phone():
    """An old desk phone ringing twice, in an empty room."""
    out = np.zeros(int(4.2 * SR))
    for start in (0.0, 2.2):
        n = int(1.2 * SR)
        tt = t(1.2)
        bell = (np.sin(2 * np.pi * 1200 * tt) + 0.6 * np.sin(2 * np.pi * 1520 * tt)) * (
            0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 20 * tt)))
        out = mix_at(out, bell * env(n, 0.01, True, 0.4) * 0.5, start)
    return norm(room(lp(out, 5000), 0.3, 1.0), 0.75)


def vending(length=8.0):
    n = int(length * SR)
    tt = t(length)
    x = np.sin(2 * np.pi * 50 * tt) * 0.5 + np.sin(2 * np.pi * 100 * tt) * 0.3 + lp(noise(length), 300) * 1.2
    x *= 1 + 0.15 * np.sin(2 * np.pi * 0.5 * tt)
    fade = int(0.5 * SR)
    x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[n - fade:] * np.linspace(1, 0, fade)
    return norm(x[: n - fade], 0.5)


def drips(length=6.0):
    n = int(length * SR)
    out = np.zeros(n)
    pos = 0.2
    while pos < length - 0.5:
        f = rng.uniform(900, 1700)
        m = int(0.25 * SR)
        d = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.7, m)) / SR) * decay(m, 0.02) * rng.uniform(0.4, 1)
        out = mix_at(out, d, pos)
        pos += rng.uniform(0.35, 1.1)
    return norm(room(out, 0.3, 0.8)[:n], 0.6)


def cooler(length=6.0):
    n = int(length * SR)
    out = lp(noise(length), 200) * 0.4
    for at in (1.0, 3.6):
        m = int(1.0 * SR)
        g = np.zeros(m)
        pos = 0.0
        while pos < 0.9:
            f = rng.uniform(250, 600)
            k = int(0.12 * SR)
            b = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, k)) / SR) * decay(k, 0.03)
            g = mix_at(g, b * rng.uniform(0.4, 1), pos)
            pos += rng.uniform(0.05, 0.15)
        out = mix_at(out, g, at)
    return norm(room(out, 0.2, 0.6)[:n], 0.5)


def main():
    steps = [*[(f"Walk{i}", carpet_step("walk")) for i in range(1, 5)],
             *[(f"Run{i}", carpet_step("run")) for i in range(1, 5)],
             *[(f"Crouch{i}", carpet_step("crouch")) for i in range(1, 3)],
             *[(f"Wet{i}", wet_step()) for i in range(1, 4)]]
    ui = [("Shutter", shutter()), ("FlashClick", S.flashlight_click()), ("CamUp", cloth(0.22, True)),
          ("CamDown", cloth(0.2, False)), ("Panting", S.panting()), ("Heartbeat", S.heartbeat()),
          ("Sting", sting()), ("Logged", logged())]
    entity = [("Click", sonar_click()), ("Creak1", plastic_creak(0.45)), ("Creak2", plastic_creak(0.6)),
              ("Thump1", bare_thump(1.0)), ("Thump2", bare_thump(0.85)), ("Wheeze", wheeze()),
              ("SoftStep1", soft_step()), ("SoftStep2", soft_step()), ("Breath", breath_slow())]
    world = [("Hum", hum_loop()), ("Buzz", buzz()), ("PowerDown", power_down()), ("Bang", bang()),
             ("DistantDoor", distant_door()), ("Phone", phone()), ("Vending", vending()), ("Drip", drips()),
             ("Cooler", cooler())]
    regions = {"Steps": S.sheet("steps", steps), "Ui": S.sheet("ui", ui), "Entity": S.sheet("entity", entity),
               "World": S.sheet("world", world)}
    with open(os.path.join(S.OUT, "regions.json"), "w") as fh:
        json.dump(regions, fh, indent=1)


if __name__ == "__main__":
    main()
