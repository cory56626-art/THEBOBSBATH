"""Render CC0 road and weather audio. Add --upload to publish a single spatial sound sheet."""
import json
import subprocess
import sys
import time
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

root = Path(__file__).resolve().parents[1]
folder = root / "build/audio"
folder.mkdir(exist_ok=True, parents=True)
rate = 44100
# Freesound IDs and uploader IDs, all Creative Commons Zero, see ROAD_CREDITS.md.
sources = {428467: 7052663, 264864: 1934171, 131385: 2289882, 592388: 11537497,
           237375: 1502374, 459981: 6253486, 690162: 938246, 157002: 2394175,
           747595: 16182968, 398742: 5923045, 483904: 3968707}


def clip(key, start, duration, cutoff=32, high=16500):
    path = folder / f"{key}.mp3"
    if not path.exists():
        url = f"https://cdn.freesound.org/previews/{key//1000}/{key}_{sources[key]}-hq.mp3"
        subprocess.run(["curl", "-fsSL", url, "-o", str(path)], check=True)
    data = subprocess.check_output(["ffmpeg", "-loglevel", "error", "-ss", str(start), "-i", str(path),
                                    "-t", str(duration), "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"])
    x = np.frombuffer(data, dtype="f4")
    if len(x) < rate * duration * .98:
        raise ValueError(f"Short recording {key}")
    sos = signal.butter(3, (cutoff, high), fs=rate, btype="bandpass", output="sos")
    x = signal.sosfilt(sos, x)
    return x / max(np.max(np.abs(x)), .00001)


def render():
    regions, pieces, demo, cursor = {}, [], [], 0
    def add(name, x, loop=False):
        nonlocal cursor
        x = np.tanh(x * min(3.2, .25 / np.std(x)))
        x = x * .88 / np.max(np.abs(x))
        if loop:
            n = int(rate * .34)
            mix = .5 - .5 * np.cos(np.linspace(0, np.pi, n))
            x = np.r_[x[n:-n], x[-n:] * (1-mix) + x[:n]*mix]
        else:
            x[:200] *= np.linspace(0, 1, 200)
            n = int(min(rate*.24, len(x)*.25))
            x[-n:] *= np.linspace(1, 0, n)
        blank = np.zeros(round(rate*.23))
        pieces.extend((blank, x))
        cursor += len(blank)
        regions[name] = [round(cursor/rate, 5), round((cursor+len(x))/rate, 5)]
        cursor += len(x)
        if name in ("Ignition", "Engine", "Skid", "Crash", "Glass", "Bell", "Wind", "Water", "Thunder"):
            y = x[:int(rate*(4 if name == "Thunder" else 1.65))].copy()
            y[-1200:] *= np.linspace(1, 0, 1200)
            demo.extend((y, blank))
    add("Ignition", clip(131385, .02, 1.48))
    add("Engine", clip(428467, .8, 4.2, 45, 4400), True)
    add("Diesel", clip(264864, 4, 4.8, 50, 5100), True)
    add("Skid", clip(131385, 10.18, 1.55, 200, 7600))
    add("Crash", clip(592388, 0, 1.21, 43, 6400))
    add("Glass", clip(237375, .81, 1.52, 740))
    add("Suspension", clip(398742, 4.03, .46, 95, 3100))
    t = np.arange(rate * 1.3) / rate
    add("Bell", sum(np.exp(-d*t)*np.sin(2*np.pi*f*t)*v for f,d,v in
                    [(882,4,.7), (1760,7,.19), (2593,8,.1), (900,6,.16)]))
    add("Wind", clip(459981, 2.5, 7.5, 49, 8000), True)
    add("Water", clip(690162, 4, 6.9, 175), True)
    add("Rain", clip(747595, 1, 7.5, 145, 10500), True)
    add("Thunder", clip(157002, 4.78, 6.5, 40))
    add("Rumble", clip(483904, 125, 5, 38, 1100))
    for name, segments in [("road", pieces), ("preview", demo)]:
        path = folder / (name + ".wav")
        wavfile.write(path, rate, (np.concatenate(segments + [np.zeros(rate//3)])*32767).astype("int16"))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(folder/"road.wav"),
                    "-c:a", "libvorbis", "-q:a", "6", str(folder/"road.ogg")], check=True)
    (folder/"road.json").write_text(json.dumps(regions, indent=2))
    print("Rendered", len(regions), "regions in", round(cursor/rate, 2), "seconds")
    return regions


def publish(regions):
    from run_luau import curl, CFG
    url = "https://apis.roblox.com/assets/v1/"
    request = {"assetType": "Audio", "displayName": "Crash Site 7 - Roads and weather",
               "description": "Vehicle sounds, garage bell, wind, water and distant thunder. Original mix of CC0 field recordings.",
               "creationContext": {"creator": {"userId": CFG["creator_user_id"]}}}
    op = curl("-X", "POST", url + "assets", "--form-string", "request="+json.dumps(request),
              "--form", f"fileContent=@{folder}/road.ogg;type=audio/ogg")
    if "path" not in op:
        raise SystemExit(str(op))
    (folder/"road-operation.json").write_text(json.dumps(op))
    for _ in range(45):
        time.sleep(2)
        status = curl(url+op["path"])
        if status.get("done"):
            break
    if "response" not in status:
        raise SystemExit(str(status))
    asset = status["response"]["assetId"]
    print("Audio", asset, status["response"].get("moderationResult"))
    (folder/"road-asset.json").write_text(json.dumps(status["response"]))
    grant = curl("-X", "PATCH", "https://apis.roblox.com/asset-permissions-api/v1/assets/permissions",
                 "-H", "Content-Type: application/json", "--data-binary",
                 json.dumps({"subjectType": "Universe", "subjectId": CFG["universe"],
                             "action": "Use", "requests": [{"assetId": int(asset)}]}))
    if grant.get("errors") or grant.get("error") or int(asset) not in grant.get("successAssetIds", []):
        raise SystemExit(str(grant))
    print("Use permission", grant)
    write_bank(asset, regions)


def write_bank(asset, regions):
    lines = ["-- Generated by tools/site_audio.py. See ROAD_CREDITS.md.", "return {",
             f'    Id = "rbxassetid://{asset}",', "    Regions = {"]
    for name, (a,b) in regions.items():
        lines.append(f"        {name} = {{ {a}, {b} }},")
    lines.extend(["    },", "}"])
    (root/"src/ReplicatedStorage/RoadAudio.luau").write_text("\n".join(lines)+"\n")


if __name__ == "__main__":
    regions = render()
    if "--upload" in sys.argv:
        publish(regions)
