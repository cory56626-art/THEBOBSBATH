"""Build BONEBREAK's sound sheets from real recordings instead of synthesis.

Every source is a CC0 (public domain) recording on Freesound: the licence is checked on each sound's page before it is
used, and SOUND_CREDITS.md lists them all anyway. Each sound is cut to its event, cleaned (rumble filtered,
clipped peaks avoided), levelled to its sheet's loudness, faded, and some are layered (a bone break gets a meaty body
under the crack, a bat hit a low thud under the smack, a headshot a skull crack under the impact).

    python3 tools/real_sounds.py          # downloads (cached in build/sounds/src), writes build/sounds/*.ogg,
                                          # regions.json, and SOUND_CREDITS.md
    python3 tools/upload_sounds.py        # uploads the changed sheets, lets the game use them, writes SoundBank.luau
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys

import numpy as np
from scipy import signal
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "build", "sounds")
SRC = os.path.join(OUT, "src")
SR = 44100


# ---------------------------------------------------------------------------------------------- sources
def fetch(url: str) -> str:
    return subprocess.run(["curl", "-s", "-m", "40", "-L", url], capture_output=True, text=True).stdout


def source(sid: int) -> str:
    """The recording's file, downloaded once; refuses anything that isn't CC0."""
    os.makedirs(SRC, exist_ok=True)
    meta_path = os.path.join(SRC, "meta.json")
    meta = json.load(open(meta_path)) if os.path.exists(meta_path) else {}
    path = os.path.join(SRC, f"{sid}.mp3")
    if str(sid) in meta and os.path.exists(path):
        return path
    page = fetch(f"https://freesound.org/s/{sid}/")
    lic = re.search(r"(creativecommons\.org/(?:publicdomain/zero|licenses/[a-z-]+)/[0-9.]+)", page)
    mp3 = re.search(r'data-mp3="([^"]+)"', page)
    title = re.search(r'data-title="([^"]*)"', page)
    user = re.search(r'data-username="([^"]+)"', page)
    if not lic or "publicdomain/zero" not in lic.group(1) or not mp3:
        raise SystemExit(f"freesound {sid}: not CC0 ({lic.group(1) if lic else 'no licence found'}), not used")
    subprocess.run(["curl", "-s", "-m", "60", "-o", path, mp3.group(1).replace("-lq.mp3", "-hq.mp3")], check=True)
    meta[str(sid)] = {"title": title.group(1) if title else "", "user": user.group(1) if user else "",
                      "license": "CC0 1.0", "url": f"https://freesound.org/s/{sid}/"}
    json.dump(meta, open(meta_path, "w"), indent=1)
    return path


_cache: dict[int, np.ndarray] = {}


def load(sid: int) -> np.ndarray:
    if sid not in _cache:
        pcm = subprocess.run(["ffmpeg", "-v", "error", "-i", source(sid), "-ac", "1", "-ar", str(SR), "-f", "f32le",
                              "-"], capture_output=True, check=True).stdout
        x = np.frombuffer(pcm, dtype=np.float32).astype(np.float64)
        _cache[sid] = x - np.mean(x)
    return _cache[sid]


# ---------------------------------------------------------------------------------------------- processing
def env_db(x: np.ndarray, win: float = 0.008) -> np.ndarray:
    n = max(1, int(win * SR))
    e = np.sqrt(np.convolve(x * x, np.ones(n) / n, mode="same") + 1e-14)
    return 20 * np.log10(e)


def events(x: np.ndarray, rise: float = 12, gap: float = 27) -> list[tuple[int, int]]:
    """Separate hits in a recording of several: (start, end) samples of each."""
    e = env_db(x)
    top = e.max()
    out: list[list[int]] = []
    armed = True
    step = int(0.002 * SR)
    for i in range(0, len(e), step):
        v = e[i]
        if armed and v > top - rise:
            # back up to where it started rising
            j = i
            while j > 0 and e[j] > top - 40 and (not out or j > out[-1][1]):
                j -= step
            out.append([max(0, j), i])
            armed = False
        elif not armed and v < top - gap:
            out[-1][1] = i
            armed = True
        elif not armed:
            out[-1][1] = i
    return [(a, b) for a, b in out]


def cut(x: np.ndarray, start: float | None = None, length: float | None = None, event: int | None = None,
        gate: float = 30) -> np.ndarray:
    """From where the sound starts (or `start` s, or the `event`th hit) for at most `length` s, to where it dies.
    `gate`: how far below the loudest moment counts as started (lower it for noisy recordings)."""
    if event is not None:
        ev = events(x)
        a, b = ev[min(event, len(ev) - 1)]
        nxt = ev[event + 1][0] if event + 1 < len(ev) else len(x)
        x = x[a:nxt]
    elif start is not None:
        x = x[int(start * SR):]
    e = env_db(x)
    top = e.max()
    on = max(0, int(np.argmax(e > top - gate)) - int(0.004 * SR))
    above = np.where(e > top - 44)[0]
    end = int(above[-1]) + int(0.03 * SR) if len(above) else len(x)
    x = x[on:end]
    if length is not None:
        x = x[:int(length * SR)]
    return x.copy()


def hp(x: np.ndarray, f: float) -> np.ndarray:
    return signal.sosfiltfilt(signal.butter(2, f, "highpass", fs=SR, output="sos"), x)


def lp(x: np.ndarray, f: float) -> np.ndarray:
    return signal.sosfiltfilt(signal.butter(2, f, "lowpass", fs=SR, output="sos"), x)


def shelf_low(x: np.ndarray, f: float, db: float) -> np.ndarray:
    """A low boost: the low band, scaled, added back."""
    return x + lp(x, f) * (10 ** (db / 20) - 1)


def pitch(x: np.ndarray, ratio: float) -> np.ndarray:
    """Played faster (ratio > 1, higher) or slower."""
    if abs(ratio - 1) < 1e-3:
        return x
    n = int(len(x) / ratio)
    return signal.resample(x, n)


def fade(x: np.ndarray, fin: float = 0.002, fout: float = 0.03) -> np.ndarray:
    x = x.copy()
    a, b = int(fin * SR), min(len(x), int(fout * SR))
    if a > 0:
        x[:a] *= np.linspace(0, 1, a)
    if b > 0:
        x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def level(x: np.ndarray, rms_db: float, ceiling_db: float = -1.0) -> np.ndarray:
    """To a loudness (RMS over the loud part), with a soft limit so the peaks never clip."""
    e = env_db(x, 0.02)
    loud = x[e > e.max() - 20]
    r = np.sqrt(np.mean(loud ** 2)) + 1e-12
    y = x * (10 ** (rms_db / 20) / r)
    c = 10 ** (ceiling_db / 20)
    return np.tanh(y / c) * c


def mix(base: np.ndarray, *layers: tuple[np.ndarray, float, float]) -> np.ndarray:
    """base plus layers of (sound, gain dB relative to the base's peak, offset s)."""
    peak = np.max(np.abs(base)) + 1e-12
    n = max([len(base)] + [int(off * SR) + len(s) for s, _, off in layers])
    out = np.zeros(n)
    out[:len(base)] += base
    for s, db, off in layers:
        k = int(off * SR)
        out[k:k + len(s)] += s / (np.max(np.abs(s)) + 1e-12) * peak * 10 ** (db / 20)
    return out


def finish(x: np.ndarray, rms_db: float, low_cut: float = 45) -> np.ndarray:
    return fade(level(hp(x, low_cut), rms_db))


# ---------------------------------------------------------------------------------------------- the sounds
def hits():
    meat = lp(cut(load(779805)), 1400)
    thud = lp(cut(load(346695), length=0.6), 1600)
    L = -13
    return [
        ("Punch1", finish(cut(load(104183), length=0.42), L)),
        ("Punch2", finish(cut(load(118513), length=0.3), L)),
        ("Punch3", finish(cut(load(390462), length=0.42), L)),
        ("Smack1", finish(mix(cut(load(399183), length=0.36), (thud, -4, 0.0)), L + 1, 35)),
        ("Smack2", finish(mix(cut(load(237982), length=0.75), (cut(load(104183), length=0.3), -7, 0.0)), L + 1, 35)),
        ("Flesh1", finish(mix(cut(load(423301), event=0, length=0.35), (meat, -9, 0.0)), L)),
        ("Flesh2", finish(mix(cut(load(423301), event=2, length=0.35), (cut(load(138481)), -6, 0.0)), L)),
        ("Flesh3", finish(cut(load(779805), length=0.35), L)),
        ("Headshot", finish(mix(cut(load(511194), length=0.75), (cut(load(144159), length=0.35), -7, 0.0)), L + 1)),
        ("Slash1", finish(cut(load(35213), length=0.45), L - 1, 120)),
        ("Slash2", finish(cut(load(323525), length=0.6), L - 1, 120)),
        ("Slash3", finish(cut(load(420674), length=0.34), L - 1, 120)),
        ("Crack1", finish(mix(cut(load(144159), length=0.5), (meat, -10, 0.0)), L)),
        ("Crack2", finish(mix(cut(load(87570), start=0.4, length=0.45), (meat, -12, 0.0)), L)),
        ("Crack3", finish(mix(cut(load(192146), length=0.55), (meat, -12, 0.0)), L)),
        ("Crack4", finish(mix(cut(load(488659)), (cut(load(578874), event=0, length=0.3), -5, 0.03)), L)),
        ("Thud1", finish(shelf_low(cut(load(417994), length=1.0), 180, 3), L - 1, 28)),
        ("Thud2", finish(cut(load(504626), length=0.9), L - 1, 28)),
        ("Thud3", finish(shelf_low(cut(load(346695), length=0.6), 180, 3), L - 1, 28)),
        ("Thud4", finish(cut(load(395331), length=0.7), L - 1, 28)),
        ("Thud5", finish(cut(load(673424), length=1.0), L - 1, 28)),
        ("Whoosh1", finish(cut(load(60013)), L - 3, 120)),
        ("Whoosh2", finish(cut(load(352719)), L - 3, 120)),
        ("Whoosh3", finish(cut(load(389590)), L - 3, 120)),
    ]


def guns():
    L = -11
    return [
        ("Pistol1", finish(cut(load(427592), length=1.1), L, 70)),
        ("Pistol2", finish(cut(load(217805), length=1.1), L, 70)),
        ("Pistol3", finish(cut(load(163456), length=0.35), L, 70)),
        ("Shotgun", finish(cut(load(427595), length=1.4), L + 1, 50)),
        ("Shotgun2", finish(cut(load(266105), length=0.55), L + 1, 50)),
        ("Rocket", finish(cut(load(521377), length=1.3), L - 1, 50)),
        ("Boom1", finish(shelf_low(cut(load(251759), length=2.6), 120, 4), L, 22)),
        ("Boom2", finish(shelf_low(cut(load(398283), length=2.8), 120, 3), L, 22)),
        ("Ricochet1", finish(cut(load(392975), length=0.45), L - 4, 200)),
        ("Ricochet2", finish(cut(load(148840), event=0, length=0.6), L - 4, 200)),
        ("Throw", finish(cut(load(515625), length=0.35), L - 4, 120)),
        ("Gust", finish(shelf_low(cut(load(237980), start=0.5, length=1.0), 150, 4), L - 1, 25)),
    ]


def world():
    L = -15
    steps = load(562192)
    return [
        ("Grab", finish(mix(cut(load(609569), length=0.45), (cut(load(667271), event=0, length=0.35), -4, 0.0)), L)),
        ("Fling", finish(mix(cut(load(263595), event=0), (cut(load(60013)), -3, 0.02)), L, 90)),
        ("Heal", finish(mix(cut(load(800275), length=0.8), (cut(load(718668), start=0.1, length=1.1), -3, 0.35)), L)),
        ("CannonLoad", finish(cut(load(189217), start=1.8, length=1.2), L)),
        ("Cannon", finish(shelf_low(cut(load(162455), length=2.2), 120, 3), L + 3, 25)),
        ("Chain", finish(cut(load(593458), length=2.4), L - 2, 150)),
        ("Boing", finish(cut(load(540790), length=0.9), L)),
        ("Pad", finish(pitch(cut(load(237980), start=0.45, length=0.8), 1.3), L + 1, 40)),
        ("Step1", finish(cut(load(690006), length=0.2), L - 4, 70)),
        ("Step2", finish(cut(load(166508), event=0, length=0.22), L - 4, 70)),
        ("Step3", finish(cut(steps, event=0, length=0.22), L - 4, 70)),
        ("Step4", finish(cut(steps, event=2, length=0.22), L - 4, 70)),
    ]


def ui():
    L = -16
    return [
        ("Coin", finish(cut(load(146723)), L, 300)),
        ("LevelUp", finish(cut(load(442943), length=1.6), L, 150)),
        ("Quest", finish(cut(load(162476), length=1.5), L, 150)),
        ("Click", finish(cut(load(467951)), L - 2, 200)),
        ("Buy", finish(cut(load(209578), length=1.5), L, 150)),
        ("Deny", finish(cut(load(249300)), L - 2, 150)),
        ("Daily", finish(cut(load(619838), length=2.3), L, 150)),
        # a dummy dies: a low cinematic hit (an explosion's body, slowed and filtered)
        ("Ko", finish(lp(pitch(cut(load(251759), length=1.4), 0.7), 420), L + 2, 25)),
    ]


def voice():
    L = -17
    groans = load(171758)
    return [
        ("Groan1", finish(cut(load(387153), length=0.85), L, 70)),
        ("Groan2", finish(cut(groans, event=0, length=1.8), L, 70)),
        ("Groan3", finish(cut(load(257706), start=1.15, length=1.5, gate=24), L, 70)),
        ("Groan4", finish(cut(groans, start=2.35, length=0.8, gate=24), L, 70)),
        ("Grunt1", finish(cut(load(547209)), L, 80)),
        ("Grunt2", finish(cut(load(464486)), L, 80)),
        ("Grunt3", finish(cut(load(413186)), L, 80)),
        ("Grunt4", finish(cut(load(342229), gate=16), L, 80)),
        ("Grunt5", finish(cut(load(342230), gate=16), L, 80)),
        ("Grunt6", finish(cut(load(342231), gate=16), L, 80)),
        ("Grunt7", finish(cut(load(257709)), L, 80)),
        ("Cry1", finish(cut(load(221543), length=0.8), L + 1, 80)),
        ("Cry2", finish(cut(load(221544), length=1.4), L + 1, 80)),
        ("Cry3", finish(cut(load(353189), length=0.7), L + 1, 80)),
        ("Wheeze", finish(cut(load(252241), length=0.95), L, 80)),
        ("Cough", finish(cut(load(554705), event=0, length=0.9), L, 80)),
    ]


SHEETS = {"hits": ("Hits", hits), "guns": ("Guns", guns), "world": ("World", world), "ui": ("Ui", ui),
          "voice": ("Voice", voice)}


def pack(name: str, items: list[tuple[str, np.ndarray]]) -> dict[str, list[float]]:
    gap = np.zeros(int(0.25 * SR))
    parts, regions, pos = [], {}, 0.0
    for key, snd in items:
        parts += [snd, gap]
        regions[key] = [round(pos, 4), round(pos + len(snd) / SR, 4)]
        pos += (len(snd) + len(gap)) / SR
    data = np.concatenate(parts)
    os.makedirs(OUT, exist_ok=True)
    wav = os.path.join(OUT, name + ".wav")
    wavfile.write(wav, SR, (np.clip(data, -1, 1) * 32767).astype(np.int16))
    ogg = os.path.join(OUT, name + ".ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "7", ogg], check=True)
    print(f"{name}: {len(items)} sounds, {pos:.1f}s, {os.path.getsize(ogg) // 1024} KB")
    return regions


def write_credits(items):
    """SOUND_CREDITS.md (kept in the repo): every recording the sheets use, its author and its page."""
    lines = ["# Sound credits", "",
             "Every sound in the game is cut from these recordings on Freesound. All are CC0 1.0 (public domain), which",
             "needs no credit, but they made the game sound real, so thank you.", ""]
    for m in sorted(items, key=lambda m: m["title"].lower()):
        # the page title reads "<name> by <author>"; older scrapes have the author only there
        title, user = m["title"], m.get("user", "").strip()
        if not user and " by " in title:
            title, user = title.rsplit(" by ", 1)
        user = re.sub(r"\s+by\s*$", "", user).strip()
        lines.append(f"- [{title}]({m['url']}) by {user}" if user else f"- [{title}]({m['url']})")
    with open(os.path.join(ROOT, "SOUND_CREDITS.md"), "w") as fh:
        fh.write("\n".join(lines) + "\n")


def main():
    regions = {}
    for sheet, (key, make) in SHEETS.items():
        regions[key] = pack(sheet, make())
    with open(os.path.join(OUT, "regions.json"), "w") as fh:
        json.dump(regions, fh, indent=1)
    meta = json.load(open(os.path.join(SRC, "meta.json")))
    used = sorted(_cache)
    write_credits([meta[str(sid)] for sid in used])
    print(f"{len(used)} recordings used; credits in SOUND_CREDITS.md")


if __name__ == "__main__":
    sys.exit(main())
