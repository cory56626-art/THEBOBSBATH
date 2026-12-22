"""A small glTF 2.0 (.glb) writer: skinned meshes that share one skeleton, with PBR textures."""
from __future__ import annotations

import json
import struct

import numpy as np


def write_glb(path, meshes, materials, bones):
    """meshes:    [{name, pos (n, 3), nrm (n, 3), uv (n, 2), idx (m, 3), joints (n, 4), weights (n, 4), material (index)}]
       materials: [{name, base, normal, rough (PNG bytes or None), roughness, metallic}]
       bones:     [{name, parent (index or -1), head (3,) in model space}]; at rest no bone is turned"""
    blob, views, accs = bytearray(), [], []

    def view(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        v = {"buffer": 0, "byteOffset": len(blob), "byteLength": len(data)}
        blob.extend(data)
        if target:
            v["target"] = target
        views.append(v)
        return len(views) - 1

    def acc(arr, ctype, kind, target=None, bounds=False):
        arr = np.ascontiguousarray(arr)
        a = {"bufferView": view(arr.tobytes(), target), "componentType": ctype, "count": int(arr.shape[0]), "type": kind}
        if bounds:
            a["min"], a["max"] = [float(x) for x in arr.min(0)], [float(x) for x in arr.max(0)]
        accs.append(a)
        return len(accs) - 1

    nodes = []
    for b in bones:
        up = np.array(bones[b["parent"]]["head"], float) if b["parent"] >= 0 else np.zeros(3)
        nodes.append({"name": b["name"], "translation": [float(x) for x in np.array(b["head"], float) - up]})
    for i in range(len(bones)):
        kids = [j for j, c in enumerate(bones) if c["parent"] == i]
        if kids:
            nodes[i]["children"] = kids
    ibm = np.tile(np.eye(4), (len(bones), 1, 1))
    ibm[:, :3, 3] = -np.array([b["head"] for b in bones], float)
    roots = [i for i, b in enumerate(bones) if b["parent"] < 0]
    skins = [{"joints": list(range(len(bones))), "skeleton": roots[0],
              "inverseBindMatrices": acc(ibm.transpose(0, 2, 1).reshape(-1, 16).astype(np.float32), 5126, "MAT4")}]

    images, textures, mats = [], [], []

    def texture(png):
        images.append({"bufferView": view(png), "mimeType": "image/png"})
        textures.append({"source": len(images) - 1, "sampler": 0})
        return {"index": len(textures) - 1}

    for m in materials:
        pbr = {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": m.get("metallic", 0.0), "roughnessFactor": m.get("roughness", 1.0)}
        mat = {"name": m["name"], "pbrMetallicRoughness": pbr}
        if m.get("base"):
            pbr["baseColorTexture"] = texture(m["base"])
        if m.get("rough"):
            pbr["metallicRoughnessTexture"] = texture(m["rough"])
            pbr["metallicFactor"] = 1.0
        if m.get("normal"):
            mat["normalTexture"] = texture(m["normal"])
        if m.get("glow"):
            mat["emissiveTexture"] = texture(m["glow"])
            mat["emissiveFactor"] = [1, 1, 1]
        mats.append(mat)

    gm = []
    for m in meshes:
        w = m["weights"].astype(np.float32)
        attrs = {
            "POSITION": acc(m["pos"].astype(np.float32), 5126, "VEC3", 34962, True),
            "NORMAL": acc(m["nrm"].astype(np.float32), 5126, "VEC3", 34962),
            "TEXCOORD_0": acc(m["uv"].astype(np.float32), 5126, "VEC2", 34962),
            "JOINTS_0": acc(m["joints"].astype(np.uint16), 5123, "VEC4", 34962),
            "WEIGHTS_0": acc(w / w.sum(1, keepdims=True), 5126, "VEC4", 34962),
        }
        gm.append({"name": m["name"], "primitives": [{"attributes": attrs, "material": m["material"],
                                                       "indices": acc(m["idx"].astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)}]})
        nodes.append({"name": m["name"], "mesh": len(gm) - 1, "skin": 0})
    scene = roots + list(range(len(bones), len(nodes)))
    gltf = {"asset": {"version": "2.0", "generator": "dragon_model.py"}, "scene": 0, "scenes": [{"nodes": scene}], "nodes": nodes,
            "meshes": gm, "materials": mats, "skins": skins, "accessors": accs, "bufferViews": views,
            "images": images, "textures": textures, "samplers": [{"wrapS": 10497, "wrapT": 10497, "magFilter": 9729, "minFilter": 9987}]}
    if not images:
        for k in ("images", "textures", "samplers"):
            del gltf[k]
    while len(blob) % 4:
        blob.append(0)
    gltf["buffers"] = [{"byteLength": len(blob)}]
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
