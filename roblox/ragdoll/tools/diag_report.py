"""The flight recorder report: what live servers logged, summed up and laid out as a timeline.

    python3 tools/diag_report.py            # the last 6 hours
    python3 tools/diag_report.py 24         # the last 24 hours
    python3 tools/diag_report.py --cached   # build/diag.json from the last read, without asking Roblox again

Writes build/diag.json (the raw entries plus the summary), which tools/diag_page.py turns into a web page.
"""
from __future__ import annotations

import collections
import json
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BUILD = os.path.join(ROOT, "build")
sys.path.insert(0, HERE)


def fetch(hours: int) -> dict:
    import run_luau
    src = open(os.path.join(HERE, "read_diag.luau"), encoding="utf-8").read().replace("__HOURS__", str(hours))
    t = run_luau.execute(src)
    if t.get("state") != "COMPLETE":
        raise RuntimeError(json.dumps(t.get("error"), indent=2))
    return json.loads(t["output"]["results"][0])


def clock(t: int) -> str:
    return time.strftime("%H:%M:%S", time.gmtime(t))


STACK = re.compile(r"Script '([^']+)', Line (\d+)[ ]*-?[ ]*([^\n]*)")


def condense(m: str) -> str:
    """An error with its stack, as one line (what the live servers now send themselves)."""
    if "\n" not in m:
        return m
    where = []
    for path, line, fn in STACK.findall(m)[:4]:
        fn = fn.replace("function ", "").strip()
        where.append(f"{path.rsplit('.', 1)[-1]}:{line}" + (f" {fn}" if fn else ""))
    first = m.split("\n", 1)[0]
    return first + ("  @ " + " < ".join(where) if where else "")


def fold(E: list) -> list:
    """The same line from the same place, again and again in a row, as one line with a count."""
    out = []
    for e in E:
        e = dict(e, m=condense(e.get("m", "")))
        last = out[-1] if out else None
        if last and last.get("s") == e.get("s") and last.get("src") == e.get("src") and last["m"] == e["m"] \
                and not e.get("c"):
            last["n"] = last.get("n", 1) + e.get("n", 1)
            last["until"] = e["t"]
        else:
            out.append(e)
    return out


def summarize(data: dict) -> dict:
    E = fold(sorted(data["entries"], key=lambda e: e.get("t", 0)))
    counters: collections.Counter = collections.Counter()
    servers: dict = {}
    perf, cperf, devices, errors = [], [], [], collections.Counter()
    for e in E:
        s = e.get("s", "?")
        sv = servers.setdefault(s, {"first": e["t"], "last": e["t"], "players": set(), "version": None})
        sv["last"] = max(sv["last"], e["t"])
        src, m = e.get("src", ""), e.get("m", "")
        if src.startswith("p") or src.startswith("client"):
            sv["players"].add(src)
        if m.startswith("server started, place version"):
            sv["version"] = m.rsplit(" ", 1)[-1]
        c = e.get("c")
        if src == "stats" and isinstance(c, dict):
            counters.update({k: v for k, v in c.items() if isinstance(v, (int, float))})
        elif src == "perf" and isinstance(c, dict):
            perf.append(c)
        elif m.startswith("perf:") and isinstance(c, dict):
            cperf.append(c)
        if m.startswith("device:"):
            devices.append(m[8:].split(",")[0])
        if e.get("l") == "E" or m.startswith("ERROR") or "FAILED" in m or "CRASHED" in m:
            errors[(src if src in ("server", "selftest") else "client") + ": " + m[:260]] += e.get("n", 1)

    def pre(prefix):
        return {k[len(prefix):]: v for k, v in counters.items() if k.startswith(prefix)}

    uses, hits, misses = pre("use."), pre("hit."), pre("miss.")
    weapons = []
    for w in sorted(set(uses) | set(hits), key=lambda w: -uses.get(w, 0)):
        weapons.append({"id": w, "uses": uses.get(w, 0), "hits": hits.get(w, 0), "misses": misses.get(w, 0)})

    def avg(rows, k):
        v = [r[k] for r in rows if isinstance(r.get(k), (int, float)) and r[k] >= 0]
        return round(sum(v) / len(v), 1) if v else None

    def low(rows, k):
        v = [r[k] for r in rows if isinstance(r.get(k), (int, float)) and r[k] >= 0]
        return min(v) if v else None

    return {
        "entries": len(E),
        "servers": {k: {"first": v["first"], "last": v["last"], "players": len(v["players"]), "version": v["version"]}
                    for k, v in servers.items()},
        "players": counters.get("players.joined", 0),
        "devices": dict(collections.Counter(devices)),
        "server": {"hz": avg(perf, "hz"), "hzLow": low(perf, "hz"), "phys": avg(perf, "phys"),
                   "physLow": low(perf, "phys"), "mem": avg(perf, "mem"), "step": avg(perf, "stepMs"),
                   "netOut": avg(perf, "netOut")},
        "client": {"fps": avg(cperf, "fps"), "fpsLow": low(cperf, "fpsLow"), "ping": avg(cperf, "ping"),
                   "mem": avg(cperf, "mem")},
        "dummies": perf[-1] if perf else None,
        "perfSeries": perf[-120:],
        "clientSeries": cperf[-120:],
        "weapons": weapons,
        "rejects": pre("reject."),
        "bones": dict(sorted(pre("bone.").items(), key=lambda kv: -kv[1])),
        "damage": pre("dmg."),
        "fx": pre("fx."),
        "econ": pre("econ."),
        "requests": pre("req."),
        "client_counts": pre("c."),
        "errors": errors.most_common(12),
        "selftestVersion": data.get("selftestVersion"),
        "timeline": E,
    }


