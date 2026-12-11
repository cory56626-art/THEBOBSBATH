"""Sculpt THE PACER as a real 3D model: build/pacer.glb (uploaded to Roblox as a Model asset by upload_model.py).

    python3 tools/pacer_model.py [--preview]

What's in it (model space is studs, y up, the Pacer faces -z, its feet on y = 0):
  Body      one skinned mesh: a gaunt 7'9" figure of yellow carpet, sculpted as a signed-distance field (round cones
            and ellipsoids blended together), polygonised with marching cubes, decimated, UV-unwrapped (xatlas),
            and painted by baking a procedural carpet texture (fibres, tufts, matting, grime in the creases from
            ambient occlusion, damp stains rising from the feet). Skinned to a 17-bone skeleton.
  Socket    a normal brass lamp socket on top of its neck, with its switch key (Key). The bulb is a normal,
            household-sized bulb: tiny on a 7'9" body.
  Screw     the bulb's brass screw base, with a real helical thread
  Glass     an A19 bulb envelope
  Stem      the glass stem and the lead wires (Wires)
  Filament  two coiled filaments, angled like brows: its eyes
  LCap/RCap brass fittings at the shoulders. It has no arms: its arms ARE pull-chain strings, which hang from
            these fittings and coil like tentacles (the game draws and simulates the chains)
  Knob      the brass pull knob at the end of each arm-string
The game loads the asset, keeps the bones' rest positions, and animates by setting Bone.Transform each frame.
"""
from __future__ import annotations

import io
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "build")
sys.path.insert(0, HERE)
from glb import write_glb  # noqa: E402

S = 1.17  # overall scale: bulb top about 7.45 studs (7'9" next to a 5.5-stud Roblox character)
rng = np.random.default_rng(1107)


# ----------------------------------------------------------------------------------------------- SDF toolkit
def length(v):
    return np.sqrt(np.einsum("...i,...i->...", v, v))


def sd_sphere(p, c, r):
    return length(p - np.asarray(c, float)) - r


def sd_ellipsoid(p, c, r):
    q = (p - np.asarray(c, float)) / np.asarray(r, float)
    k0 = length(q)
    k1 = length(q / np.asarray(r, float))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def sd_round_cone(p, a, b, r1, r2):
    """Inigo Quilez's exact round cone: spheres of radius r1 at a and r2 at b, joined by a tangent cone."""
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    ba = b - a
    l2 = ba @ ba
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    q = pa * l2 - np.outer(y, ba) if pa.ndim == 2 else pa * l2 - y[..., None] * ba
    x2 = np.einsum("...i,...i->...", q, q)
    y2 = y * y * l2
    z2 = z * z * l2
    k = np.sign(rr) * rr * rr * x2
    d3 = (np.sqrt(np.maximum(x2 * a2 * il2, 0)) + y * rr) * il2 - r1
    d1 = np.sqrt(x2 + z2) * il2 - r2
    d2 = np.sqrt(x2 + y2) * il2 - r1
    out = np.where(np.sign(z) * a2 * z2 > k, d1, np.where(np.sign(y) * a2 * y2 < k, d2, d3))
    return out


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


# ----------------------------------------------------------------------------------------------- the skeleton
def shoulder_point(s):
    """Where an arm-string comes out: the end of the shoulder, pointing down and a little out."""
    return np.array([s * 0.62, 5.18, 0.09])


def leg_points(s):
    return np.array([s * 0.29, 3.62, 0.02]), np.array([s * 0.31, 1.93, -0.02]), np.array([s * 0.32, 0.30, 0.05])


BONES = [("Root", None, (0, 0, 0)), ("Pelvis", "Root", (0, 3.62, 0.02)), ("Spine", "Pelvis", (0, 4.02, 0.06)),
         ("Chest", "Spine", (0, 4.70, 0.05)), ("Neck", "Chest", (0, 5.46, 0.07)), ("Head", "Neck", (0, 6.0, 0.0))]
