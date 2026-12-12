"""Build BONEBREAK's place file: build/place.rbxl.

    python3 tools/build_place.py          # build/place.rbxl
    python3 tools/build_place.py --test   # build/place-test.rbxl (adds compile-only copies of every script)

The map (Test Site 7) is built by the server when it starts (src/ServerScriptService/MapBuild.luau), so the place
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
BUILD = os.path.join(ROOT, "build")


def read(rel):
    with open(os.path.join(SRC, rel), encoding="utf-8") as fh:
        return fh.read()


def wrapped(name, src):
    """A ModuleScript returning the script body as a function: requiring it compiles the script without running it."""
    return script("ModuleScript", name, "return function()\n" + src.replace("--!strict\n", "") + "\nend\n")


def lighting() -> Inst:
    """A clear afternoon over a concrete test yard."""
    L = Inst("Lighting", "Lighting")
    L.set("Technology", "token", 4)  # Future (phones scale it down themselves)
    L.set("TimeOfDay", "string", "14:20:00")
    L.set("GeographicLatitude", "float", 38)
    L.set("Brightness", "float", 2.4)
    L.set("Ambient", "Color3", (82, 84, 92))
    L.set("OutdoorAmbient", "Color3", (124, 126, 134))
    L.set("GlobalShadows", "bool", True)
    L.set("ShadowSoftness", "float", 0.25)
    L.set("EnvironmentDiffuseScale", "float", 0.6)
    L.set("EnvironmentSpecularScale", "float", 0.6)
    L.set("ExposureCompensation", "float", 0.05)
    L.add(Inst("Atmosphere", "Atmosphere", Density=("float", 0.3), Offset=("float", 0.2),
               Color=("Color3", (199, 206, 216)), Decay=("Color3", (106, 114, 128)), Glare=("float", 0.2),
               Haze=("float", 1.1)))
    L.add(Inst("ColorCorrectionEffect", "Grade", Brightness=("float", 0.0), Contrast=("float", 0.08),
               Saturation=("float", 0.06), TintColor=("Color3", (255, 252, 244)), Enabled=("bool", True)))
    L.add(Inst("BloomEffect", "Bloom", Intensity=("float", 0.4), Size=("float", 24), Threshold=("float", 1.6),
               Enabled=("bool", True)))
    L.add(Inst("SunRaysEffect", "SunRays", Intensity=("float", 0.04), Spread=("float", 0.6), Enabled=("bool", True)))
    return L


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


def main():
    test = "--test" in sys.argv
    import lint  # live servers refuse Studio-only writes; refuse to build a place that makes them
    if lint.main() != 0:
        sys.exit("build stopped: fix the lint findings above")
    os.makedirs(BUILD, exist_ok=True)

    workspace = Inst("Workspace", "Workspace")
    workspace.set("StreamingEnabled", "bool", False)
    workspace.set("Gravity", "float", 75)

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
    sp.set("CharacterJumpPower", "float", 33)
    sp.set("CameraMaxZoomDistance", "float", 45)
    sp.set("CameraMinZoomDistance", "float", 0.5)
    sp.set("EnableMouseLockOption", "bool", True)
    sps = Inst("StarterPlayerScripts", "StarterPlayerScripts")
    client = scripts_in("StarterPlayerScripts")
    for cls, name, rel in client:
        sps.add(script(cls, name, read(rel)))
    sp.add(sps)

    services = [workspace, lighting(), sp, rs, sss]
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
    n = sum(1 for _ in client) + len(scripts_in("ServerScriptService")) + len(scripts_in("ReplicatedStorage"))
    print(f"{n} scripts; wrote {out} ({os.path.getsize(out) // 1024} KB)")


if __name__ == "__main__":
    main()
