"""Upload BONEBREAK's textures as Roblox Decals and write src/ReplicatedStorage/Assets.luau with their image ids.

    python3 tools/make_textures.py && python3 tools/upload_assets.py
A Decal asset wraps an Image asset, and a Decal's Texture needs the image's id, so after uploading this asks a
Luau Execution task (tools/run_luau.py) to load each decal and read its image id.
Uploaded files are remembered in build/textures/assets.json (only changed ones are uploaded again).
The Open Cloud API key is injected by the session's network proxy; nothing secret is stored here.
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
TEX = os.path.join(ROOT, "build", "textures")
PLACE = json.load(open(os.path.join(HERE, "place.json")))
FILES = ["splat1", "splat2", "splat3", "splat4", "marker"]
MAP = ["chainlink", "corrugated", "hazard", "dust", "oil", "grime", "skid"]  # Test Site 7's surfaces
FILES += MAP
SKY = ["sky_side", "sky_up", "sky_dn"]  # the skybox: one gradient on the four sides, the zenith, the ground
FILES += SKY


def curl(*args):
    out = subprocess.run(["curl", "-sS", *args], capture_output=True, text=True, check=True).stdout
    return json.loads(out) if out.strip() else {}


def upload(name):
    path = os.path.join(TEX, name + ".png")
    title = "BONEBREAK " + name
    req = {"assetType": "Decal", "displayName": title, "description": title,
           "creationContext": {"creator": {"userId": PLACE["creator_user_id"]}}}
    op = curl("-X", "POST", "https://apis.roblox.com/assets/v1/assets",
              "--form-string", "request=" + json.dumps(req), "--form", f"fileContent=@{path};type=image/png")
    if "path" not in op:
        raise SystemExit(f"{name}: upload refused: {op}")
    for _ in range(60):
        time.sleep(2)
        st = curl(f"https://apis.roblox.com/assets/v1/{op['path']}")
        if st.get("done"):
            if "error" in st:
                raise SystemExit(f"{name}: {st['error']}")
            r = st["response"]
            print(f"{name}: decal {r['assetId']} moderation={r.get('moderationResult', {}).get('moderationState')}")
            return r["assetId"]
    raise SystemExit(f"{name}: upload still processing")


def image_ids(decals):
    """decal id -> image id, read inside Roblox."""
    lua = ["local IS = game:GetService('InsertService')", "local out = {}"]
    for name, d in decals.items():
        lua.append(f"do local ok, m = pcall(IS.LoadAsset, IS, {d}) "
                   f"local dec = ok and m:FindFirstChildWhichIsA('Decal', true) "
                   f"table.insert(out, '{name}=' .. (dec and dec.Texture or ('ERR ' .. tostring(m)))) end")
    lua.append("return table.concat(out, ';')")
    src = os.path.join(TEX, "resolve.luau")
    open(src, "w").write("\n".join(lua) + "\n")
    res = subprocess.run([sys.executable, os.path.join(HERE, "run_luau.py"), src], capture_output=True, text=True)
    print(res.stdout.strip())
    found = {}
    for name, val in re.findall(r"(\w+)=([^;'\]\n]+)", res.stdout):
        m = re.search(r"(\d{6,})", val)
        if name in decals and m and "ERR" not in val:
            found[name] = "rbxassetid://" + m.group(1)
    return found


def main():
    db_file = os.path.join(TEX, "assets.json")
    db = json.load(open(db_file)) if os.path.exists(db_file) else {}
    for name in FILES:
        digest = hashlib.sha1(open(os.path.join(TEX, name + ".png"), "rb").read()).hexdigest()
        if db.get(name, {}).get("sha1") == digest:
            continue
        db[name] = {"decal": upload(name), "sha1": digest}
        json.dump(db, open(db_file, "w"), indent=1)
    missing = {n: db[n]["decal"] for n in FILES if not db[n].get("image")}
    if missing:
        for attempt in range(6):
            got = image_ids(missing)
            for n, img in got.items():
                db[n]["image"] = img
            json.dump(db, open(db_file, "w"), indent=1)
            missing = {n: d for n, d in missing.items() if n not in got}
            if not missing:
                break
            time.sleep(15)
    splats = [db[f"splat{i}"].get("image", "") for i in range(1, 5)]
    splats = [s for s in splats if s]
    marker = db["marker"].get("image", "")
    lines = [
        "--!strict",
        "-- Image ids for the game's own textures (made by tools/make_textures.py and uploaded by tools/upload_assets.py,",
        "-- which rewrites this file). An empty id means \"not uploaded yet\": everything that uses one has a fallback.",
        "return {",
        f'\tmarker = "{marker}", -- the black-and-yellow crash-test disc on a dummy\'s head and chest',
        "\tsplat = { " + ", ".join(f'"{s}"' for s in splats) + " } :: { string }, -- blood splats on the ground and walls",
        '\tsmear = "", -- a long splat for a body dragged along the floor',
        '\twound = "", -- the mark a hit leaves on a dummy\'s skin',
        '\tcrack = "", -- the "CRACK" burst that pops off a broken bone',
        "\t-- the map's surfaces: fence mesh, container siding, hazard stripes, dust puffs, oil stains, wall grime, skids",
        "\tmap = {",
        *[f'\t\t{n} = "{db[n].get("image", "")}",' for n in MAP],
        "\t} :: { [string]: string },",
        "\t-- the skybox faces: a clear late-afternoon desert sky",
        "\tsky = {",
        *[f'\t\t{n[4:]} = "{db[n].get("image", "")}",' for n in SKY],
        "\t} :: { [string]: string },",
        "}",
    ]
    out = os.path.join(ROOT, "src", "ReplicatedStorage", "Assets.luau")
    open(out, "w").write("\n".join(lines) + "\n")
    print("wrote", out, "missing:", list(missing))


if __name__ == "__main__":
    main()