for side, s in (("L", -1), ("R", 1)):
    hip, knee, ank = leg_points(s)
    BONES += [(side + "Hip", "Pelvis", tuple(hip)), (side + "Knee", side + "Hip", tuple(knee)),
              (side + "Ankle", side + "Knee", tuple(ank))]
BONE_INDEX = {b[0]: i for i, b in enumerate(BONES)}


# ----------------------------------------------------------------------------------------------- the body
def primitives():
    """(bone, distance function) pairs; the body is their smooth union."""
    P = []

    def add(bone, f):
        P.append((bone, f))
    # pelvis and a sunken, narrow waist
    add("Pelvis", lambda p: sd_ellipsoid(p, (0, 3.70, 0.03), (0.44, 0.27, 0.29)))
    add("Spine", lambda p: sd_round_cone(p, (0, 3.86, 0.07), (0, 4.62, 0.08), 0.24, 0.25))
    # ribcage, hunched: the back bulges and the chest is narrow and deep
    add("Chest", lambda p: sd_ellipsoid(p, (0, 5.0, 0.05), (0.38, 0.64, 0.27)))
    add("Chest", lambda p: sd_ellipsoid(p, (0, 5.27, 0.19), (0.34, 0.36, 0.24)))  # the hunch
    # collarbones running out to bony shoulder knobs, which end in the fittings the arm-strings hang from
    for s in (-1, 1):
        add("Chest", lambda p, s=s: sd_round_cone(p, (s * 0.05, 5.50, 0.02), (s * 0.48, 5.40, 0.08), 0.06, 0.075))
        add("Chest", lambda p, s=s: sd_round_cone(p, (s * 0.47, 5.40, 0.08), shoulder_point(s) + np.array([0, 0.03, 0]),
                                                  0.11, 0.07))
        add("Chest", lambda p, s=s: sd_ellipsoid(p, (s * 0.24, 5.22, 0.30), (0.17, 0.25, 0.08)))  # shoulder blades
    # a thin, too-long neck, narrowing to fit a normal lamp socket
    add("Neck", lambda p: sd_round_cone(p, (0, 5.40, 0.10), (0, 6.0, 0.0), 0.15, 0.058))
    for side, s in (("L", -1), ("R", 1)):
        hip, knee, ank = leg_points(s)
        add(side + "Hip", lambda p, hip=hip, knee=knee: sd_round_cone(p, hip, knee, 0.19, 0.115))
        add(side + "Knee", lambda p, knee=knee: sd_sphere(p, knee + np.array([0, 0.02, -0.045]), 0.125))  # kneecap
        add(side + "Knee", lambda p, knee=knee, ank=ank: sd_round_cone(p, knee, ank, 0.108, 0.064))
        add(side + "Knee", lambda p, s=s: sd_ellipsoid(p, (s * 0.31, 1.42, 0.065), (0.105, 0.34, 0.115)))  # calf
        toe = np.array([s * 0.34, 0.06, -0.74])
        add(side + "Ankle", lambda p, ank=ank, toe=toe: sd_round_cone(p, ank, toe, 0.082, 0.048))  # long, thin foot
        add(side + "Ankle", lambda p, s=s: sd_sphere(p, (s * 0.32, 0.10, 0.15), 0.098))  # heel
    return P


def body_sdf(p, prims, k=0.055, return_parts=False):
    parts = [f(p) for _, f in prims]
    d = parts[0]
    for q in parts[1:]:
        d = smin(d, q, k)
    # ribs: faint ridges across the sides and back of the ribcage
    rib_zone = np.clip(1 - np.abs(p[:, 1] - 5.0) / 0.42, 0, 1) * np.clip((np.abs(p[:, 0]) - 0.12) / 0.2, 0, 1)
    d = d - 0.018 * rib_zone * np.maximum(0, np.sin((p[:, 1] - 4.6) * math.pi / 0.15)) ** 2
    # vertebrae down the back
    spine_zone = np.clip(1 - np.abs(p[:, 0]) / 0.07, 0, 1) * (p[:, 2] > 0.1) * np.clip((p[:, 1] - 4.0) / 0.3, 0, 1)
    d = d - 0.022 * spine_zone * np.maximum(0, np.sin((p[:, 1] - 4.0) * math.pi / 0.13)) ** 4
    d = np.maximum(d, -p[:, 1] + 0.0)  # flat soles
    if return_parts:
        return d, parts
    return d


