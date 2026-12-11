"""Synthesise every sound in THE PACER from scratch (no samples), packed into 2 "sound sheets" (Roblox limits audio
uploads, so each sheet holds many sounds back to back and the game plays slices of it).

    python3 tools/pacer_sounds.py      # build/sounds/{pacer,world}.ogg + regions.json
    python3 tools/upload_sounds.py     # uploads them and writes src/ReplicatedStorage/SoundBank.luau

The footsteps are the point: Elias Vane first noticed it by how loud they were. Each one is a 7'9" body coming down
on concrete: a sub-bass drop you feel, a hard slap, the ceiling panels rattling, and the hall throwing it back.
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
rng = np.random.default_rng(1107)


def mix_at(out, x, at, gain=1.0):
    s = int(at * SR)
    n = min(len(x), len(out) - s)
    if n > 0:
        out[s:s + n] += x[:n] * gain
    return out


def pad(x, sec):
    n = int(sec * SR)
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[:n] if len(x) < n else x[:n]


def hall(x, wet=0.35, size=1.6):
    """Level 1: long, low concrete halls. Steps come back off the far walls."""
    return reverb(x, size, wet, 2600)


def loopable(x, fade=1.5):
    """Crossfade the end into the start so the slice loops without a click."""
    n, f = len(x), int(fade * SR)
    x = x.copy()
    x[:f] = x[:f] * np.linspace(0, 1, f) + x[n - f:] * np.linspace(1, 0, f)
    return x[: n - f]


# ----------------------------------------------------------------------------- the Pacer
def step(heavy=1.0, run=False):
    """One footfall of something that weighs far too much: felt as much as heard."""
    length = 1.6 if not run else 1.1
    n = int(length * SR)
    tt = t(length)
    f0 = rng.uniform(44, 56) * (1.1 if run else 1.0)
    # the floor taking it: a sub-bass drop, then the slab ringing low
    sub = np.sin(2 * np.pi * np.cumsum(f0 * 2.4 * np.exp(-tt * 16) + f0) / SR) * decay(n, 0.16 if not run else 0.1)
    body = np.sin(2 * np.pi * np.cumsum(f0 * 2.1 * np.exp(-tt * 9) + f0 * 1.9) / SR) * decay(n, 0.07) * 0.6
    # the slap: carpet-skin on concrete, hard and wide
    slap = bp(noise(length), 180, 2600) * decay(n, 0.018 if not run else 0.013) * (1.1 if run else 0.8)
    crack = hp(noise(length), 2500) * decay(n, 0.004) * 0.35
    # a phone speaker can't play the sub, so the weight has to be in the low mids too: a deep wooden knock
    knock = lp(bp(noise(length), 140, 600), 800) * decay(n, 0.05) * 1.1
    knock += np.sin(2 * np.pi * np.cumsum(f0 * 4 * np.exp(-tt * 12) + f0 * 3.6) / SR) * decay(n, 0.06) * 0.5
    # grit under the foot (a drag on the way down)
    grit = bp(noise(length), 900, 4000) * env(n, 0.01, True, 6) * decay(n, 0.05) * 0.12
    x = sub * 1.3 + body + knock + slap + crack + grit
    # the ceiling panels rattling in their frames a moment later
    rattle = np.zeros(n)
    for _ in range(int(rng.integers(5, 10))):
        tick = bp(noise(0.03), 2200, 6500) * decay(int(0.03 * SR), 0.004)
        mix_at(rattle, tick, 0.04 + rng.uniform(0, 0.22), rng.uniform(0.04, 0.12))
    x += rattle
    x = tanh_drive(x * 1.2, 2.4)  # pushed hard, like it's clipping the room
    x = hall(lp(x, 5200), 0.38 if not run else 0.3, 1.8 if not run else 1.3)
    return norm(pad(x, length + 0.6), 0.98 * heavy)


def pull_click():
    """The pull-chain: the knob's ball chain tugs, and the switch inside the socket snaps over."""
    n = int(0.7 * SR)
    tt = t(0.7)
    tug = np.zeros(n)
    for k in range(7):
        tick = hp(noise(0.012), 3500) * decay(int(0.012 * SR), 0.0015)
        mix_at(tug, tick, 0.004 * k + rng.uniform(0, 0.003), 0.2)
    snap = hp(noise(0.7), 1200) * decay(n, 0.0025) * 1.6
    ring = sum(np.sin(2 * np.pi * f * tt + rng.uniform(0, 6)) * a * decay(n, d)
               for f, a, d in ((2950, 0.25, 0.03), (4710, 0.18, 0.02), (6120, 0.1, 0.015)))
    clunk = np.sin(2 * np.pi * np.cumsum(260 * np.exp(-tt * 40) + 140) / SR) * decay(n, 0.02) * 0.5
    x = mix_at(tug, snap + ring + clunk, 0.035)
    return norm(hall(x, 0.3, 1.4), 0.95)


