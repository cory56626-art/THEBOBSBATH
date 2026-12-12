"""Catch writes that only Studio or plugins may make: a live game server throws on them.

    python3 tools/lint.py        # exit 1 on any finding

The cloud test (Luau Execution) runs with plugin rights, so it cannot catch these; a live server stops the script at
the first one (that is how CollisionFidelity once killed every dummy spawn). A line can opt out with "-- lint:ok".
"""
from __future__ import annotations

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")

# Properties a running game cannot write (PluginSecurity / RobloxScriptSecurity / not scriptable).
STUDIO_ONLY = [
    "CollisionFidelity", "RenderFidelity", "FluidFidelity", "MeshId", "Source", "LinkedSource", "UsePartColor",
    "Decoration", "PhysicsSteppingMethod", "StreamingEnabled", "StreamingTargetRadius", "StreamingMinRadius",
    "SignalBehavior", "HttpEnabled", "Technology", "Use2022Materials", "FallenPartsDestroyHeight",
    "ModelStreamingMode", "LevelOfDetail", "DoubleSided", "MeshPartHeadsAndAccessories", "TouchesUseCollisionGroups",
    "AnimationWeightedBlendFix", "RejectCharacterDeletions", "TerrainWeldsFixed",
]
WRITE = re.compile(r"\.(" + "|".join(STUDIO_ONLY) + r")\s*=(?!=)")
INDEX = re.compile(r"\[\s*[\"'](" + "|".join(STUDIO_ONLY) + r")[\"']\s*\]\s*=(?!=)")
# Calls that need plugin rights or exist only in Studio.
CALLS = re.compile(r":(SaveSelectedToRoblox|SetCustomCollisionFidelity)\b")


def strip_comment(line: str) -> str:
    out, quote, i = [], None, 0
    while i < len(line):
        ch = line[i]
        if quote:
            if ch == "\\":
                out.append(line[i:i + 2])
                i += 2
                continue
            if ch == quote:
                quote = None
        elif ch in "\"'`":
            quote = ch
        elif line.startswith("--", i):
            break
        out.append(ch)
        i += 1
    return "".join(out)


def main() -> int:
    findings = []
    for dirpath, _, files in os.walk(SRC):
        for name in sorted(files):
            if not name.endswith(".luau"):
                continue
            path = os.path.join(dirpath, name)
            with open(path, encoding="utf-8") as fh:
                for n, raw in enumerate(fh, 1):
                    if "lint:ok" in raw:
                        continue
                    line = strip_comment(raw)
                    for rx, why in ((WRITE, "Studio-only property"), (INDEX, "Studio-only property"),
                                    (CALLS, "plugin-only call")):
                        m = rx.search(line)
                        if m:
                            findings.append(f"{os.path.relpath(path, ROOT)}:{n}: {why} '{m.group(1)}': "
                                            f"{raw.strip()}")
    for f in findings:
        print(f)
    print(f"lint: {len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
