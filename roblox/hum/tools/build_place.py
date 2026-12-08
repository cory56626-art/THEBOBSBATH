"""Build THE HUM's place file: build/place.rbxl (and build/LevelData.luau for local tests).

    python3 tools/build_place.py          # build/place.rbxl
    python3 tools/build_place.py --test   # build/place-test.rbxl (adds compile-only copies of every script)

Reuses the place-file writers in ../skinwalker/tools (rbx.py, rbxl_binary.py).
"""
from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), "skinwalker", "tools"))
sys.path.insert(0, HERE)

from rbx import CF, Inst, part, script, write_place  # noqa: E402
from rbxl_binary import write_rbxl  # noqa: E402

import level as LV  # noqa: E402

SRC = os.path.join(ROOT, "src")
BUILD = os.path.join(ROOT, "build")
SEED = 4417


def read(rel):
    with open(os.path.join(SRC, rel), encoding="utf-8") as fh:
        return fh.read()


def wrapped(name, src):
    """A ModuleScript returning the script body as a function: requiring it compiles the script without running it."""
    return script("ModuleScript", name, "return function()\n" + src.replace("--!strict\n", "") + "\nend\n")


def lighting() -> Inst:
    """Indoors, no sun: everything you see comes from the panels (the client pools real lights near you)."""
    L = Inst("Lighting", "Lighting")
    L.set("Technology", "token", 4)  # Future
    L.set("TimeOfDay", "string", "00:00:00")
    L.set("Brightness", "float", 0)
    L.set("Ambient", "Color3", (104, 94, 60))
    L.set("OutdoorAmbient", "Color3", (60, 55, 36))
    L.set("GlobalShadows", "bool", True)
    L.set("EnvironmentDiffuseScale", "float", 0.25)
    L.set("EnvironmentSpecularScale", "float", 0.3)
    L.set("ExposureCompensation", "float", 0.15)
    L.set("FogStart", "float", 20)
    L.set("FogEnd", "float", 150)
    L.set("FogColor", "Color3", (96, 86, 52))
    L.add(Inst("ColorCorrectionEffect", "Grade", Brightness=("float", 0.0), Contrast=("float", 0.1),
               Saturation=("float", -0.06), TintColor=("Color3", (255, 247, 226)), Enabled=("bool", True)))
    L.add(Inst("BloomEffect", "Bloom", Intensity=("float", 0.55), Size=("float", 22), Threshold=("float", 1.5),
               Enabled=("bool", True)))
    return L


def scripts_in(folder, kind_server=True):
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
    lvl = LV.build_level(SEED)
    level_src = LV.to_luau(lvl.data)
    with open(os.path.join(BUILD, "LevelData.luau"), "w") as fh:
        fh.write(level_src)
    with open(os.path.join(BUILD, "level.json"), "w") as fh:
        json.dump(lvl.data, fh)

    workspace = Inst("Workspace", "Workspace")
    workspace.set("StreamingEnabled", "bool", False)
    sx, sz = lvl.spawns[0][0], lvl.spawns[0][1]
    spawn = Inst("SpawnLocation", "Spawn")
    spawn.props.update(part("Spawn", CF(p=(sx, -0.45, sz)), (6, 1, 6), (60, 60, 60), "SmoothPlastic", anchored=True,
                            collide=False, transparency=1).props)
    spawn.set("Neutral", "bool", True)
    spawn.set("Duration", "int", 0)
    workspace.add(lvl.root, spawn)

    rs = Inst("ReplicatedStorage", "ReplicatedStorage")
    rs.add(script("ModuleScript", "LevelData", level_src))
    for cls, name, rel in scripts_in("ReplicatedStorage"):
        rs.add(script(cls, name, read(rel)))

    sss = Inst("ServerScriptService", "ServerScriptService")
    for cls, name, rel in scripts_in("ServerScriptService"):
        sss.add(script(cls, name, read(rel)))

    sp = Inst("StarterPlayer", "StarterPlayer")
    sp.set("GameSettingsAvatar", "token", 0)  # R6
    sp.set("CharacterWalkSpeed", "float", 13)
    sp.set("CameraMaxZoomDistance", "float", 14)
    sp.set("CameraMinZoomDistance", "float", 0.5)
    sp.set("EnableMouseLockOption", "bool", False)  # Shift is sprint, not shift-lock
    sps = Inst("StarterPlayerScripts", "StarterPlayerScripts")
    client = scripts_in("StarterPlayerScripts")
    for cls, name, rel in client:
        sps.add(script(cls, name, read(rel)))
    sps.add(script("LocalScript", "RbxCharacterSounds", "-- footsteps are played by Animator\n"))
    scs = Inst("StarterCharacterScripts", "StarterCharacterScripts")
    scs.add(script("LocalScript", "Animate", "-- characters are animated by StarterPlayerScripts.Animator\n"))
    sp.add(sps, scs)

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
    count = [0]

    def walk(i):
        if i.cls in ("Part", "WedgePart", "SpawnLocation"):
            count[0] += 1
        for c in i.children:
            walk(c)
    walk(workspace)
    print(f"{len(lvl.places)} places, {len(lvl.spawns)} spawns, {count[0]} parts")
    print(f"wrote {out} ({os.path.getsize(out) // 1024} KB)")


if __name__ == "__main__":
    main()
