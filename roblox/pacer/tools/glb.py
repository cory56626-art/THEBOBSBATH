"""Minimal glTF 2.0 (.glb) writer: meshes with optional skinning and an optional embedded PNG texture."""
import io, json, struct
import numpy as np

def write_glb(path, meshes, bones=None):
    """meshes: [{name, pos (n,3), nrm (n,3), uv (n,2)|None, idx (m,3), color (r,g,b,a), png bytes|None,
                 joints (n,4)|None, weights (n,4)|None, emissive (r,g,b)|None}]
       bones: [{name, parent (index or -1), head (3,) world position}] (rest pose: no rotation)"""
    blob = bytearray(); views = []; accs = []
    def add_view(data, target=None):
        while len(blob) % 4: blob.append(0)
        off = len(blob); blob.extend(data)
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target: v["target"] = target
        views.append(v); return len(views) - 1
    def add_acc(arr, ctype, typ, target=None, minmax=False, normalized=False):
        arr = np.ascontiguousarray(arr)
        vi = add_view(arr.tobytes(), target)
        a = {"bufferView": vi, "componentType": ctype, "count": int(arr.shape[0]), "type": typ}
        if minmax:
            a["min"] = [float(x) for x in arr.min(0)]; a["max"] = [float(x) for x in arr.max(0)]
        if normalized: a["normalized"] = True
        accs.append(a); return len(accs) - 1
    nodes, gmeshes, mats, texs, imgs, samplers, skins = [], [], [], [], [], [], []
    scene_nodes = []
    joint_nodes = []
    if bones:
        for i, b in enumerate(bones):
            head = np.array(b["head"], float)
            ph = np.array(bones[b["parent"]]["head"], float) if b["parent"] >= 0 else np.zeros(3)
            nodes.append({"name": b["name"], "translation": [float(x) for x in head - ph]})
            joint_nodes.append(len(nodes) - 1)
        for i, b in enumerate(bones):
            kids = [joint_nodes[j] for j, c in enumerate(bones) if c["parent"] == i]
            if kids: nodes[joint_nodes[i]]["children"] = kids
        roots = [joint_nodes[i] for i, b in enumerate(bones) if b["parent"] < 0]
        ibm = np.zeros((len(bones), 16), np.float32)
        for i, b in enumerate(bones):
            m = np.eye(4); m[:3, 3] = -np.array(b["head"], float)
            ibm[i] = m.T.reshape(-1)  # column-major
        ibm_acc = add_acc(ibm, 5126, "MAT4")
        skins.append({"joints": joint_nodes, "inverseBindMatrices": ibm_acc, "skeleton": roots[0]})
    for m in meshes:
        attrs = {"POSITION": add_acc(m["pos"].astype(np.float32), 5126, "VEC3", 34962, True),
                 "NORMAL": add_acc(m["nrm"].astype(np.float32), 5126, "VEC3", 34962)}
        if m.get("uv") is not None:
            attrs["TEXCOORD_0"] = add_acc(m["uv"].astype(np.float32), 5126, "VEC2", 34962)
        if m.get("joints") is not None:
            attrs["JOINTS_0"] = add_acc(m["joints"].astype(np.uint16), 5123, "VEC4", 34962)
            w = m["weights"].astype(np.float32); w /= w.sum(1, keepdims=True)
            attrs["WEIGHTS_0"] = add_acc(w, 5126, "VEC4", 34962)
        ind = add_acc(m["idx"].astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)
        mat = {"name": m["name"] + "Mat", "pbrMetallicRoughness": {"baseColorFactor": list(m.get("color", (1, 1, 1, 1))),
               "metallicFactor": m.get("metal", 0.0), "roughnessFactor": m.get("rough", 0.9)}}
        if m.get("color", (1, 1, 1, 1))[3] < 1: mat["alphaMode"] = "BLEND"
        if m.get("emissive"): mat["emissiveFactor"] = list(m["emissive"])
        if m.get("png"):
            vi = add_view(m["png"]); imgs.append({"bufferView": vi, "mimeType": "image/png"})
            if not samplers: samplers.append({"wrapS": 10497, "wrapT": 10497})
            texs.append({"source": len(imgs) - 1, "sampler": 0})
            mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": len(texs) - 1}
        mats.append(mat)
        gmeshes.append({"name": m["name"], "primitives": [{"attributes": attrs, "indices": ind, "material": len(mats) - 1}]})
        node = {"name": m["name"], "mesh": len(gmeshes) - 1}
        if m.get("joints") is not None: node["skin"] = 0
        nodes.append(node); scene_nodes.append(len(nodes) - 1)
    if bones:
        scene_nodes = [joint_nodes[i] for i, b in enumerate(bones) if b["parent"] < 0] + scene_nodes
    gltf = {"asset": {"version": "2.0", "generator": "pacer"}, "scene": 0, "scenes": [{"nodes": scene_nodes}],
            "nodes": nodes, "meshes": gmeshes, "materials": mats, "accessors": accs, "bufferViews": views,
            "buffers": [{"byteLength": len(blob)}]}
    if skins: gltf["skins"] = skins
    if imgs: gltf.update(images=imgs, textures=texs, samplers=samplers)
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4: js += b" "
    while len(blob) % 4: blob.append(0)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    open(path, "wb").write(out)
