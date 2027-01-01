# the finished body (make.py) as one file Roblox takes: three skins, one for each picture, on one skeleton, in studs (3 to a metre).  python fbx.py STILL.npz OUT.fbx
import sys, os, numpy as np, bpy; from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import bones as Bn
z = np.load(sys.argv[1]); names = sorted({k.split('/')[0] for k in z.files}); M = 3.; SKIN = ('Skin_Face', 'Skin_Dress', 'Skin_Flesh')          # never the name of a bone: Studio has crashed when they were
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.preferences.addon_enable(module='io_scene_fbx'); sc = bpy.context.scene
arm = bpy.data.armatures.new('Skeleton'); ao = bpy.data.objects.new('Still', arm); sc.collection.objects.link(ao); bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
root = arm.edit_bones.new('Root'); root.head = (0, 0, 0); root.tail = (0, 0, .2 * M); made = []
for i, b in enumerate(Bn.B):
    e = arm.edit_bones.new(b['n']); e.head = Vector(map(float, b['a'] * M)); d = b['b'] - b['a']; l = np.linalg.norm(d); e.tail = Vector(map(float, (b['a'] + d / l * max(l, .03)) * M)); e.parent = made[Bn.PARENT[i]] if Bn.PARENT[i] >= 0 else root; made.append(e)
bpy.ops.object.mode_set(mode='OBJECT')
for pic, skin in enumerate(SKIN):
    V, F, N, UV, K, KW = [], [], [], [], [], []; at = 0
    for n in names:
        if int(z[n + '/pic']) != pic: continue
        v = z[n + '/v']; V.append(v); F.append(z[n + '/f'] + at); N.append(z[n + '/n']); UV.append(z[n + '/uv'].reshape(-1, 2)); K.append(z[n + '/k']); KW.append(z[n + '/kw']); at += len(v)
    V, F, N, UV, K, KW = (np.concatenate(q) for q in (V, F, N, UV, K, KW)); print(skin, len(F), 'triangles', len(V), 'points'); assert len(F) < 20000
    if np.einsum('ij,ij->i', N[F[:, 0]], np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])).sum() < 0: F = F[:, ::-1]; UV = UV.reshape(-1, 3, 2)[:, ::-1].reshape(-1, 2)
    me = bpy.data.meshes.new(skin); me.from_pydata((V * M).tolist(), [], F.tolist()); me.polygons.foreach_set('use_smooth', np.ones(len(F), bool)); uv = me.uv_layers.new(name='UVMap'); uv.data.foreach_set('uv', UV.ravel()); me.normals_split_custom_set_from_vertices(N.tolist())
    mat = bpy.data.materials.new(skin); me.materials.append(mat); ob = bpy.data.objects.new(skin, me); sc.collection.objects.link(ob); ob.parent = ao; m = ob.modifiers.new('Skeleton', 'ARMATURE'); m.object = ao
    for b in range(Bn.NB):
        hit = (K == b) & (KW > 0)
        if hit.any():
            g = ob.vertex_groups.new(name=Bn.NAMES[b])
            for i, j in zip(*np.nonzero(hit)): g.add([int(i)], float(KW[i, j]), 'REPLACE')
bpy.ops.export_scene.fbx(filepath=os.path.abspath(sys.argv[2]), object_types={'ARMATURE', 'MESH'}, add_leaf_bones=False, bake_anim=False, apply_scale_options='FBX_SCALE_UNITS', mesh_smooth_type='OFF', use_mesh_modifiers=False); print(round(os.path.getsize(sys.argv[2]) / 1e6, 2), 'MB')
