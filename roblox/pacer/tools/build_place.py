"""Build THE PACER's place file: build/place.rbxl.

    python3 tools/build_place.py          # build/place.rbxl
    python3 tools/build_place.py --test   # build/place-test.rbxl (adds compile-only copies of every script)

The level isn't in the file: the server generates Level 1 from its seed when it starts (WorldBuild), so the file
is only the scripts, the lighting and the player settings. Reuses the place-file writers in ../skinwalker/tools.
"""
from __future__ import annotations

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), "skinwalker", "tools"))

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
    """Level 1: no sky, only the fluorescents (the client pools real lights near you), cold grey air and fog."""
    L = Inst("Lighting", "Lighting")
    L.set("Technology", "token", 4)  # Future
    L.set("TimeOfDay", "string", "00:00:00")
    L.set("Brightness", "float", 0)
    L.set("Ambient", "Color3", (40, 42, 44))
    L.set("OutdoorAmbient", "Color3", (22, 24, 26))
    L.set("GlobalShadows", "bool", True)
    L.set("EnvironmentDiffuseScale", "float", 0.2)
    L.set("EnvironmentSpecularScale", "float", 0.4)
    L.set("ExposureCompensation", "float", 0.15)
    L.set("FogStart", "float", 12)
    L.set("FogEnd", "float", 125)
    L.set("FogColor", "Color3", (30, 33, 34))
    L.add(Inst("ColorCorrectionEffect", "Grade", Brightness=("float", 0.0), Contrast=("float", 0.16),
               Saturation=("float", -0.28), TintColor=("Color3", (228, 240, 234)), Enabled=("bool", True)))
    L.add(Inst("BloomEffect", "Bloom", Intensity=("float", 0.6), Size=("float", 24), Threshold=("float", 1.3),
               Enabled=("bool", True)))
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
    os.makedirs(BUILD, exist_ok=True)

    workspace = Inst("Workspace", "Workspace")
    workspace.set("StreamingEnabled", "bool", False)

    rs = Inst("ReplicatedStorage", "ReplicatedStorage")
    for cls, name, rel in scripts_in("ReplicatedStorage"):
        rs.add(script(cls, name, read(rel)))

    sss = Inst("ServerScriptService", "ServerScriptService")
    for cls, name, rel in scripts_in("ServerScriptService"):
        sss.add(script(cls, name, read(rel)))

    sp = Inst("StarterPlayer", "StarterPlayer")
    sp.set("CameraMode", "token", 1)  # LockFirstPerson
    sp.set("CharacterWalkSpeed", "float", 12)
    sp.set("CharacterJumpPower", "float", 38)
    sp.set("EnableMouseLockOption", "bool", False)  # Shift is sprint, not shift-lock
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

    out = os.path.join(BUILD, "place-test.rbxl" if test else "place.rbxl")
    write_place(services, out[:-5] + ".rbxlx")
    write_rbxl(services, out)
    print(f"wrote {out} ({os.path.getsize(out) // 1024} KB): "
          f"{len(scripts_in('ReplicatedStorage'))} shared, {len(scripts_in('ServerScriptService'))} server, "
          f"{len(client)} client scripts")


if __name__ == "__main__":
    main()
