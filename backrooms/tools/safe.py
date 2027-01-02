#!/usr/bin/env python3
"""Is a game file safe to put on Roblox?  tools/cloud.py asks this before every publish and refuses if anything is wrong.

  safe.py GAME.rbxl    check a file: every script in it is ours, and everything it uses is approved by Roblox and either ours or said yes to
  safe.py live         the same for what is live on Roblox right now

If something can't be checked, that counts as wrong.  tests/safe.py tries to sneak things past it.
Things from outside go in assets/outside.json, and only after the user said yes to them.
"""
import gzip, json, os, shutil, subprocess, sys, tempfile, urllib.request
from concurrent.futures import ThreadPoolExecutor
import cloud

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INSIDE = os.path.join(HERE, "tools", "safe.luau")
ONLY_MEDIA = ("Audio", "Image", "Decal", "Mesh", "FontFamily")      # what can't hold a script


def inside(path, here=HERE):
    """what's wrong in the file itself, and everything on Roblox it uses"""
    lune = os.environ.get("LUNE") or shutil.which("lune")
    if not lune:
        return ["lune isn't here, so the scripts can't be checked"], {}
    r = subprocess.run([lune, "run", INSIDE, os.path.abspath(path)], cwd=here, capture_output=True, text=True, timeout=120)
    try:
        d = json.loads(r.stdout)
        if r.returncode or d["scripts"] < 1:
            raise ValueError
        return list(d["bad"] or []), dict(d["ids"] or {})
    except (ValueError, KeyError, TypeError):
        return ["the file can't be read, so it can't be checked: " + (r.stderr or r.stdout).strip().split("\n")[0][:200]], {}


def used(ids, here=HERE):
    """what's wrong with the sounds, pictures and shapes it uses"""
    made = {str(v) for v in json.load(open(os.path.join(here, "assets/ids.json"))).values()}
    yes = json.load(open(os.path.join(here, "assets/outside.json")))
    me = cloud.creator()["userId"]
    ids = {**{i: "assets/ids.json" for i in made}, **ids}

    def one(i):
        try:
            a = cloud.call("GET", "/assets/v1/assets/" + i)
            name, kind, who = a["displayName"], a["assetType"], a["creationContext"]["creator"]
            state = (a.get("moderationResult") or {}).get("moderationState")
        except cloud.Refused as e:
            return [f"Roblox doesn't know number {i} or won't show it ({e.code}): {ids[i]}"], None
        except Exception as e:
            return [f"couldn't ask Roblox about {i} ({type(e).__name__}): {ids[i]}"], None
        bad, what = [], f"{kind} {i} '{name}'"
        if state != "Approved" or a.get("state", "Active") != "Active":
            bad.append(f"not approved by Roblox ({state}, {a.get('state')}): {what}")
        if who.get("userId") == me:
            return bad, None
        if kind not in ONLY_MEDIA:
            bad.append(f"from somebody else, and can hold scripts: {what}")
        ok = yes.get(i)
        if not ok:
            bad.append(f"from somebody else, and the user hasn't said yes to it: {what}")
        elif [ok["name"], ok["kind"], ok["owner"]] != [name, kind, who.get("userId") or who.get("groupId")]:
            bad.append(f"no longer what the user said yes to: {what}, was {ok['kind']} '{ok['name']}'")
        return bad, what

    with ThreadPoolExecutor(8) as pool:
        out = list(pool.map(one, sorted(ids)))
    return [b for bad, _ in out for b in bad], [w for _, w in out if w], len(ids)


def check(path, here=HERE, say=print):
    bad, ids = inside(path, here)
    try:
        more, outside, n = used(ids, here)
    except Exception as e:
        more, outside, n = [f"couldn't check what it uses: {type(e).__name__} {str(e)[:200]}"], [], 0
    bad += more
    for b in bad:
        say("WRONG: " + b)
    say(f"{n} sounds, pictures and shapes checked, {len(outside)} of them from outside. " + (f"NOT SAFE: {len(bad)} wrong" if bad else "Nothing wrong"))
    return not bad


def now():
    """the game file that is live on Roblox right now"""
    d = cloud.call("GET", f"/asset-delivery-api/v1/assetId/{cloud.PLACE}")
    with urllib.request.urlopen(urllib.request.Request(d["location"], headers={"User-Agent": "backrooms-tools", "Accept-Encoding": "identity"}), timeout=120) as r:
        b = r.read()
    return gzip.decompress(b) if b[:2] == b"\x1f\x8b" else b      # Roblox zips it when it feels like it


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if sys.argv[1] == "live":
        with tempfile.NamedTemporaryFile(suffix=".rbxl") as f:
            f.write(now()); f.flush()
            sys.exit(not check(f.name))
    sys.exit(not check(sys.argv[1]))
