"""Build Ragdoll Crash Site 7's place file: build/place.rbxl.

    python3 tools/build_place.py          # build/place.rbxl
    python3 tools/build_place.py --test   # build/place-test.rbxl (adds compile-only copies of every script)

The map (Test Site 7, terrain included) is built by the server when it starts (src/ServerScriptService/MapBuild.luau), so the place
file is mostly scripts, lighting and player settings. Reuses the place-file writers in ../skinwalker/tools.
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), "skinwalker", "tools"))
sys.path.insert(0, HERE)

from rbx import Inst, script, write_place  # noqa: E402
from rbxl_binary import write_rbxl  # noqa: E402

SRC = os.path.join(ROOT, "src")
GRAVITY = 120  # must match ReplicatedStorage/Physics.luau
BUILD = os.path.join(ROOT, "build")


def read(rel):
    with open(os.path.join(SRC, rel), encoding="utf-8") as fh:
        return fh.read()


def wrapped(name, src):
    """A ModuleScript returning the script body as a function: requiring it compiles the script without running it."""
    return script("ModuleScript", name, "return function()\n" + src.replace("--!strict\n", "") + "\nend\n")


def asset_ids(table_name):
    """The ids tools/upload_assets.py wrote into Assets.luau for one of its tables (sky = {...})."""
    import re
    src = read("ReplicatedStorage/Assets.luau")
    m = re.search(table_name + r" = \{(.*?)\}", src, re.S)
    return dict(re.findall(r'(\w+) = "([^"]*)"', m.group(1))) if m else {}


def lighting() -> Inst:
    """Late afternoon in the desert: a low warm sun, long crisp shadows, a clear sky with a little dust low down."""
    L = Inst("Lighting", "Lighting")
    L.set("Technology", "token", 4)  # Future (phones scale it down themselves)
    L.set("TimeOfDay", "string", "16:50:00")
    L.set("GeographicLatitude", "float", 33)
    L.set("Brightness", "float", 3.0)
    L.set("Ambient", "Color3", (70, 60, 56))
    L.set("OutdoorAmbient", "Color3", (128, 112, 102))
    L.set("ColorShift_Top", "Color3", (255, 222, 186))
    L.set("GlobalShadows", "bool", True)
    L.set("ShadowSoftness", "float", 0.12)
    # full image-based lighting: metal, glass and paint pick up the sky and the sand around them
    L.set("EnvironmentDiffuseScale", "float", 1.0)
    L.set("EnvironmentSpecularScale", "float", 1.0)
    L.set("ExposureCompensation", "float", 0.0)
    L.add(Inst("Atmosphere", "Atmosphere", Density=("float", 0.27), Offset=("float", 0.08),
               Color=("Color3", (226, 198, 164)), Decay=("Color3", (130, 96, 78)), Glare=("float", 0.4),
               Haze=("float", 1.1)))
    sky = asset_ids("sky")
    props = dict(SunAngularSize=("float", 14), MoonAngularSize=("float", 9), StarCount=("int", 3000),
                 CelestialBodiesShown=("bool", True))
    if sky.get("side") and sky.get("up") and sky.get("dn"):
        for face in ("Bk", "Ft", "Lf", "Rt"):
            props["Skybox" + face] = ("string", sky["side"])
        props["SkyboxUp"] = ("string", sky["up"])
        props["SkyboxDn"] = ("string", sky["dn"])
    L.add(Inst("Sky", "Sky", **props))
    L.add(Inst("ColorCorrectionEffect", "Grade", Brightness=("float", 0.0), Contrast=("float", 0.16),
               Saturation=("float", 0.08), TintColor=("Color3", (255, 245, 234)), Enabled=("bool", True)))
    L.add(Inst("BloomEffect", "Bloom", Intensity=("float", 0.35), Size=("float", 24), Threshold=("float", 1.6),
               Enabled=("bool", True)))
    L.add(Inst("SunRaysEffect", "SunRays", Intensity=("float", 0.06), Spread=("float", 0.5), Enabled=("bool", True)))
    return L


def materials() -> Inst:
    """Roblox's 2022 materials: real photographed textures with normal and roughness maps, not the old flat ones."""
    import rbxl_binary
    rbxl_binary.SERVICES.add("MaterialService")
    ms = Inst("MaterialService", "MaterialService")
    ms.set("Use2022Materials", "bool", True)
    return ms


