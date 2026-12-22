"""Run Luau on a real, private test server of the game: physics, the place's own scripts, the lot. Always stops the server.

    python3 tools/live.py script.luau [--version N] [--timeout 90] [--log]

run_luau.py runs a script in a frozen place (no physics steps); this starts a real server (nobody can join it by accident),
runs the script next to the game's own scripts, prints what it returns and stops the server again. A sent script may not
`require` the place's modules, so this file ships them along: `require(...)` in the script, and in the modules, gives the
version in src/ on this machine (found by the module's name).
"""
import argparse
import json
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import run_luau  # noqa: E402

API = "https://apis.roblox.com"
BASE = f"{API}/game-runtime/v1/universes/{run_luau.UNIVERSE}/places/{run_luau.PLACE}"


def call(method, url, body=None):
    args = ["-X", method, url]
    if body is not None:
        args += ["-H", "Content-Type: application/json", "--data-binary", "@-"]
        import subprocess
        out = subprocess.run(["curl", "-sS", "-w", "\n%{http_code}", *args], input=json.dumps(body), capture_output=True, text=True, check=True).stdout
    else:
        import subprocess
        out = subprocess.run(["curl", "-sS", "-w", "\n%{http_code}", *args], capture_output=True, text=True, check=True).stdout
    text, code = out.rsplit("\n", 1)
    try:
        data = json.loads(text) if text.strip() else {}
    except ValueError:
        data = {"raw": text[:500]}
    return int(code), data


def bundle(script):
    """The script with every module it could ask for in front of it."""
    names = set(re.findall(r'WaitForChild\("(\w+)"\)', script)) | set(re.findall(r'use\("(\w+)"\)', script))
    have, queue = {}, list(names)
    while queue:
        n = queue.pop()
        if n in have:
            continue
        for folder in ("ReplicatedStorage", "ServerScriptService"):
            p = os.path.join(ROOT, "src", folder, n + ".luau")
            if os.path.exists(p):
                src = open(p, encoding="utf-8").read().replace("--!strict\n", "")
                have[n] = (folder, src)
                queue += re.findall(r'WaitForChild\("(\w+)"\)', src)
    out = ["local __mods, __got = {}, {}",
           "local function require(m) local n = if type(m) == 'string' then m else m.Name; if __got[n] == nil then assert(__mods[n], 'no module ' .. n); __got[n] = __mods[n](n) end return __got[n] end",
           "local use = require"]
    for n, (folder, src) in have.items():
        out.append(f'__mods["{n}"] = function() local script = {{ Name = "{n}", Parent = game:GetService("{folder}") }}\n{src}\nend')
    return "\n".join(out) + "\n" + script


class Server:
    """with Server(version) as s: state, results, logs, error = s.run(luau)"""

    def __init__(self, version=None):
        self.version = version
        at = f"{BASE}/versions/{version}/game-servers" if version else f"{BASE}/game-servers"
        code, g = call("POST", at, {"serverType": "TEAM_TEST"})
        if "path" not in g:
            raise SystemExit(f"could not start a test server ({code}): {json.dumps(g)[:600]}")
        self.job = g["path"].split("/game-servers/")[1].split("/")[0]
        self.version = self.version or g.get("placeVersion")
        self.here = f"{BASE}/game-servers/{self.job}"
        print("test server", self.job[:8], "version", g.get("placeVersion"), file=sys.stderr)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        code, d = call("DELETE", self.here)
        print("test server stopped" if code < 300 else f"could not stop the server ({code}): {d}", file=sys.stderr)

    def run(self, script, timeout=90, raw=False):
        body = {"script": script if raw else bundle(script), "timeoutSeconds": int(timeout)}
        for k in range(30):
            code, t = call("POST", self.here + "/tasks", body)
            if "path" in t:
                break
            if code not in (404, 409, 400) or k == 29:
                raise SystemExit(f"could not run the script ({code}): {json.dumps(t)[:800]}")
            time.sleep(4)
        task, t0 = t["path"].split("/tasks/")[1], time.time()
        while t.get("state") not in ("COMPLETE", "FAILED", "CANCELLED", "COMPLETED", "SUCCEEDED"):
            time.sleep(1.5)
            _, t = call("GET", f"{self.here}/tasks/{task}")
            if time.time() - t0 > timeout + 60:
                break
        _, lg = call("GET", f"{self.here}/tasks/{task}/logs")
        out = t.get("output") or {}
        return t.get("state"), out.get("results", out), lg.get("gameServerLogs") or [], t.get("error")

    def log(self):
        _, d = call("GET", f"{API}/server-management/v1/universes/{run_luau.UNIVERSE}/places/{run_luau.PLACE}/versions/{self.version}/game-servers/{self.job}/logs?MaxPageSize=100")
        return d.get("gameServerLogs") or []


def main():
    a = argparse.ArgumentParser()
    a.add_argument("script")
    a.add_argument("--version", type=int)
    a.add_argument("--timeout", type=int, default=90)
    a.add_argument("--log", action="store_true", help="also print the server's own log")
    o = a.parse_args()
    with Server(o.version) as s:
        state, results, logs, error = s.run(open(o.script, encoding="utf-8").read(), o.timeout)
        for x in logs:
            print("log:", x.get("message"))
        if o.log:
            for x in s.log():
                print("server:", x.get("severity"), x.get("message"))
    print("state:", state)
    if error:
        print("error:", json.dumps(error))
    for r in results or []:
        print(r if isinstance(r, str) else json.dumps(r))
    sys.exit(0 if state in ("COMPLETE", "COMPLETED", "SUCCEEDED") else 1)


if __name__ == "__main__":
    main()