def sdf_normals(p, prims, h=0.004):
    e = np.eye(3) * h
    g = np.stack([body_sdf(p + e[i], prims) - body_sdf(p - e[i], prims) for i in range(3)], 1)
    return g / np.maximum(length(g)[:, None], 1e-9)


def build_body():
    from skimage.measure import marching_cubes
    import fast_simplification
    prims = primitives()
    h = 0.02
    xs = np.arange(-0.95, 0.95 + h, h)
    ys = np.arange(-0.04, 6.08 + h, h)
    zs = np.arange(-0.95, 0.55 + h, h)
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    pts = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1)
    vol = np.empty(len(pts))
    for i in range(0, len(pts), 600000):
        vol[i:i + 600000] = body_sdf(pts[i:i + 600000], prims)
    vol = vol.reshape(X.shape)
    verts, faces, _, _ = marching_cubes(vol, 0.0, spacing=(h, h, h))
    verts += np.array([xs[0], ys[0], zs[0]])
    print(f"body: marching cubes {len(verts)} verts {len(faces)} tris")
    v2, f2 = fast_simplification.simplify(verts.astype(np.float32), faces.astype(np.int64), target_count=13000)
    print(f"body: decimated to {len(v2)} verts {len(f2)} tris")
    v2 = v2.astype(float)
    # pull the decimated vertices back onto the surface (a couple of Newton steps on the SDF)
    for _ in range(2):
        n = sdf_normals(v2, prims)
        v2 = v2 - n * body_sdf(v2, prims)[:, None]
    nrm = sdf_normals(v2, prims)
    return v2, f2.astype(np.int64), nrm, prims


def skin_weights(v, prims, sigma=0.045):
    _, parts = body_sdf(v, prims, return_parts=True)
    D = np.stack(parts, 1)  # (n, prims)
    dmin = D.min(1, keepdims=True)
    w_p = np.exp(-(D - dmin) / sigma)
    W = np.zeros((len(v), len(BONES)))
    for j, (bone, _) in enumerate(prims):
        W[:, BONE_INDEX[bone]] += w_p[:, j]
    idx = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, idx, 1)
    w[w < 0.02 * w[:, :1]] = 0
    w /= w.sum(1, keepdims=True)
    return idx.astype(np.uint16), w.astype(np.float32)


# ----------------------------------------------------------------------------------------------- the carpet
def hash3(ix, iy, iz, seed):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF) / float(0xFFFFFF)