def scripts_in(folder):
    out = []
    for name in sorted(os.listdir(os.path.join(SRC, folder))):
        if name.endswith(".server.luau"):
            out.append(("Script", name[:-12], f"{folder}/{name}"))
        elif name.endswith(".client.luau"):
            out.append(("LocalScript", name[:-12], f"{folder}/{name}"))
        elif name.endswith(".luau"):
            out.append(("ModuleScript", name[:-5], f"{folder}/{name}"))
    return out


def pack(place):
    """The characters are baked by Roblox itself (tools/bake_characters.py): Lune puts them in the finished place file."""
    import shutil
    import subprocess
    lune = os.environ.get("LUNE") or shutil.which("lune")
    if not lune:
        sys.exit("build stopped: set LUNE to the lune program (https://github.com/lune-org/lune), it packs the characters")
    r = subprocess.run([lune, "run", os.path.join(HERE, "pack.luau"), place, os.path.join(ROOT, "characters")], capture_output=True, text=True)
    print(r.stdout.strip() or r.stderr.strip())
    if r.returncode != 0:
        sys.exit("build stopped: the characters could not be packed\n" + r.stderr)


def main():
    test = "--test" in sys.argv
    import lint  # live servers refuse Studio-only writes; refuse to build a place that makes them
    if lint.main() != 0:
        sys.exit("build stopped: fix the lint findings above")
    os.makedirs(BUILD, exist_ok=True)

    workspace = Inst("Workspace", "Workspace")
    workspace.set("StreamingEnabled", "bool", False)
    workspace.set("Gravity", "float", GRAVITY)

    rs = Inst("ReplicatedStorage", "ReplicatedStorage")
    for cls, name, rel in scripts_in("ReplicatedStorage"):
        rs.add(script(cls, name, read(rel)))

    sss = Inst("ServerScriptService", "ServerScriptService")
    for cls, name, rel in scripts_in("ServerScriptService"):
        sss.add(script(cls, name, read(rel)))

    sp = Inst("StarterPlayer", "StarterPlayer")
    sp.set("GameSettingsAvatar", "token", 1)  # R15
    sp.set("CharacterWalkSpeed", "float", 16)
    sp.set("CharacterUseJumpPower", "bool", True)
    sp.set("CharacterJumpPower", "float", round(33 * (GRAVITY / 75) ** 0.5, 1))  # the same 7-stud jump as at 75
    sp.set("CameraMaxZoomDistance", "float", 45)
    sp.set("CameraMinZoomDistance", "float", 0.5)
    sp.set("EnableMouseLockOption", "bool", True)
    sps = Inst("StarterPlayerScripts", "StarterPlayerScripts")
    client = scripts_in("StarterPlayerScripts")
    for cls, name, rel in client:
        sps.add(script(cls, name, read(rel)))
    sp.add(sps)

    services = [workspace, lighting(), materials(), sp, rs, sss]
    if test:
        ss = Inst("ServerStorage", "ServerStorage")
        for cls, name, rel in client + scripts_in("ServerScriptService"):
            if cls != "ModuleScript":
                ss.add(wrapped(name + "Check", read(rel)))
        services.append(ss)
        # the server's main script as a module next to the others, so the cloud test can start the whole server
        sss.add(wrapped("MainRun", read("ServerScriptService/Main.server.luau")))

    out = os.path.join(BUILD, "place-test.rbxl" if test else "place.rbxl")
    write_place(services, out[:-5] + ".rbxlx")
    write_rbxl(services, out)
    pack(out)
    n = sum(1 for _ in client) + len(scripts_in("ServerScriptService")) + len(scripts_in("ReplicatedStorage"))
    print(f"{n} scripts; wrote {out} ({os.path.getsize(out) // 1024} KB)")


if __name__ == "__main__":
    main()