def bulb_buzz(length=6.0):
    """The filament, too hot: a mains buzz with a crackle in it (a loop)."""
    n = int(length * SR)
    tt = t(length)
    wob = jitter(n, 0.8, 0.01)
    tone = tanh_drive(np.sin(2 * np.pi * np.cumsum(120 * wob) / SR) + 0.6 * np.sin(2 * np.pi * np.cumsum(240 * wob) / SR)
                      + 0.3 * np.sin(2 * np.pi * np.cumsum(360 * wob) / SR), 3) * 0.45
    fizz = bp(noise(length), 3000, 7000) * 0.05 * (1 + 0.6 * np.sin(2 * np.pi * 0.31 * tt))
    crackle = np.zeros(n)
    for _ in range(int(length * 9)):
        c = hp(noise(0.006), 2000) * decay(int(0.006 * SR), 0.001)
        mix_at(crackle, c, rng.uniform(0, length - 0.01), rng.uniform(0.05, 0.25))
    x = tone + fizz + crackle
    return norm(loopable(lp(x, 5000), 1.0), 0.75)


def zap():
    """It sees you: the bulb surges, a rising electrical shriek that cuts out."""
    length = 1.0
    n = int(length * SR)
    tt = t(length)
    f = 120 * (1 + 3 * tt ** 1.5)
    tone = tanh_drive(saw(f) * 0.6 + np.sin(2 * np.pi * np.cumsum(f * 2.01) / SR) * 0.4, 5)
    arc = bp(noise(length), 1500, 8000) * (0.4 + 0.6 * (rng.random(n) > 0.6))
    e = env(n, 0.55, True, 3)
    x = (tone * 0.6 + arc * 0.5) * e
    x[int(0.72 * SR):] *= decay(n - int(0.72 * SR), 0.02)
    return norm(hall(x, 0.3, 1.2), 0.9)


def chain_rattle(length=0.6, density=40):
    """Ball chain swinging and slapping on itself: lots of tiny bright ticks."""
    n = int(length * SR)
    x = np.zeros(n)
    for _ in range(density):
        d = 0.01
        tick = bp(noise(d), 3000, 9000) * decay(int(d * SR), 0.0016)
        tone = np.sin(2 * np.pi * rng.uniform(4800, 7400) * t(d)) * decay(int(d * SR), 0.003) * 0.4
        mix_at(x, tick + tone, rng.beta(1.4, 2.2) * (length - d), rng.uniform(0.2, 1.0))
    return norm(reverb(x, 0.6, 0.2, 6000), 0.8)


def slam():
    """Running into a wall at 30 mph: a boom you feel, plaster crunching, everything shaking."""
    length = 2.2
    n = int(length * SR)
    tt = t(length)
    boom = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-tt * 8) + 34) / SR) * decay(n, 0.3) * 1.4
    hit = bp(noise(length), 120, 3000) * decay(n, 0.04)
    crunch = np.zeros(n)
    for _ in range(40):
        c = bp(noise(0.02), 800, 5000) * decay(int(0.02 * SR), 0.004)
        mix_at(crunch, c, rng.exponential(0.12), rng.uniform(0.1, 0.4))
    debris = bp(noise(length), 1500, 6000) * env(n, 0.05, True, 4) * 0.12
    x = tanh_drive(boom + hit + crunch + debris, 2.0)
    x = mix_at(x, chain_rattle(0.8, 50) * 0.5, 0.05)
    return norm(hall(lp(x, 6000), 0.4, 2.0), 1.0)


def grab():
    """The strings whip out and pull tight round you: a whoosh, the chains, a cinch you can hear."""
    length = 1.4
    n = int(length * SR)
    tt = t(length)
    whoosh = bp(noise(length), 300, 2500) * np.exp(-((tt - 0.18) / 0.09) ** 2) * 1.2
    x = whoosh + pad(chain_rattle(0.9, 70), length) * 0.9
    cinch = np.sin(2 * np.pi * np.cumsum(np.linspace(300, 900, n)) / SR) * env(n, 0.25, True, 1.5) * 0.25
    cinch *= (tt > 0.3) * jitter(n, 30, 0.3)
    x += bp(cinch + noise(length) * 0.05, 250, 2400)
    return norm(hall(x, 0.25, 1.1), 0.95)


def sting():
    """When it takes you: a filament screech over a dissonant cluster and a low hit."""
    length = 3.2
    n = int(length * SR)
    tt = t(length)
    hit = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-tt * 5) + 38) / SR) * decay(n, 0.5)
    cluster = sum(np.sin(2 * np.pi * f * tt * jitter(n, 3, 0.004)) for f in (466.2, 493.9, 523.3, 698.5, 740.0)) * 0.15
    cluster *= env(n, 0.04, True, 1.6)
    screech = bp(saw(2600 * jitter(n, 7, 0.06)) * 0.5 + noise(length) * 0.3, 2000, 7000) * env(n, 0.02, True, 2.5) * 0.6
    x = tanh_drive(hit * 1.2 + cluster + screech, 1.8)
    return norm(hall(x, 0.45, 2.2), 1.0)


