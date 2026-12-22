"""Type-check every script against Roblox's own classes: misspelt properties, names that don't exist, wrong arguments.

    python3 tools/typecheck.py              # everything in src/ and tools/*.luau
    python3 tools/typecheck.py Dummies Fx   # only files whose name contains one of these
Uses luau-lsp (MIT) from its Open VSX package and Roblox's type definitions, kept in ~/.cache/luau-lsp.
Only the kinds of finding that mean a real mistake are shown; --all shows everything.
"""
import json
import os
import re
import subprocess
import sys
import urllib.request
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.expanduser("~/.cache/luau-lsp")
VSIX = "https://open-vsx.org/api/JohnnyMorganz/luau-lsp/linux-x64/1.71.0/file/JohnnyMorganz.luau-lsp-1.71.0@linux-x64.vsix"
DEFS = "https://luau-lsp.pages.dev/globalTypes.None.d.luau"
PLACES = {"ReplicatedStorage": ["ReplicatedStorage"], "ServerScriptService": ["ServerScriptService"],
          "StarterPlayerScripts": ["StarterPlayer", "StarterPlayerScripts"]}


def fetch():
    os.makedirs(CACHE, exist_ok=True)
    exe, defs = os.path.join(CACHE, "luau-lsp"), os.path.join(CACHE, "roblox.d.luau")
    if not os.path.exists(exe):
        pack = os.path.join(CACHE, "ext.vsix")
        subprocess.run(["curl", "-fsSL", "-m", "180", "-o", pack, VSIX], check=True)
        with zipfile.ZipFile(pack) as z, open(exe, "wb") as f:
            f.write(z.read("extension/bin/server"))
        os.chmod(exe, 0o755)
        os.remove(pack)
    if not os.path.exists(defs):
        subprocess.run(["curl", "-fsSL", "-m", "120", "-o", defs, DEFS], check=True)
    return exe, defs


def sourcemap():
    """the tree of scripts, as Rojo writes it, so `require` finds the right file"""
    game = {"name": "Game", "className": "DataModel", "children": []}
    for folder, path in PLACES.items():
        at = game
        for i, name in enumerate(path):
            node = next((c for c in at["children"] if c["name"] == name), None)
            if not node:
                node = {"name": name, "className": name, "children": []}
                at["children"].append(node)
            at = node
        for f in sorted(os.listdir(os.path.join(ROOT, "src", folder))):
            if f.endswith(".luau"):
                kind = "LocalScript" if f.endswith(".client.luau") else "Script" if f.endswith(".server.luau") else "ModuleScript"
                name = re.sub(r"(\.client|\.server)?\.luau$", "", f)
                at["children"].append({"name": name, "className": kind, "filePaths": [f"src/{folder}/{f}"], "children": []})
    out = os.path.join(CACHE, "sourcemap.json")
    json.dump(game, open(out, "w"))
    return out


# Luau can't see through loosely typed tables, so most notes aren't bugs; these are
LOUD = [r"Unknown (global|require|type|symbol)", r"UnknownGlobal", r"SyntaxError", r"Key '.*' not found in external type", r"Key '.*' not found in class", r"UninitializedLocal",
        r"DuplicateLocal", r"DuplicateFunction", r"DuplicateCondition", r"Argument count mismatch", r"UnreachableCode", r"TableLiteral", r"FormatString", r"UnbalancedAssignment"]

# the two modules the local tests also load pick their `require` at run time; an optional last argument may be left out
KNOWN = [r"Unknown require: unsupported path", r"Unknown type 'Anatomy\.", r"but only \d+ (is|are) specified"]


def main():
    exe, defs = fetch()
    show_all = "--all" in sys.argv
    want = [a for a in sys.argv[1:] if not a.startswith("--")]
    files = [f"src/{d}/{f}" for d in PLACES for f in sorted(os.listdir(os.path.join(ROOT, "src", d))) if f.endswith(".luau")]
    files = [f for f in files if not want or any(w in os.path.basename(f) for w in want)]
    r = subprocess.run([exe, "analyze", f"--defs=@roblox={defs}", f"--sourcemap={sourcemap()}", *files], cwd=ROOT,
                       capture_output=True, text=True)
    text = (r.stdout + r.stderr).splitlines()
    shown = hidden = 0
    for line in text:
        m = re.search(r"\[?([^\[\]\s(]+)\]?\((\d+),(\d+)\): (.*)$", line)
        if not m:
            if show_all:
                print(line)
            continue
        msg = m.group(4)
        if show_all or any(re.search(p, msg) for p in LOUD) and not any(re.search(p, msg) for p in KNOWN):
            print(f"{m.group(1).split('/')[-1]}:{m.group(2)}: {msg[:260]}")
            shown += 1
        else:
            hidden += 1
    print(f"{len(files)} files checked: {shown} to fix ({hidden} softer notes, --all shows them)")
    return 1 if shown else 0


if __name__ == "__main__":
    sys.exit(main())
