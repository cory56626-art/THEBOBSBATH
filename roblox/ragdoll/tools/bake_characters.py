"""Bake the uploaded characters (tools/dummies/assets.json) into characters/characters.rbxm, which build_place.py puts in ServerStorage.

    python3 tools/bake_characters.py           # after tools/dummies/ship.py uploaded new versions

A Roblox server loads, strips and joints them (bake_characters.luau); tools/pack.luau then sets what only a file can hold.
"""
import base64
import json
import os
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import run_luau  # noqa: E402

OUT = os.path.join(ROOT, "characters")


def bake(chunk):
    src = open(os.path.join(HERE, "bake_characters.luau"), encoding="utf-8").read()
    lst = open(os.path.join(ROOT, "src/ReplicatedStorage/Characters.luau"), encoding="utf-8").read().replace("--!strict\n", "")
    src = src.replace("--[[IDS]]", ", ".join(f"{k} = {v}" for k, v in chunk)).replace("--[[LIST]]", lst)
    t = run_luau.execute(src)
    if t["state"] != "COMPLETE":
        raise SystemExit(json.dumps(t.get("error"), indent=1))
    data, notes = t["output"]["results"]
    print(notes, flush=True)
    return base64.b64decode(data)


def main():
    ids = sorted(json.load(open(os.path.join(HERE, "dummies/assets.json"))).items())
    os.makedirs(OUT, exist_ok=True)
    chunks = [ids[i::3] for i in range(3)]
    with ThreadPoolExecutor(3) as pool:
        for i, data in enumerate(pool.map(bake, chunks)):
            path = os.path.join(OUT, f"characters{i + 1}.rbxm")
            open(path, "wb").write(data)
            print("wrote", os.path.relpath(path, ROOT), len(data) // 1024, "KB")


if __name__ == "__main__":
    main()
