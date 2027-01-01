#!/usr/bin/env python3
"""Everything this game needs from Roblox's Open Cloud.

  cloud.py upload FILE KIND NAME       upload a Model, Image or Audio, print its asset id
  cloud.py publish FILE.rbxl [--save]  put a place file live (--save: keep it as a version nobody plays), once safe.py finds nothing wrong
  cloud.py run SCRIPT.luau [VERSION]   run a script inside the place on Roblox's servers, game scripts off
  cloud.py live SCRIPT.luau [VERSION]  the same inside a real private test server, game scripts on
  cloud.py versions                    the newest versions of the place

The API key is added by the environment's proxy. Outside it, set ROBLOX_API_KEY.
"""
import json, os, sys, time, uuid, urllib.request, urllib.error

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://apis.roblox.com"
CFG = json.load(open(os.path.join(HERE, "roblox.json")))
UNI, PLACE = CFG["universeId"], CFG["placeId"]
MIME = {".fbx": "model/fbx", ".glb": "model/gltf-binary", ".png": "image/png", ".jpg": "image/jpeg", ".ogg": "audio/ogg", ".mp3": "audio/mpeg", ".wav": "audio/wav"}


class Refused(Exception):
    def __init__(self, code, text, url):
        super().__init__(f"{code} {url}: {text[:700]}")
        self.code = code


def call(method, path, body=None, form=None, raw=None, timeout=300):
    url = path if path.startswith("http") else API + path
    head, data = {"User-Agent": "backrooms-tools"}, None
    if os.environ.get("ROBLOX_API_KEY") and url.startswith(API):
        head["x-api-key"] = os.environ["ROBLOX_API_KEY"]
    if form:
        b = uuid.uuid4().hex
        name, content, mime = form
        data = (f'--{b}\r\nContent-Disposition: form-data; name="request"\r\n\r\n{json.dumps(body)}\r\n'
                f'--{b}\r\nContent-Disposition: form-data; name="fileContent"; filename="{name}"\r\nContent-Type: {mime}\r\n\r\n').encode() + content + f"\r\n--{b}--\r\n".encode()
        head["Content-Type"] = "multipart/form-data; boundary=" + b
    elif raw is not None:
        data, head["Content-Type"] = raw, "application/octet-stream"
    elif body is not None:
        data, head["Content-Type"] = json.dumps(body).encode(), "application/json"
    for k in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, data=data, method=method, headers=head), timeout=timeout) as r:
                out = r.read()
                return json.loads(out) if out.strip()[:1] in (b"{", b"[") else out
        except urllib.error.HTTPError as e:
            text = e.read().decode("utf8", "replace")
            if e.code in (429, 502, 503, 504) and k < 5:
                time.sleep(4 * (k + 1))
                continue
            raise Refused(e.code, text, url) from None
        except (urllib.error.URLError, ConnectionError, TimeoutError):
            if k == 5:
                raise
            time.sleep(3 * (k + 1))


def done(d, limit=600):
    t0 = time.time()
    while not d.get("done"):
        if time.time() - t0 > limit:
            raise TimeoutError(json.dumps(d)[:300])
        time.sleep(2)
        d = call("GET", "/assets/v1/" + (d.get("path") or "operations/" + d["operationId"]))
    if d.get("error"):
        raise Refused(400, json.dumps(d["error"]), "operation")
    return d["response"]


def creator():
    """who owns the game, asked for each time so it never sits in the repo"""
    return {"userId": call("GET", f"/cloud/v2/universes/{UNI}")["user"].split("/")[-1]}


def upload(path, kind, name, about=""):
    meta = {"assetType": kind, "displayName": name[:50], "description": about or name, "creationContext": {"creator": creator()}}
    r = done(call("POST", "/assets/v1/assets", meta, form=(os.path.basename(path), open(path, "rb").read(), MIME[os.path.splitext(path)[1].lower()])))
    return int(r["assetId"]), (r.get("moderationResult") or {}).get("moderationState")


def playing():
    """how many people are in the game right now, or None if Roblox doesn't say"""
    for _ in range(4):
        try:
            with urllib.request.urlopen("https://games.roblox.com/v1/games?universeIds=%s" % UNI, timeout=20) as r:
                return int(json.load(r)["data"][0]["playing"])
        except Exception:
            time.sleep(6)
    return None


