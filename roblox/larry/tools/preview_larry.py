"""Render Larry's poses: runs LarryRig inside a Roblox Luau session (no place upload needed), dumps the posed
parts and writes build/larry.html (three.js).   python3 tools/preview_larry.py"""
import json, os, re, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SW = os.path.join(os.path.dirname(ROOT), "skinwalker", "tools")
src = open(os.path.join(ROOT, "src", "ReplicatedStorage", "LarryRig.luau")).read()
body = open(os.path.join(HERE, "dump_larry_body.luau")).read()
script = "local Rig = (function()\n" + src + "\nend)()\n" + body
tmp = os.path.join(ROOT, "build", "dump_larry.luau")
os.makedirs(os.path.dirname(tmp), exist_ok=True)
open(tmp, "w").write(script)
res = subprocess.run([sys.executable, os.path.join(SW, "run_luau.py"), tmp], capture_output=True, text=True).stdout
line = next((l for l in res.splitlines() if l.startswith("[{")), None)
if not line:
    print(res[-3000:])
    raise SystemExit("no dump")
parts = json.loads(line)
KIND = {"ell": "Ellipsoid", "ball": "Ball", "block": "Block", "wedge": "Wedge", "ecyl": "ECyl"}
data = []
for p in parts:
    if p["transparency"] >= 0.99:
        continue
    data.append({"name": p["name"], "shape": KIND[p["kind"]], "cf": p["cf"], "size": p["size"], "color": p["color"],
                 "material": "Neon" if p["material"] == "Neon" else "SmoothPlastic", "transparency": p["transparency"],
                 "lights": []})
data.append({"name": "Floor", "shape": "Block", "cf": [0, -0.5, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1], "size": [90, 1, 30],
             "color": [176, 132, 92], "material": "SmoothPlastic", "transparency": 0, "lights": []})
t = re.search(r'TEMPLATE = r"""(.*?)"""', open(os.path.join(SW, "make_preview.py")).read(), re.S).group(1)
t = t.replace("Wedge: wedgeGeo(),", "Wedge: wedgeGeo(),\n  ECyl: new THREE.CylinderGeometry(0.5,0.5,1,24).rotateZ(-Math.PI/2),")
t = t.replace("applyView((location.hash||'#front').slice(1));", "applyView((location.hash||'#front').slice(1));"
              "if(QS.get('cam')){const c=QS.get('cam').split(',').map(Number);camera.position.set(c[0],c[1],c[2]);camera.lookAt(c[3],c[4],c[5]);}")
t = t.replace("scene.fog = new THREE.FogExp2(0x1a1e26, location.search.includes('noceil') ? 0.0 : 0.012);", "scene.fog=null;")
t = t.replace("scene.background = new THREE.Color(0x0b0d12);", "scene.background = new THREE.Color(0xe8dcc8);")
t = t.replace("new THREE.HemisphereLight(0x3a4458, 0x0c0a08, 0.55)", "new THREE.HemisphereLight(0xffffff, 0x806050, 1.6)")
out = os.path.join(ROOT, "build", "larry.html")
open(out, "w").write(t.replace("__DATA__", json.dumps(data)))
print("wrote", out, len(data), "parts")
