"""See Test Site 7 without Roblox: build the map in a cloud run, render it with three.js, screenshot it.

    python3 tools/preview.py <version>          # dump the map from that place version, render all the views
    python3 tools/preview.py --cached           # render the last dump again (build/map_dump.json)
    python3 tools/preview.py --cached spawn sled   # only some views

Views are written to build/preview/<view>.png. It is an approximation (no Roblox materials, no Future lighting),
good for layout, scale, colour and composition.
"""
from __future__ import annotations

import base64
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
BUILD = os.path.join(ROOT, "build")
sys.path.insert(0, HERE)

VIEWS = {
    # name: camera position, look-at point
    "spawn": ((4, 7.5, 146), (0, 5, 60)),
    "aerial": ((300, 230, 360), (0, 0, 10)),
    "gate": ((0, 9, 300), (0, 12, 150)),
    "yard": ((-40, 14, 70), (10, 4, 0)),
    "sled": ((166, 9, 176), (152, 3, 90)),
    "dummies": ((4, 4.4, 110.5), (4, 2.6, 121)),
    "dummy": ((-4.4, 3.7, 116.6), (-6, 2.9, 121)),
    "bunker": ((-120, 10, 110), (-150, 8, 172)),
    "north": ((60, 30, -40), (-120, 20, -180)),
    "horizon": ((0, 70, -60), (-400, 40, -900)),
}


def load_textures() -> dict:
    """Texture id -> data URL of our own PNGs (so the preview shows the real fence, siding, stripes ...)."""
    db = json.load(open(os.path.join(BUILD, "textures", "assets.json")))
    out = {}
    for name, rec in db.items():
        img = rec.get("image")
        path = os.path.join(BUILD, "textures", name + ".png")
        if img and os.path.exists(path):
            out[img] = "data:image/png;base64," + base64.b64encode(open(path, "rb").read()).decode()
    return out


