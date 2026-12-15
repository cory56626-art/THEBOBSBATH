"""Run a Luau file inside the game via Open Cloud Luau Execution and print the result.

    python3 tools/run_luau.py tools/test_game.luau [version]
The place comes from tools/place.json. Use the environment's Roblox credential or the managed proxy.
"""
import json
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
CFG = json.load(open(os.path.join(HERE, "place.json")))
UNIVERSE, PLACE = CFG["universe"], CFG["place"]
BASE = "https://apis.roblox.com/cloud/v2"


def curl(*args):
    key = os.environ.get("ROBLOX_OPEN_CLOUD_API_KEY")
    # Supply the header on stdin so the credential never enters command arguments or error reports.
    header = f"x-api-key: {key}\n" if key else ""
    out = subprocess.run(["curl", "-sS", "-H", "@-", *args], input=header,
                         capture_output=True, text=True, check=True).stdout
    return json.loads(out) if out.strip() else {}


def execute(src, version=None):
    """Run src in the place (a version of it, or the live one) and return the finished task."""
    path = f"{BASE}/universes/{UNIVERSE}/places/{PLACE}"
    if version:
        path += f"/versions/{version}"
    task = curl("-X", "POST", f"{path}/luau-execution-session-tasks", "-H", "Content-Type: application/json",
                "--data-binary", json.dumps({"script": src, "timeout": "300s"}))
    if "path" not in task:
        raise RuntimeError(json.dumps(task, indent=2))
    for _ in range(120):
        time.sleep(3)
        t = curl(f"{BASE}/{task['path']}")
        if t.get("state") in ("COMPLETE", "FAILED", "CANCELLED"):
            return t
    raise TimeoutError("timed out waiting for task")


def main():
    src = open(sys.argv[1], encoding="utf-8").read()
    version = sys.argv[2] if len(sys.argv) > 2 else None
    path = f"{BASE}/universes/{UNIVERSE}/places/{PLACE}"
    if version:
        path += f"/versions/{version}"
    task = curl("-X", "POST", f"{path}/luau-execution-session-tasks", "-H", "Content-Type: application/json",
                "--data-binary", json.dumps({"script": src, "timeout": "300s"}))
    if "path" not in task:
        print(json.dumps(task, indent=2))
        sys.exit(1)
    for _ in range(120):
        time.sleep(3)
        t = curl(f"{BASE}/{task['path']}")
        if t.get("state") in ("COMPLETE", "FAILED", "CANCELLED"):
            print("state:", t["state"])
            if t.get("error"):
                print("error:", json.dumps(t["error"], indent=2))
            for r in (t.get("output") or {}).get("results", []):
                print(r)
            logs = curl(f"{BASE}/{task['path']}/logs")
            for page in logs.get("luauExecutionSessionTaskLogs", []):
                for m in page.get("messages", []):
                    print("log:", m)
            sys.exit(0 if t["state"] == "COMPLETE" else 1)
    print("timed out waiting for task")
    sys.exit(1)


if __name__ == "__main__":
    main()
