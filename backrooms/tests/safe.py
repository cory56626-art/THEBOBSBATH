#!/usr/bin/env python3
"""python tests/safe.py : tries to get bad things past tools/safe.py.  Every one has to be caught, and the real game has to get through.  About 10 seconds.

Nothing here does harm, and nothing is sent to Roblox: it works on copies in a temporary folder."""
import json, os, re, shutil, struct, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import cloud, safe

IN_FILE = re.findall(r'^\t\["([^\n]+?)"\] = function', open(os.path.join(ROOT, "tests/plant.luau")).read(), re.M)

EARS, MAIN = "src/client/Ears.luau", "src/server/Main.server.luau"
IN_CODE = {                                                    # as if something bad had got into our own files
    "fetches a script by its number": 'require(9126195224)',
    "fetches a script, number kept apart": 'local id = 9126195224\nrequire(id)',
    "fetches a script under another name": 'local r = require\nr(9126195224)',
    "fetches a script, number as words": 'require(tonumber("9126195224"))',
    "fetches a script, no brackets": 'require "x"',
    "fetches a script from a list": 'require(({ 9126195224 })[1])',
    "runs words as code": 'loadstring("print(1)")()',
    "runs words as code, name in halves": 'getfenv()["load" .. "string"]("print(1)")()',
    "talks to the internet": 'game:GetService("HttpService"):PostAsync("x", "y")',
    "talks to the internet, name in halves": 'game:GetService("Http" .. "Service")',
    "talks to the internet, name kept apart": 'local n = "HttpServ" .. "ice"\ngame:GetService(n)',
    "talks to the internet, name scrambled": 'game:GetService("\\72ttpService")',
    "talks to the internet, no GetService": 'local h = game["HttpService"]',
    "talks to the internet through workspace": 'local h = workspace.Parent["Http" .. "Service"]',
    "talks to the internet, name backwards": 'local h = script.Parent[("ecivreSpttH"):reverse()]',
    "talks to the internet, name in numbers": 'local h = script.Parent[string.char(72, 116)]',
    "talks to the internet, name in small bits": 'local h = script.Parent["Ht" .. "tpSe" .. "rvi" .. "ce"]',
    "talks to the internet, name glued together": 'local h = script.Parent[table.concat({ "Http", "Service" })]',
    "climbs up to the whole game": 'local g = script.Parent.Parent.Parent',
    "climbs up from workspace": 'local g = workspace.Parent',
    "runs words hidden in a list of numbers": 'local s = utf8.char(112, 114)',
    "finds the internet by its kind": 'local h = script:FindFirstAncestorOfClass("DataModel")',
    "gives the whole game another name": 'local g = game\ng:GetService("Lighting")',
    "asks for a service through a script": 'script.Parent.Parent.Parent:GetService("Players")',
    "puts in models by number": 'game:GetService("InsertService"):LoadAsset(1818)',
    "asks people for Robux": 'game:GetService("MarketplaceService"):PromptProductPurchase(nil, 1)',
    "sends people to another game": 'game:GetService("TeleportService"):Teleport(1818)',
    "leaves a door open for other scripts": '_G.door = function() end',
    "somebody else's sound": 'local s = "rbxassetid://9117823639"',
    "somebody else's sound, only the number": 'local s = 9117823639',
    "somebody else's sound, number with lines": 'local s = 9_117_823_639',
    "somebody else's sound, number in hex": 'local s = 0x21F774697',
    "somebody else's sound, number as words": 'local s = "9117823639"',
    "somebody else's sound, number added up": 'local s = "rbxassetid://" .. (1800 + 18)',
    "somebody else's sound, number in halves": 'local s = "rbxassetid://" .. 18 .. 18',
    "somebody else's sound, address in halves": 'local s = "rbxasset" .. "id://1818"',
    "somebody else's sound, address in thirds": 'local s = "rbxassetid:" .. "//1818"',
    "somebody else's sound, old address": 'local s = "http://www.roblox.com/asset/?id=1818"',
    "words with sums inside": 'local s = `rbxassetid://{1818}`',
    "letters you can't see": '-- \u202e nothing here',
    "letters that look like others": 'local \u0430 = 1',
}


def lie(i, **new):
    """Roblox answering something else about one thing"""
    def f(real, method, path, *a, **k):
        r = real(method, path, *a, **k)
        return {**r, **new} if path.endswith("/assets/" + i) else r
    return f


def refuse(e):
    def f(real, method, path, *a, **k):
        if path.endswith("/assets/9126195224"): raise e
        return real(method, path, *a, **k)
    return f


ANSWERS = {                                                    # as if Roblox had said something else
    "a sound was taken down": lie("9126195224", moderationResult={"moderationState": "Rejected"}),
    "a sound is still being looked at": lie("9126195224", moderationResult={"moderationState": "Reviewing"}),
    "a sound was put away": lie("9126195224", state="Archived"),
    "one of our shapes was taken down": lie("138321230092463", moderationResult={"moderationState": "Rejected"}),
    "a sound is now called something else": lie("9126195224", displayName="Something else"),
    "a sound now belongs to somebody else": lie("9126195224", creationContext={"creator": {"userId": "1"}}),
    "a sound turned out to be a model": lie("9126195224", assetType="Model"),
    "one of our shapes isn't ours": lie("138321230092463", creationContext={"creator": {"userId": "1"}}),
    "Roblox doesn't know a sound": refuse(cloud.Refused(404, "", "")),
    "no answer from Roblox": refuse(ConnectionError()),
}