def fmt_report(S: dict, hours: int) -> str:
    L = []
    w = L.append
    w(f"BONEBREAK FLIGHT RECORDER  ·  last {hours} h (UTC)  ·  {S['entries']} entries, {len(S['servers'])} server(s)")
    for sid, v in S["servers"].items():
        w(f"  server {sid}  v{v['version'] or '?'}  {clock(v['first'])}-{clock(v['last'])}  players seen: {v['players']}")
    if S["devices"]:
        w("devices: " + ", ".join(f"{k} x{n}" for k, n in S["devices"].items()))
    sp, cp = S["server"], S["client"]
    if sp["hz"] is not None:
        w(f"server: {sp['hz']} Hz (low {sp['hzLow']}), physics {sp['phys']} fps (low {sp['physLow']}), "
          f"{sp['mem']} MB, sim step {sp['step']} ms, sending {sp['netOut']} kbps")
    if cp["fps"] is not None:
        w(f"clients: {cp['fps']} fps (worst second {cp['fpsLow']}), ping {cp['ping']} ms, {cp['mem']} MB")
    d = S["dummies"]
    if d:
        w(f"dummies now: {d.get('dummies')} total - walking {d.get('walking')}, standing still {d.get('still')}, "
          f"down {d.get('down')}, dead {d.get('dead')}, held {d.get('held')}, client-owned {d.get('clientOwned')}")
    if S["weapons"]:
        w("combat: " + " | ".join(
            f"{x['id']} {x['hits']}/{x['uses']} hit" + (f" ({x['misses']} air)" if x["misses"] else "")
            for x in S["weapons"]))
    if S["rejects"]:
        w("refused: " + ", ".join(f"{k} {v}" for k, v in sorted(S["rejects"].items(), key=lambda kv: -kv[1])))
    if S["bones"]:
        w(f"bones broken: {sum(S['bones'].values())}  (" + ", ".join(f"{k} {v}" for k, v in list(S['bones'].items())[:8])
          + ")")
    fx = S["fx"]
    if fx:
        w(f"body: {fx.get('hit', 0)} hits landed, {fx.get('ko', 0)} KOs, {fx.get('getup', 0)} get-ups, "
          f"{fx.get('heal', 0)} heals, {fx.get('thud', 0)} ragdoll impacts, {fx.get('boom', 0)} explosions")
    if S["damage"]:
        w("damage dealt: " + ", ".join(f"{k} {v}" for k, v in S["damage"].items()))
    e = S["econ"]
    if e:
        w(f"economy: +{e.get('xp', 0)} XP, +${e.get('cash', 0)}, {e.get('levelup', 0)} level-ups, "
          f"{e.get('quest', 0)} quests")
    if S["client_counts"]:
        w("on the clients: " + ", ".join(f"{k} {v}" for k, v in sorted(S["client_counts"].items(), key=lambda kv: -kv[1])))
    w(f"self-test last ran on version {S['selftestVersion']}")
    if S["errors"]:
        w("errors (folded):")
        for m, n in S["errors"]:
            w(f"  x{n:<4} {m}")
    else:
        w("errors: none")
    w("")
    w("── timeline ──")
    for x in S["timeline"][-160:]:
        n = f" (x{x['n']})" if x.get("n", 1) > 1 else ""
        w(f"{clock(x['t'])} {x.get('s', '?')[:6]} {x.get('src', ''):<8} {x.get('m', '')}{n}")
    return "\n".join(L)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    hours = int(args[0]) if args else 6
    os.makedirs(BUILD, exist_ok=True)
    path = os.path.join(BUILD, "diag.json")
    if "--cached" in sys.argv:
        data = json.load(open(path))["raw"]
    else:
        data = fetch(hours)
    S = summarize(data)
    with open(path, "w") as fh:
        json.dump({"raw": data, "summary": S, "hours": hours}, fh)
    print(fmt_report(S, hours))


if __name__ == "__main__":
    main()