def vnoise(p, scale, seed=0):
    q = p / scale
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * hash3(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out


def fbm(p, scale, octaves=4, seed=0):
    total, amp, norm = 0, 1.0, 0
    for o in range(octaves):
        total = total + amp * vnoise(p, scale / 2 ** o, seed + o * 17)
        norm += amp
        amp *= 0.5
    return total / norm


def carpet_color(p, n, prims):
    base = np.array([186, 160, 84]) / 255.0
    # fibres: very fine, high-contrast speckle; tufts and matting at larger scales
    fib = vnoise(p, 0.012, 1) * 0.6 + vnoise(p, 0.006, 2) * 0.4
    tuft = fbm(p, 0.07, 3, 5)
    mat = fbm(p, 0.45, 3, 9)
    c = base[None, :] * (0.78 + 0.36 * fib[:, None]) * (0.9 + 0.2 * tuft[:, None])
    # mottled: some patches greener/browner (old carpet)
    c = c * (1 + np.stack([0.06, 0.0, -0.12]) * (mat[:, None] - 0.5) * 2)
    # creases: ambient occlusion from the distance field
    ao = np.ones(len(p))
    for hh, wgt in ((0.03, 0.9), (0.08, 0.6), (0.18, 0.35)):
        ao -= wgt * np.clip(hh - body_sdf(p + n * hh, prims), 0, None) / hh * 0.45
    ao = np.clip(ao, 0.35, 1)
    c = c * ao[:, None] ** 1.3
    # damp: wicked up from the feet, darker and browner, with a ragged tide line
    tide = 1.0 + 0.35 * (fbm(p, 0.3, 3, 21) - 0.5)
    damp = np.clip((tide - p[:, 1]) / 0.6, 0, 1)
    c = c * (1 - 0.45 * damp[:, None]) * (1 - np.array([0, 0.08, 0.2]) * damp[:, None])
    # stains: a few dark blotches
    st = fbm(p, 0.22, 5, 33) + 0.25 * (fbm(p, 0.05, 3, 44) - 0.5)
    blot = np.clip((st - 0.64) / 0.14, 0, 1)
    c = c * (1 - 0.22 * blot[:, None])
    # wear: the bony points are rubbed lighter
    return np.clip(c, 0, 1)


def bake_texture(uv, faces, pos, nrm, prims, size=1024):
    """Rasterise every triangle into UV space and colour each texel from its 3D position."""
    img = np.zeros((size, size, 3))
    filled = np.zeros((size, size), bool)
    P_list, N_list, ij_list = [], [], []
    for tri in faces:
        t = uv[tri] * (size - 1)
        mn = np.floor(t.min(0)).astype(int)
        mx = np.ceil(t.max(0)).astype(int)
        xs, ys = np.meshgrid(np.arange(mn[0], mx[0] + 1), np.arange(mn[1], mx[1] + 1))
        q = np.stack([xs.ravel() + 0.0, ys.ravel() + 0.0], 1)
        a, b, c = t
        v0, v1 = b - a, c - a
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-12:
            continue
        v2 = q - a
        l1 = (v2[:, 0] * v1[1] - v1[0] * v2[:, 1]) / den
        l2 = (v0[0] * v2[:, 1] - v2[:, 0] * v0[1]) / den
        l0 = 1 - l1 - l2
        m = (l0 >= -0.02) & (l1 >= -0.02) & (l2 >= -0.02)
        if not m.any():
            continue
        L = np.stack([l0[m], l1[m], l2[m]], 1)
        P_list.append(L @ pos[tri])
        N_list.append(L @ nrm[tri])
        ij_list.append(q[m].astype(int))
    P = np.concatenate(P_list)
    N = np.concatenate(N_list)
    N /= np.maximum(length(N)[:, None], 1e-9)
    IJ = np.clip(np.concatenate(ij_list), 0, size - 1)
    col = np.zeros((len(P), 3))
    for i in range(0, len(P), 250000):
        col[i:i + 250000] = carpet_color(P[i:i + 250000], N[i:i + 250000], prims)
    img[IJ[:, 1], IJ[:, 0]] = col
    filled[IJ[:, 1], IJ[:, 0]] = True
    # bleed the charts outwards so mip-mapping never pulls in black
    for _ in range(12):
        acc = np.zeros_like(img)
        cnt = np.zeros((size, size))
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            sh = np.roll(np.roll(img, dy, 0), dx, 1)
            fs = np.roll(np.roll(filled, dy, 0), dx, 1)
            acc += sh * fs[..., None]
            cnt += fs
        grow = (~filled) & (cnt > 0)
        img[grow] = acc[grow] / cnt[grow][:, None]
        filled |= grow
    img[~filled] = np.array([150, 128, 70]) / 255.0
    # glTF UVs have v going down the image
    return Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8))