TEMPLATE = r"""<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;background:#000;overflow:hidden}</style>
<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script></head><body><script>
const D = __DATA__;
const TEXURL = __TEX__;
const VIEWS = __VIEWS__;
const W = innerWidth, H = innerHeight;
const renderer = new THREE.WebGLRenderer({antialias:true});
renderer.setSize(W, H);
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputEncoding = THREE.sRGBEncoding;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.05;
document.body.appendChild(renderer.domElement);
const scene = new THREE.Scene();
const HAZE = new THREE.Color(0xe8c49c).convertSRGBToLinear();
scene.fog = new THREE.FogExp2(HAZE, 0.00062);
// sky: haze at the horizon, warm blue above
{
  const c = document.createElement('canvas'); c.width = 2; c.height = 256;
  const g = c.getContext('2d'); const gr = g.createLinearGradient(0,0,0,256);
  gr.addColorStop(0, '#6f9fd0'); gr.addColorStop(0.55, '#b9c9d6'); gr.addColorStop(0.8, '#ecc9a0'); gr.addColorStop(1, '#e8c49c');
  g.fillStyle = gr; g.fillRect(0,0,2,256);
  const t = new THREE.CanvasTexture(c); t.encoding = THREE.sRGBEncoding;
  const sky = new THREE.Mesh(new THREE.SphereGeometry(5000, 32, 16), new THREE.MeshBasicMaterial({map:t, side:THREE.BackSide, fog:false, depthWrite:false}));
  sky.geometry.attributes.uv.array.forEach((v,i,a)=>{}); scene.add(sky);
}
const sunDir = new THREE.Vector3(D.sun[0], D.sun[1], D.sun[2]).normalize();
const sun = new THREE.DirectionalLight(0xffd9a8, 2.6);
sun.position.copy(sunDir.clone().multiplyScalar(600));
sun.castShadow = true; sun.shadow.mapSize.set(4096, 4096);
const sc = sun.shadow.camera; sc.left=-300; sc.right=300; sc.top=300; sc.bottom=-300; sc.near=10; sc.far=1600;
sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.4;
scene.add(sun); scene.add(sun.target);
scene.add(new THREE.HemisphereLight(0xbcd0ec, 0x8a6a50, 0.75));
// a sun disc
{ const s = new THREE.Mesh(new THREE.SphereGeometry(60, 16, 8), new THREE.MeshBasicMaterial({color:0xfff0d0, fog:false}));
  s.position.copy(sunDir.clone().multiplyScalar(4500)); scene.add(s); }

const loader = new THREE.TextureLoader();
const texCache = {};
function tex(id) {
  if (!TEXURL[id]) return null;
  if (!texCache[id]) { const t = loader.load(TEXURL[id]); t.encoding = THREE.sRGBEncoding; t.wrapS = t.wrapT = THREE.RepeatWrapping; t.anisotropy = 8; texCache[id] = t; }
  return texCache[id];
}
// three r128 takes hex colours as linear: convert, as Roblox's colours are sRGB
const col = h => new THREE.Color('#' + h).convertSRGBToLinear();
const MAT = {Neon:{e:1}, Glass:{r:0.1, m:0.2}, Metal:{r:0.45, m:0.6}, DiamondPlate:{r:0.4, m:0.6}, CorrodedMetal:{r:0.8, m:0.3},
  SmoothPlastic:{r:0.5, m:0}, Plastic:{r:0.6, m:0}, Concrete:{r:0.95, m:0}, Asphalt:{r:0.95, m:0}, Wood:{r:0.85, m:0},
  WoodPlanks:{r:0.85,m:0}, Fabric:{r:1,m:0}, Grass:{r:1,m:0}, Ground:{r:1,m:0}};
function material(hexc, mname, transp, map) {
  const k = MAT[mname] || {r:0.7, m:0};
  const o = {color: col(hexc), roughness: k.r ?? 0.7, metalness: k.m ?? 0};
  if (map) o.map = map;
  if (k.e) { o.emissive = col(hexc); o.emissiveIntensity = 1.4; }
  if (transp > 0.01) { o.transparent = true; o.opacity = 1 - transp; o.depthWrite = transp < 0.5; }
  return new THREE.MeshStandardMaterial(o);
}
// Roblox faces -> three's box face order (+X, -X, +Y, -Y, +Z, -Z)
const FACE = {Right:0, Left:1, Top:2, Bottom:3, Back:4, Front:5};
// the size of each face (u, v) for tiling
function faceSize(sz, f) { return [[sz[2],sz[1]],[sz[2],sz[1]],[sz[0],sz[2]],[sz[0],sz[2]],[sz[0],sz[1]],[sz[0],sz[1]]][f]; }
function textCanvas(text, fg, bg, w, h) {
  const c = document.createElement('canvas'); const s = 24; c.width = Math.max(32, Math.min(2048, w*s)); c.height = Math.max(16, Math.min(1024, h*s));
  const g = c.getContext('2d');
  if (bg) { g.fillStyle = '#' + bg; g.fillRect(0, 0, c.width, c.height); }
  g.fillStyle = '#' + fg; g.textAlign = 'center'; g.textBaseline = 'middle';
  const lines = text.split('\n'); let fs = c.height * 0.76 / lines.length;
  g.font = `900 ${fs}px Arial Black, Arial`;
  const widest = Math.max(...lines.map(l => g.measureText(l).width));
  if (widest > c.width * 0.88) { fs *= c.width * 0.88 / widest; g.font = `900 ${fs}px Arial Black, Arial`; }
  lines.forEach((l, i) => g.fillText(l, c.width/2, c.height/2 + (i - (lines.length-1)/2) * fs * 1.1));
  const t = new THREE.CanvasTexture(c); t.encoding = THREE.sRGBEncoding; t.anisotropy = 8; return t;
}
// a flat quad on a box face, for decals and signs
function faceQuad(m4, sz, f, mat) {
  const [u, v] = faceSize(sz, f);
  const q = new THREE.Mesh(new THREE.PlaneGeometry(u, v), mat);
  const e = 0.02;
  const place = [
    [[sz[0]/2+e,0,0],[0,Math.PI/2,0]], [[-sz[0]/2-e,0,0],[0,-Math.PI/2,0]],
    [[0,sz[1]/2+e,0],[-Math.PI/2,0,0]], [[0,-sz[1]/2-e,0],[Math.PI/2,0,0]],
    [[0,0,sz[2]/2+e],[0,0,0]], [[0,0,-sz[2]/2-e],[0,Math.PI,0]]][f];
  q.position.set(...place[0]); q.rotation.set(...place[1]);
  return q;
}
let shown = 0;
for (const p of D.parts) {
  const [shape, x,y,z, a,b,c,d,e,f,g,h,i, sx,sy,sz, hexc, mname, transp, refl, skins, scale, name] = p;
  const size = [sx, sy, sz];
  let geo;
  if (shape === 'Ball') geo = new THREE.SphereGeometry(Math.min(sx,sy,sz)/2, 24, 16);
  else if (shape === 'Cylinder') { geo = new THREE.CylinderGeometry(Math.min(sy,sz)/2, Math.min(sy,sz)/2, sx, 28); geo.rotateZ(Math.PI/2); }
  else if (shape === 'Sphere') { geo = new THREE.SphereGeometry(0.5, 24, 16); geo.scale(sx*scale[0], sy*scale[1], sz*scale[2]); }
  else if (shape === 'Wedge') {
    // Roblox's wedge: full height at the back (+Z), sloping down to the front (-Z)
    geo = new THREE.BoxGeometry(sx, sy, sz); const ps = geo.attributes.position;
    for (let k = 0; k < ps.count; k++) if (ps.getZ(k) < 0 && ps.getY(k) > 0) ps.setY(k, -sy/2);
    geo.computeVertexNormals();
  }
  else geo = new THREE.BoxGeometry(sx, sy, sz);
  let mats;
  const tiled = (skins || []).filter(s => s.k === 't');
  if (shape === 'Block' && tiled.length) {
    mats = [];
    for (let k = 0; k < 6; k++) mats.push(material(hexc, mname, transp));
    for (const s of tiled) {
      const fi = FACE[s.f]; const t = tex(s.id); if (!t) continue;
      const tt = t.clone(); tt.needsUpdate = true; const [u, v] = faceSize(size, fi); tt.repeat.set(u / s.u, v / s.v);
      const m = new THREE.MeshStandardMaterial({map: tt, color: col(s.c), roughness: 0.6, metalness: 0.2, transparent: true, alphaTest: 0.3});
      mats[fi] = m;
    }
    // a see-through part with a texture shows only the texture
    if (transp > 0.99) mats = mats.map((m, k) => tiled.some(s => FACE[s.f] === k) ? m : new THREE.MeshBasicMaterial({visible:false}));
  } else if (transp > 0.99) {
    mats = new THREE.MeshBasicMaterial({visible:false});
  } else mats = material(hexc, mname, transp);
  if (shape === 'Truss') { mats = material(hexc, mname, 0.45); }
  const mesh = new THREE.Mesh(geo, mats);
  const m4 = new THREE.Matrix4().set(a,b,c,x, d,e,f,y, g,h,i,z, 0,0,0,1);
  mesh.matrixAutoUpdate = false; mesh.matrix.copy(m4);
  mesh.castShadow = transp < 0.5; mesh.receiveShadow = true;
  scene.add(mesh); shown++;
  for (const s of (skins || [])) {
    if (s.k === 't') continue;
    const fi = FACE[s.f];
    let mat;
    if (s.k === 'd') { const t = tex(s.id); if (!t) continue; mat = new THREE.MeshStandardMaterial({map:t, color:col(s.c), transparent:true, opacity:1-(s.a||0), depthWrite:false, roughness:0.8}); }
    else { const [u, v] = faceSize(size, fi); mat = new THREE.MeshStandardMaterial({map: textCanvas(s.text, s.c, s.bg, u, v), transparent: !s.bg, roughness:0.7}); }
    const q = faceQuad(m4, size, fi, mat);
    const holder = new THREE.Group(); holder.matrixAutoUpdate = false; holder.matrix.copy(m4); holder.add(q); scene.add(holder);
  }
}
// wires: cubic curves between attachments
for (const w of D.wires) {
  const p0 = new THREE.Vector3(w[0],w[1],w[2]), d0 = new THREE.Vector3(w[3],w[4],w[5]).multiplyScalar(w[6]);
  const p3 = new THREE.Vector3(w[7],w[8],w[9]), d1 = new THREE.Vector3(w[10],w[11],w[12]).multiplyScalar(w[13]);
  const curve = new THREE.CubicBezierCurve3(p0, p0.clone().add(d0), p3.clone().sub(d1), p3);
  scene.add(new THREE.Mesh(new THREE.TubeGeometry(curve, 16, 0.07, 4), new THREE.MeshStandardMaterial({color:0x202022})));
}
// terrain
{
  const T = D.terrain, n = T.n, step = T.step;
  const geo = new THREE.PlaneGeometry(T.half*2, T.half*2, n-1, n-1); geo.rotateX(-Math.PI/2);
  const pos = geo.attributes.position; const colors = new Float32Array(pos.count*3);
  const mcol = {}; for (const k of T.mats) mcol[k] = col(T.colors[k] || 'c8a878');
  for (let j = 0; j < n; j++) { const row = T.rows[j];
    for (let i = 0; i < n; i++) {
      const hgt = (parseInt(row.substr(i*4, 3), 16) - 512) / 2, mi = parseInt(row[i*4+3], 16);
      // PlaneGeometry rows run from -z (top) to +z after the rotation
      const idx = j*n + i; pos.setY(idx, hgt);
      const c = mcol[T.mats[mi]] || col('c8a878'); const jitter = 0.94 + Math.random()*0.08;
      colors[idx*3] = c.r*jitter; colors[idx*3+1] = c.g*jitter; colors[idx*3+2] = c.b*jitter;
    } }
  geo.setAttribute('color', new THREE.BufferAttribute(colors, 3)); geo.computeVertexNormals();
  const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({vertexColors:true, roughness:1}));
  mesh.receiveShadow = true; mesh.castShadow = true; scene.add(mesh);
}
const camera = new THREE.PerspectiveCamera(62, W/H, 0.3, 9000);
function view(name) {
  const v = VIEWS[name] || VIEWS.spawn;
  camera.position.set(...v[0]); camera.lookAt(new THREE.Vector3(...v[1]));
  // keep the shadowed region round what the camera sees
  const c = new THREE.Vector3(...v[1]); sun.target.position.copy(c); sun.position.copy(c.clone().add(sunDir.clone().multiplyScalar(700)));
  sun.target.updateMatrixWorld();
  renderer.render(scene, camera);
}
window.VIEW = view;
THREE.DefaultLoadingManager.onLoad = () => { window.READY = true; };
setTimeout(() => { window.READY = true; }, 4000);
view((location.hash || '#spawn').slice(1));
</script></body></html>"""

