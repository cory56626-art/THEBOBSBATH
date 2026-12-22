"""Renders meshes (studs, Roblox axes) with Blender. look.py <npz> <out prefix> <views> [w h threads samples]
npz keys: <name>v, <name>f [, <name>n normals, <name>c vertex colours, <name>uv + <name>tex image paths]"""
import bpy, sys, numpy as np, math
from mathutils import Vector
a = sys.argv[1:]; npz, out, views = a[0], a[1], a[2].split(',')
W, H, TH, SP = [int(x) for x in (a[3:7] + [700, 900, 2, 20][len(a[3:7]):])]
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; d = np.load(npz, allow_pickle=True)
lin = lambda h: [((int(h[i:i+2], 16)/255+.055)/1.055)**2.4 for i in (1, 3, 5)]
COL = {'': '#e0b43c', 'e': '#f4f1ea', 'p': '#1c1c1f', 'h': '#d9d4c8', 'b': '#26262a', 'c': '#3b62a8', 'k': '#6d5138', 'h': '#e0b43c', 'j': '#e0b43c', 't': '#f3efe2', 'r': '#a03a3a', 'w': '#17171a', 'b': '#9aa0a6', 'lu': '#d6a92f', 'll': '#d6a92f'}
def mesh(k):
    v = d[k+'v'][:, [0, 2, 1]] * [1, -1, 1]; f = d[k+'f']
    m = bpy.data.meshes.new(k or 'body'); m.from_pydata(v.tolist(), [], [list(dict.fromkeys(q)) for q in f.tolist()]); m.update()
    m.polygons.foreach_set('use_smooth', [True]*len(m.polygons))
    if k+'n' in d and len(d[k+'n']): m.normals_split_custom_set_from_vertices((d[k+'n'][:, [0, 2, 1]]*[1, -1, 1]).tolist())
    o = bpy.data.objects.new(k, m); sc.collection.objects.link(o); mt = bpy.data.materials.new(k); mt.use_nodes = True; nt = mt.node_tree
    b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .5; b.inputs['Base Color'].default_value = (*lin(COL.get(k, '#c8c8c8')), 1)
    if k+'uv' in d:
        u = m.uv_layers.new(name='uv'); vi = np.empty(len(m.loops), int); m.loops.foreach_get('vertex_index', vi)
        uv = d[k+'uv'][vi].copy(); uv[:, 1] = 1-uv[:, 1]; u.data.foreach_set('uv', uv.ravel())
        for ch, path in d[k+'tex'].item().items():
            t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(path)
            if ch in ('base',): nt.links.new(t.outputs[0], b.inputs['Base Color'])
            else:
                t.image.colorspace_settings.name = 'Non-Color'
                if ch == 'normal': nm = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0], nm.inputs[1]); nt.links.new(nm.outputs[0], b.inputs['Normal'])
                else: nt.links.new(t.outputs[0], b.inputs['Roughness' if ch == 'rough' else 'Metallic'])
    elif k+'c' in d:
        ca = m.color_attributes.new('c', 'FLOAT_COLOR', 'POINT'); ca.data.foreach_set('color', np.c_[d[k+'c'], np.ones(len(v))].ravel().astype(np.float32))
        t = nt.nodes.new('ShaderNodeVertexColor'); t.layer_name = 'c'; nt.links.new(t.outputs[0], b.inputs['Base Color'])
    m.materials.append(mt)
for k in d.files:
    if k.endswith('v') and k[:-1]+'f' in d.files: mesh(k[:-1])
fl = float(d['floor']) if 'floor' in d else -3.642
g = bpy.data.meshes.new('g'); g.from_pydata([(-60, -60, fl), (60, -60, fl), (60, 60, fl), (-60, 60, fl)], [], [(0, 1, 2, 3)]); go = bpy.data.objects.new('g', g); sc.collection.objects.link(go)
mt = bpy.data.materials.new('g'); mt.use_nodes = True; mt.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.32, .34, .36, 1); g.materials.append(mt)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.70, .80, .95, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .8
s = bpy.data.lights.new('s', 'SUN'); s.energy = 3.2; s.angle = .05; so = bpy.data.objects.new('s', s); so.rotation_euler = (math.radians(50), 0, math.radians(-35)); sc.collection.objects.link(so)
cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co; cam.clip_end = 500
Y = -.6
V = {'front': ((0, Y, -16), (0, Y, 0), 27), 'back': ((0, Y, 16), (0, Y, 0), 27), 'side': ((16, Y, 0), (0, Y, 0), 27), 'q': ((-9, .8, -13), (0, Y, 0), 27), 'bq': ((9, 1.2, 13), (0, Y, 0), 27),
     'face': ((0, 1.95, -6), (0, 1.9, 0), 17), 'faceq': ((-3.6, 2.1, -4.8), (0, 1.9, 0), 17), 'faces': ((6, 1.95, 0), (0, 1.9, 0), 17), 'bust': ((-2.6, 1.7, -6.6), (0, 1.2, 0), 26), 'hand': ((3.6, -.9, -2.8), (1.08, -.95, 0), 20),
     'foot': ((-2.2, -2.2, -3.6), (-.2, -3.3, -.2), 26), 'chest': ((0, .5, -7), (0, .3, 0), 24), 'wide': ((-7, 2.5, -17), (0, -1, 0), 40), 'row': ((0, .6, -22), (0, -.7, 0), 34), 'faces4': ((0, 1.95, -14), (0, 1.9, 0), 24)}
if 'cams' in d: V.update({k: tuple(x) for k, x in d['cams'].item().items()})
sc.render.engine = 'CYCLES'; sc.cycles.samples = SP; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = TH
sc.cycles.max_bounces = 3; sc.render.resolution_x = W; sc.render.resolution_y = H; sc.view_settings.view_transform = 'Standard'
for n in views:
    p, t, fov = V[n]; p = Vector((p[0], -p[2], p[1])); t = Vector((t[0], -t[2], t[1])); co.location = p; co.rotation_euler = (t-p).to_track_quat('-Z', 'Y').to_euler(); cam.angle = math.radians(fov)
    sc.render.filepath = f'{out}_{n}.png'; bpy.ops.render.render(write_still=True)
