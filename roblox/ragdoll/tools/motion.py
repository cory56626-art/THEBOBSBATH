"""Film the real ragdolls: run a script on a private test server (tools/live.py), then draw what every body part did with
the game's own character models, and make a video of it.

    python3 tools/motion.py script.luau --version N [-o out.mp4] [--sheet out.png] [--size 960x540] [--keep DIR]

The script gets `Rec` (tools/motion/rec.luau) and returns a film, or a list of films (they're joined, one after the other).
Needs three.js (THREE_DIR, the unpacked npm package) and the characters' .glb files (GLB_DIR, from tools/dummies/export.py).
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import live  # noqa: E402


def draw(films, out, sheet, size, keep, frames=None):
    w, h = (int(x) for x in size.split("x"))
    tmp = keep or tempfile.mkdtemp()
    os.makedirs(tmp, exist_ok=True)
    src = os.path.join(tmp, "films.json")
    json.dump(films, open(src, "w"))
    pics = os.path.join(tmp, "frames")
    shutil.rmtree(pics, ignore_errors=True)
    r = subprocess.run(["node", os.path.join(HERE, "motion", "film.cjs"), src, pics, str(w), str(h), os.environ["GLB_DIR"], os.environ["THREE_DIR"], *([frames] if frames else [])],
                       capture_output=True, text=True)
    print((r.stdout + r.stderr).strip()[-1500:])
    names = sorted(os.listdir(pics))
    for i, n in enumerate(names):
        os.symlink(os.path.join(pics, n), os.path.join(pics, f"all_{i:05d}.jpg"))
    if out:
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-framerate", "30", "-i", os.path.join(pics, "all_%05d.jpg"), "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20",
                        "-movflags", "+faststart", out], check=True)
        print("video", out)
    if sheet:
        # each film gets a row (or two) of moments, evenly spread
        pick = []
        for i in range(len(films)):
            mine = [n for n in names if n.startswith(f"f{i}_")]
            want = 6 * max(1, 6 // len(films))
            pick += [mine[round(j * (len(mine) - 1) / (want - 1))] for j in range(want)]
        lst = os.path.join(tmp, "sheet.txt")
        open(lst, "w").write("".join(f"file '{os.path.join(pics, n)}'\nduration 1\n" for n in pick))
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", lst, "-vf", f"scale=480:-1,tile=6x{len(pick) // 6}", "-frames:v", "1", sheet], check=True)
        print("sheet", sheet)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("script", nargs="?")
    a.add_argument("--version", type=int)
    a.add_argument("--timeout", type=int, default=90)
    a.add_argument("-o", "--out")
    a.add_argument("--sheet")
    a.add_argument("--size", default="960x540")
    a.add_argument("--keep")
    a.add_argument("--films", help="draw this saved films.json again instead of running a script")
    a.add_argument("--frames", help="only these frames, e.g. 0-60,5")
    o = a.parse_args()
    if o.films:
        films = json.load(open(o.films))
    else:
        rec = open(os.path.join(HERE, "motion", "rec.luau"), encoding="utf-8").read()
        script = open(o.script, encoding="utf-8").read()
        with live.Server(o.version) as s:
            state, results, logs, error = s.run(rec + "\n" + script, o.timeout)
        for x in logs:
            print("log:", x.get("message"))
        if error:
            print("error:", json.dumps(error))
        films = []
        for x in results or []:
            for _ in range(2):  # a returned string comes back quoted
                x = json.loads(x) if isinstance(x, str) and x[:1] in '"[{' else x
            films += [f for f in (x if isinstance(x, list) else [x]) if isinstance(f, dict) and "dolls" in f]
        print("state:", state, "films:", [(f.get("note"), f.get("frames")) for f in films])
    if films:
        draw(films, o.out, o.sheet, o.size, o.keep, o.frames)


if __name__ == "__main__":
    main()