def chunk(name, data):
    return name + struct.pack("<III", 0, len(data), 0) + data


def raw(b, piece):
    return b[:-len(TAIL)] + piece + TAIL


TAIL = b""
RAW = {
    "a kind of thing nobody knows yet": lambda b: raw(b, chunk(b"INST", struct.pack("<I", 9999) + struct.pack("<I", 10) + b"FutureLink" + b"\0" + struct.pack("<I", 0))),
    "an address in a part nobody knows yet": lambda b: raw(b, chunk(b"NEWS", struct.pack("<I", 17) + b"rbxassetid://1818")),
    "a piece that can't be read": lambda b: raw(b, b"PROP" + struct.pack("<III", 9, 400, 0) + b"\x01" * 9),
    "a file cut in half": lambda b: b[:len(b) // 2],
    "not a game file": lambda b: b"<roblox xmlns:xmime=\"x\"></roblox>",
    "an empty file": lambda b: b"",
}


def attacks(tmp, game):
    """every bad thing: (name, file, folder it was built from)"""
    def plant(k):
        out = os.path.join(tmp, "file %d.rbxl" % IN_FILE.index(k))
        subprocess.run(["lune", "run", os.path.join(ROOT, "tests/plant.luau"), game, k, out], check=True, capture_output=True)
        return "in the file: " + k, out, ROOT

    def code(k, edit=None):
        here = tempfile.mkdtemp(dir=tmp)
        for d in ("src", "assets"): shutil.copytree(os.path.join(ROOT, d), os.path.join(here, d))
        shutil.copy(os.path.join(ROOT, "default.project.json"), here)
        if edit: edit(here)
        else:
            f = os.path.join(here, MAIN if len(k) % 2 else EARS)
            s = open(f).read(); open(f, "w").write(IN_CODE[k] + "\n" + s)
        out = os.path.join(here, "game.rbxl")
        subprocess.run(["rojo", "build", here, "-o", out], check=True, capture_output=True)
        return "in our code: " + k, out, here

    def claimed(here):
        f = os.path.join(here, "assets/ids.json"); d = json.load(open(f)); d["mine"] = 9117823639; json.dump(d, open(f, "w"))

    with ThreadPoolExecutor(8) as pool:
        yield from pool.map(plant, IN_FILE)
        yield from pool.map(code, IN_CODE)
        yield code("somebody else's sound written down as ours", claimed)
    global TAIL
    b = open(game, "rb").read(); TAIL = b[b.rindex(b"END\0"):]
    for n, (k, f) in enumerate(RAW.items()):
        out = os.path.join(tmp, "raw %d.rbxl" % n); open(out, "wb").write(f(b))
        yield "in the raw file: " + k, out, ROOT


def main():
    answers, real = {}, cloud.call

    def call(method, path, *a, **k):                           # ask Roblox once for each thing
        if method != "GET": raise AssertionError("this test may not change anything on Roblox: " + path)
        if path not in answers:
            try: answers[path] = real(method, path, *a, **k)
            except cloud.Refused as e: answers[path] = e
        if isinstance(answers[path], Exception): raise answers[path]
        return answers[path]
    cloud.call = call
    past, n = [], 0
    with tempfile.TemporaryDirectory() as tmp:
        game = os.path.join(tmp, "game.rbxl")
        subprocess.run(["sh", os.path.join(ROOT, "tools/build.sh"), game], check=True, capture_output=True)

        def ok(path, here=ROOT):
            said = []
            return safe.check(path, here, said.append), said
        good, said = ok(game)
        if not good: sys.exit("the real game doesn't get through:\n" + "\n".join(said))
        todo = list(attacks(tmp, game))
        with ThreadPoolExecutor(8) as pool: out = list(pool.map(lambda t: ok(t[1], t[2]), todo))
        for (k, _, _), (good, said) in zip(todo, out):
            n += 1
            if good: past.append(k)
            print(("GOT PAST  " if good else "caught    ") + k + ("" if good else "  ->  " + said[0][7:120]))
        for k, f in ANSWERS.items():
            cloud.call = lambda *a, _f=f, **kw: _f(call, *a, **kw)
            good, said = ok(game); n += 1
            if good: past.append(k)
            print(("GOT PAST  " if good else "caught    ") + "Roblox says: " + k + ("" if good else "  ->  " + said[0][7:120]))
        cloud.call = call
        for k, path in (("a bad file", todo[0][1]), ("a bad file, only saved", todo[0][1])):    # and publishing really refuses
            n += 1
            try: cloud.publish(path, live="only" not in k); stopped = False
            except SystemExit: stopped = True
            except AssertionError: stopped = False
            if not stopped: past.append("publishing " + k)
            print(("caught    " if stopped else "GOT PAST  ") + "publishing " + k)
    print(f"{n} tried, {n - len(past)} caught, {len(past)} got past"); sys.exit(bool(past))


if __name__ == "__main__":
    main()