def publish(path, live=True):
    import safe
    if not safe.check(path):
        raise SystemExit("not published")
    if live and playing() != 0:
        raise SystemExit("not published: somebody is playing, or Roblox doesn't say whether anybody is")
    sent = open(path, "rb").read()
    r = done(call("PATCH", f"/assets/v1/assets/{PLACE}", {"assetId": PLACE, "assetType": "Place", "published": live}, form=(os.path.basename(path), sent, "application/octet-stream"), timeout=900))
    if live:
        for k in range(12):                           # is what people get really the file that was checked?
            if safe.now() == sent:
                print("what's live is exactly the file that was checked")
                break
            time.sleep(5)
        else:
            print("WRONG: what's live on Roblox is not the file that was sent. Look at it now")
    return int(r["revisionId"]), bool(r.get("isPublished"))


def versions(n=10):
    return [(int(v["path"].split("/")[-1]), bool(v.get("published")), v["createTime"]) for v in call("GET", f"/assets/v1/assets/{PLACE}/versions?maxPageSize={n}")["assetVersions"]]


def run(script, version=None, timeout=120, binary=False):
    base = f"/cloud/v2/universes/{UNI}/places/{PLACE}" + (f"/versions/{version}" if version else "")
    t = call("POST", base + "/luau-execution-session-tasks", {"script": script, "timeout": f"{timeout}s", **({"enableBinaryOutput": True} if binary else {})})
    p, t0 = t["path"], time.time()
    while t.get("state") not in ("COMPLETE", "FAILED", "CANCELLED") and time.time() - t0 < timeout + 240:
        time.sleep(2)
        t = call("GET", "/cloud/v2/" + p)
    logs = [m.get("message", "") for g in call("GET", f"/cloud/v2/{p}/logs?maxPageSize=10000&view=STRUCTURED").get("luauExecutionSessionTaskLogs", []) for m in g.get("structuredMessages", [])]
    out = call("GET", t["binaryOutputUri"]) if t.get("binaryOutputUri") else None
    return t.get("state"), (t.get("output") or {}).get("results"), logs, t.get("error"), out


def live(script, version=None, timeout=120):
    base = f"/game-runtime/v1/universes/{UNI}/places/{PLACE}"
    g = call("POST", (f"{base}/versions/{version}" if version else base) + "/game-servers", {"serverType": "TEAM_TEST"})
    job = g["path"].split("/game-servers/")[1].split("/")[0]
    here = f"{base}/game-servers/{job}"
    try:
        for k in range(24):
            try:
                t = call("POST", here + "/tasks", {"script": script, "timeoutSeconds": timeout})
                break
            except Refused as e:
                if e.code not in (400, 404, 409) or k == 23:
                    raise
                time.sleep(5)
        task, t0 = t["path"].split("/tasks/")[1], time.time()
        while t.get("state") not in ("COMPLETE", "FAILED", "CANCELLED", "COMPLETED", "SUCCEEDED") and time.time() - t0 < timeout + 120:
            time.sleep(2.5)
            t = call("GET", f"{here}/tasks/{task}")
        logs = [str(m.get("message")) for m in call("GET", f"{here}/tasks/{task}/logs").get("gameServerLogs") or []]
        try:
            v = version or g.get("placeVersion")
            for x in call("GET", f"/server-management/v1/universes/{UNI}/places/{PLACE}/versions/{v}/game-servers/{job}/logs?MaxPageSize=100").get("gameServerLogs") or []:
                logs.append(f"[server {x.get('severity')}] {x.get('message')} {x.get('stackTrace') or ''}")
        except Refused as e:
            logs.append("no server log: " + str(e)[:200])
        return t.get("state"), t.get("output"), logs, t.get("error")
    finally:
        call("DELETE", here)


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a:
        sys.exit(__doc__)
    if a[0] == "upload":
        print(*upload(a[1], a[2], a[3]))
    elif a[0] == "publish":
        print(*publish(a[1], "--save" not in a))
    elif a[0] == "versions":
        for v in versions():
            print(*v)
    elif a[0] in ("run", "live"):
        r = (run if a[0] == "run" else live)(open(a[1]).read(), a[2] if len(a) > 2 else None)
        print("\n".join(r[2]))
        print("==", r[0], json.dumps(r[1])[:6000], json.dumps(r[3])[:3000] if r[3] else "")