# ----------------------------------------------------------------------------- Level 1
def hum_loop(length=24.0):
    """The fluorescents: 120 Hz ballasts and their harmonics, a thin buzz, air moving somewhere."""
    n = int(length * SR)
    tt = t(length)
    mains = sum(np.sin(2 * np.pi * f * tt + rng.uniform(0, 6)) * a
                for f, a in ((60, 0.25), (120, 0.6), (180, 0.18), (240, 0.3), (360, 0.08), (480, 0.05)))
    mains *= 1 + 0.08 * np.sin(2 * np.pi * 0.07 * tt)
    fizz = bp(noise(length), 2800, 4200) * 0.05 * (1 + 0.5 * np.sin(2 * np.pi * 0.23 * tt))
    air = lp(noise(length), 180) * 2.2
    x = reverb(mains * 0.35 + fizz + air * 0.5, 1.2, 0.2, 2200)[:n]
    return norm(loopable(x, 2.0), 0.6)


def flicker():
    """A tube stutters off and back: ballast tick and a buzz cut short."""
    length = 0.4
    n = int(length * SR)
    tt = t(length)
    tone = tanh_drive(np.sin(2 * np.pi * 120 * tt) + 0.5 * np.sin(2 * np.pi * 240 * tt), 4) * 0.4
    gate = np.repeat(rng.random(int(length * 40) + 1) > 0.5, int(SR / 40) + 1)[:n]
    tick = hp(noise(length), 2500) * decay(n, 0.003)
    return norm(lp(reverb(tone * gate * env(n, 0.005, True, 1) + tick * 0.5, 0.5, 0.2, 4000), 7000), 0.7)


def door_rip():
    """It pulls a cabinet open: the latch tears, the door bangs back against the next one."""
    length = 1.3
    n = int(length * SR)
    x = np.zeros(n)
    tear = bp(noise(0.25), 1200, 6000) * env(int(0.25 * SR), 0.01, True, 3) * 0.6
    mix_at(x, tear, 0)
    mix_at(x, S.metal_clank(140, 0.8), 0.03, 1.0)
    mix_at(x, S.metal_clank(190, 0.6), 0.32, 0.8)
    return norm(hall(x, 0.3, 1.2), 0.95)


def heartbeat_loop():
    """One heartbeat in a 1 s slice: looped, its speed sets the pulse."""
    return pad(S.heartbeat(), 1.0)


def drone(length=12.0):
    """The chase: a low, beating drone with a pulse in it (a loop)."""
    n = int(length * SR)
    tt = t(length)
    x = sum(saw(np.full(n, f) * jitter(n, 0.4, 0.003)) * a for f, a in ((41.2, 0.5), (43.65, 0.45), (61.7, 0.25)))
    x = lp(x, 400)
    pulse = 0.6 + 0.4 * np.sin(2 * np.pi * 2.0 * tt) ** 8
    hiss = bp(noise(length), 3000, 6000) * 0.03
    x = x * pulse + hiss
    return norm(loopable(reverb(x, 1.5, 0.3, 1500)[:n], 1.5), 0.7)


def spotted():
    """Your own sharp breath in, and a string hit: it's seen you."""
    length = 1.4
    n = int(length * SR)
    tt = t(length)
    gasp = S.breath("in", 0.35, 1.2)
    strings = sum(saw(np.full(n, f) * jitter(n, 6, 0.004)) for f in (880, 932.3, 1244.5)) * env(n, 0.005, True, 2.4)
    strings = bp(strings, 600, 5000) * 0.35
    x = mix_at(strings, gasp, 0, 0.8)
    x += np.sin(2 * np.pi * np.cumsum(80 * np.exp(-tt * 6) + 40) / SR) * decay(n, 0.25) * 0.6
    return norm(reverb(x, 1.0, 0.3, 4000), 0.9)


def main():
    pacer = [*[(f"Step{i}", step(rng.uniform(0.92, 1.0))) for i in range(1, 5)],
             *[(f"Run{i}", step(1.0, run=True)) for i in range(1, 4)],
             ("Click", pull_click()), ("Buzz", bulb_buzz()), ("Zap", zap()),
             ("Chain1", chain_rattle(0.6, 36)), ("Chain2", chain_rattle(0.5, 28)),
             ("Slam", slam()), ("Grab", grab()), ("Sting", sting())]
    world = [("Hum", hum_loop()), ("Flicker", flicker()), ("DoorOpen", S.locker_open()),
             ("DoorClose", S.locker_close()), ("DoorRip", door_rip()), ("Heartbeat", heartbeat_loop()),
             ("Panting", S.panting()), ("Drone", drone()), ("Spotted", spotted())]
    regions = {"Pacer": S.sheet("pacer", pacer), "World": S.sheet("world", world)}
    with open(os.path.join(S.OUT, "regions.json"), "w") as fh:
        json.dump(regions, fh, indent=1)


if __name__ == "__main__":
    main()