# ----------------------------------------------------------------------------------------------- the lamp parts
def lathe(profile, segs=48, radius_fn=None, y0=0.0):
    """Surface of revolution round the y axis. profile: [(r, y)] from bottom to top."""
    prof = np.asarray(profile, float)
    rings = len(prof)
    th = np.linspace(0, 2 * math.pi, segs, endpoint=False)
    V, N = [], []
    for i, (r, y) in enumerate(prof):
        for t in th:
            rr = radius_fn(r, y, t) if radius_fn else r
            V.append((rr * math.cos(t), y + y0, rr * math.sin(t)))
    V = np.array(V)
    F = []
    for i in range(rings - 1):
        for j in range(segs):
            a = i * segs + j
            b = i * segs + (j + 1) % segs
            c = (i + 1) * segs + j
            d = (i + 1) * segs + (j + 1) % segs
            F += [(a, c, b), (b, c, d)]
    F = np.array(F)
    return V, F


def vertex_normals(V, F):
    n = np.zeros_like(V)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for k in range(3):
        np.add.at(n, F[:, k], fn)
    return n / np.maximum(length(n)[:, None], 1e-9)


def tube(path, radius, segs=8):
    """A tube along a polyline (for wires and filament coils)."""
    path = np.asarray(path, float)
    V, F = [], []
    up = np.array([0.0, 1.0, 0.0])
    for i, p in enumerate(path):
        t = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        t /= np.linalg.norm(t) + 1e-12
        a = np.cross(t, up)
        if np.linalg.norm(a) < 1e-3:
            a = np.cross(t, np.array([1.0, 0, 0]))
        a /= np.linalg.norm(a)
        b = np.cross(t, a)
        for j in range(segs):
            th = 2 * math.pi * j / segs
            V.append(p + radius * (math.cos(th) * a + math.sin(th) * b))
    for i in range(len(path) - 1):
        for j in range(segs):
            a0 = i * segs + j
            b0 = i * segs + (j + 1) % segs
            F += [(a0, b0, a0 + segs), (b0, b0 + segs, a0 + segs)]
    return np.array(V), np.array(F)


def merge(*meshes):
    V, F, off = [], [], 0
    for v, f in meshes:
        V.append(v)
        F.append(f + off)
        off += len(v)
    return np.concatenate(V), np.concatenate(F)


LAMP = 0.17 * 0.94 / S  # the lamp parts are modelled at bulb scale and shrunk: glass 0.21 studs across (60 mm)