SHOOT = r"""
const { chromium } = require('playwright');
(async () => {
  const [file, outDir, ...views] = process.argv.slice(2);
  const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: 1280, height: 640 } });
  page.on('console', m => { if (m.type() === 'error') console.log('page:', m.text()); });
  await page.goto('file://' + file);
  await page.waitForFunction(() => window.READY === true, null, { timeout: 120000 });
  for (const v of views) {
    await page.evaluate(v => window.VIEW(v), v);
    await page.waitForTimeout(300);
    await page.screenshot({ path: outDir + '/' + v + '.png' });
    console.log('shot', v);
  }
  await browser.close();
})();
"""


def dump(version: str) -> dict:
    import run_luau
    t = run_luau.execute(open(os.path.join(HERE, "dump_map.luau"), encoding="utf-8").read(), version)
    if t.get("state") != "COMPLETE":
        raise SystemExit(json.dumps(t.get("error"), indent=2))
    return json.loads(t["output"]["results"][0])


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    cache = os.path.join(BUILD, "map_dump.json")
    if "--cached" in sys.argv:
        data = json.load(open(cache))
        views = args or list(VIEWS)
    else:
        data = dump(args[0])
        json.dump(data, open(cache, "w"))
        views = args[1:] or list(VIEWS)
    print(f"map: {data['partCount']} parts ({len(data['parts'])} drawn), built in {data['buildTime']:.2f}s, "
          f"{len(data['wires'])} wires, sun {data['sun']}, clock {data.get('clock')}")
    html = (TEMPLATE.replace("__DATA__", json.dumps(data)).replace("__TEX__", json.dumps(load_textures()))
            .replace("__VIEWS__", json.dumps(VIEWS)))
    out_dir = os.path.join(BUILD, "preview")
    os.makedirs(out_dir, exist_ok=True)
    page = os.path.join(out_dir, "preview.html")
    open(page, "w").write(html)
    shoot = os.path.join(out_dir, "shoot.cjs")
    open(shoot, "w").write(SHOOT)
    subprocess.run(["node", shoot, page, out_dir, *views], check=True)


if __name__ == "__main__":
    main()