def lamp_parts():
    hy = 0.0  # modelled with the socket's foot at 0, then shrunk by LAMP and set on the head bone
    parts = {}
    # the socket: a tall brass shell with ribs and a lip, like any lamp's
    prof = [(0.30, hy - 0.04), (0.33, hy), (0.36, hy + 0.06), (0.36, hy + 0.20), (0.38, hy + 0.22), (0.38, hy + 0.26),
            (0.36, hy + 0.28), (0.36, hy + 0.60), (0.38, hy + 0.62), (0.38, hy + 0.66), (0.36, hy + 0.68),
            (0.365, hy + 0.90), (0.385, hy + 0.92), (0.385, hy + 0.98), (0.33, hy + 0.99)]
    parts["Socket"] = lathe(prof, 48)
    # the switch key sticking out of its right side
    stem = lathe([(0.03, 0), (0.03, 0.10)], 12)
    wing = lathe([(0.0, 0.10), (0.05, 0.10), (0.075, 0.13), (0.075, 0.17), (0.05, 0.19), (0.0, 0.19)], 16)
    kv, kf = merge(stem, wing)
    kv = kv * np.array([1, 1, 0.45])  # flatten the knob into a key
    kv = kv[:, [1, 0, 2]] * np.array([1, 1, 1])  # lay it along +x
    kv = kv * 1.6
    kv += np.array([0.34, hy + 0.45, 0])
    parts["Key"] = (kv, kf)
    # the screw base: a true helical thread
    def thread(r, y, t):
        if y < hy + 0.98 or y > hy + 1.30:
            return r
        return r + 0.02 * math.sin(2 * math.pi * ((y - hy) / 0.075) - t)
    sprof = [(0.25, hy + 0.96)] + [(0.255, hy + 0.96 + k * 0.0125) for k in range(1, 28)] + [(0.262, hy + 1.32),
                                                                                             (0.25, hy + 1.34)]
    parts["Screw"] = lathe(sprof, 48, thread)
    # the glass: an A19 envelope, a globe on a gently flaring neck with a smooth fillet between them
    g0 = hy + 1.32
    gp = []
    R, yc = 0.66, g0 + 0.86
    for k in range(64):
        y = g0 + k * (yc + R - g0) / 63
        rs = math.sqrt(max(R * R - (y - yc) ** 2, 0))
        cone = 0.245 + 0.20 * max(0.0, y - g0 - 0.10)
        kk = 0.12
        hh = min(max(0.5 + 0.5 * (rs - cone) / kk, 0), 1)
        r = (rs * hh + cone * (1 - hh) + kk * hh * (1 - hh)) if y < yc else rs  # smooth max
        gp.append((r, y))
    gp[-1] = (0.0, gp[-1][1])
    parts["Glass"] = lathe(gp, 48)
    # inside: the glass stem with its pinch, and the lead wires
    st = lathe([(0.20, g0 + 0.02), (0.10, g0 + 0.10), (0.05, g0 + 0.20), (0.045, g0 + 0.52), (0.075, g0 + 0.58),
                (0.06, g0 + 0.63), (0.0, g0 + 0.64)], 20)
    parts["Stem"] = st
    eye_y = g0 + 0.88
    ez = -0.12
    wires = []
    for s in (-1, 1):
        outer = np.array([s * 0.33, eye_y + 0.07, ez])
        wires.append(tube([(s * 0.03, g0 + 0.5, 0.0), (s * 0.15, g0 + 0.66, ez * 0.5), outer], 0.012, 6))
        inner = np.array([s * 0.09, eye_y - 0.03, ez])
        wires.append(tube([(0.0, g0 + 0.62, 0.0), (s * 0.04, g0 + 0.72, ez * 0.6), inner], 0.011, 6))
    parts["Wires"] = merge(*wires)
    # the filament coils: two of them, angled down to the middle like a frown. Its eyes.
    coils = []
    for s in (-1, 1):
        a = np.array([s * 0.33, eye_y + 0.07, ez])
        b = np.array([s * 0.09, eye_y - 0.03, ez])
        axis = b - a
        L = np.linalg.norm(axis)
        axis /= L
        perp1 = np.cross(axis, np.array([0, 0, 1.0]))
        perp1 /= np.linalg.norm(perp1)
        perp2 = np.cross(axis, perp1)
        path = []
        turns, n = 9, 220
        for k in range(n):
            f = k / (n - 1)
            th = 2 * math.pi * turns * f
            path.append(a + axis * L * f + 0.032 * (math.cos(th) * perp1 + math.sin(th) * perp2))
        coils.append(tube(path, 0.016, 6))
    parts["Filament"] = merge(*coils)
    # every lamp part so far is at bulb scale: shrink to a real bulb and sit it on the head bone
    head = np.array([0, 6.0, 0.0])
    for k in list(parts):
        v, f = parts[k]
        parts[k] = (v * LAMP + head, f)
    # shoulder fittings: the brass collars the arm-strings come out of
    cap = [(0.0, 0.07), (0.07, 0.065), (0.095, 0.04), (0.1, 0.0), (0.1, -0.05), (0.085, -0.065), (0.085, -0.11),
           (0.06, -0.14), (0.035, -0.16), (0.0, -0.165)]
    for side, s in (("L", -1), ("R", 1)):
        v, f = lathe(cap, 24)
        a = s * math.radians(25)  # tipped out a little
        rot = np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]])
        v = (rot @ v.T).T + shoulder_point(s)
        parts[side + "Cap"] = (v, f)
    # the pull knob at the end of each arm-string (centred on the origin; the game places them)
    kp = [(0.0, 0.17), (0.022, 0.165), (0.022, 0.14), (0.035, 0.12), (0.055, 0.06), (0.062, 0.0), (0.058, -0.06),
          (0.045, -0.12), (0.025, -0.155), (0.0, -0.165)]
    kv, kf = lathe(kp, 24)
    parts["Knob"] = (kv * 1.5, kf)
    return parts


# ----------------------------------------------------------------------------------------------- main
def main():
    import xatlas
    os.makedirs(OUT, exist_ok=True)
    v, f, n, prims = build_body()
    joints, weights = skin_weights(v, prims)
    vmap, f_uv, uv = xatlas.parametrize(v.astype(np.float32), f.astype(np.uint32))
    v_u, n_u, j_u, w_u = v[vmap], n[vmap], joints[vmap], weights[vmap]
    print(f"body: unwrapped, {len(v_u)} verts")
    tex = bake_texture(uv, f_uv, v_u, n_u, prims)
    tex.save(os.path.join(OUT, "pacer_skin.png"))
    buf = io.BytesIO()
    tex.save(buf, "PNG")
    meshes = [{"name": "Body", "pos": v_u * S, "nrm": n_u, "uv": uv, "idx": f_uv, "color": (1, 1, 1, 1),
               "png": buf.getvalue(), "joints": j_u, "weights": w_u, "rough": 1.0}]
    colors = {"Socket": (0.72, 0.56, 0.30, 1), "Key": (0.62, 0.48, 0.26, 1), "Screw": (0.78, 0.62, 0.34, 1),
              "Glass": (1.0, 0.97, 0.90, 0.35), "Stem": (0.95, 0.95, 0.92, 0.5), "Wires": (0.35, 0.33, 0.3, 1),
              "Filament": (1.0, 0.78, 0.45, 1), "LCap": (0.72, 0.56, 0.30, 1), "RCap": (0.72, 0.56, 0.30, 1),
              "Knob": (0.74, 0.58, 0.31, 1)}
    for name, (pv, pf) in lamp_parts().items():
        nv = vertex_normals(pv, pf)
        m = {"name": name, "pos": pv * S, "nrm": nv, "uv": None, "idx": pf, "color": colors[name],
             "metal": 0.8 if name in ("Socket", "Key", "Screw", "LCap", "RCap", "Knob") else 0.0, "rough": 0.35}
        if name == "Filament":
            m["emissive"] = (1.0, 0.6, 0.25)
        meshes.append(m)
    bones = [{"name": b[0], "parent": (BONE_INDEX[b[1]] if b[1] else -1), "head": np.array(b[2]) * S} for b in BONES]
    path = os.path.join(OUT, "pacer.glb")
    write_glb(path, meshes, bones)
    tris = sum(len(m["idx"]) for m in meshes)
    print(f"wrote {path}: {len(meshes)} meshes, {tris} triangles, {len(bones)} bones, "
          f"{os.path.getsize(path) // 1024} KB")
    # what the game needs to know about the model: where the (unweighted, so not imported) head sits on the neck,
    # and where the arm-strings come out of the shoulder fittings, both in the Chest/Neck bones' frames
    bpos = {b[0]: np.array(b[2]) for b in BONES}
    lines = ["-- Generated by tools/pacer_model.py: measurements of the Pacer model the animation needs (studs, the",
             "-- model's own frame: y up, it faces -z, its left is -x).", "return {", f"\tScale = {S},"]
    hn = (bpos["Head"] - bpos["Neck"]) * S
    lines.append(f"\tHeadFromNeck = Vector3.new({hn[0]:.4f}, {hn[1]:.4f}, {hn[2]:.4f}),")
    for side, sg in (("L", -1), ("R", 1)):
        a = sg * math.radians(25)
        tip = shoulder_point(sg) + np.array([0.165 * math.sin(a), -0.165 * math.cos(a), 0])  # the cap's bottom
        rel = (tip - bpos["Chest"]) * S
        lines.append(f"\t{side}StringFromChest = Vector3.new({rel[0]:.4f}, {rel[1]:.4f}, {rel[2]:.4f}),")
    lines.append("}")
    open(os.path.join(ROOT, "src", "ReplicatedStorage", "PacerModelData.luau"), "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
