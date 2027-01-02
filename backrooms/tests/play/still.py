# draws what tests/play/still.luau wrote down: python still.py IN.json OUTDIR WIDTH HEIGHT [SAMPLES] [WHICH]   (Blender as a Python module; pictures of the walls: TEX=folder)
import sys, os, json, math, numpy as np
H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..")); a = sys.argv; d = json.load(open(a[1])); out = os.path.abspath(a[2]); w, h = int(a[3]), int(a[4]); spp = int(a[5]) if len(a) > 5 else 24; only = int(a[6]) if len(a) > 6 else None
TEX = os.path.abspath(os.environ['TEX']); os.makedirs(out, exist_ok=True)
import bpy; from mathutils import Matrix, Vector
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))                        # Roblox's up is y, here it is z
def cf(c): return Matrix(((c[3], c[4], c[5], c[0]), (c[6], c[7], c[8], c[1]), (c[9], c[10], c[11], c[2]), (0, 0, 0, 1)))
lin = lambda c: tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c)
SHAPES = {}
for n in ('office', 'finds', 'street', 'doors'):
    p = f'{H}/backrooms/assets/{n}.json'; J = json.load(open(p)) if os.path.exists(p) else {}
    for k, v in J.items():
        v = J[v['of']] | v if isinstance(v, dict) and 'of' in v else v
        if isinstance(v, dict) and 'p' in v: SHAPES.setdefault(k, v)
SIDES = dict(Right=((1, 1, 1), (0, 0, -2), (0, -2, 0)), Left=((-1, 1, -1), (0, 0, 2), (0, -2, 0)), Top=((-1, 1, -1), (2, 0, 0), (0, 0, 2)), Bottom=((-1, -1, 1), (2, 0, 0), (0, 0, -2)), Back=((-1, 1, 1), (2, 0, 0), (0, -2, 0)), Front=((1, 1, -1), (-2, 0, 0), (0, -2, 0)))
FACE = dict(Right=(1, 0, 0), Left=(-1, 0, 0), Top=(0, 1, 0), Bottom=(0, -1, 0), Back=(0, 0, 1), Front=(0, 0, -1))
def build(shot):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; R = sc.render; R.engine = 'CYCLES'; cy = sc.cycles; cy.samples = spp; cy.use_denoising = True; cy.device = 'CPU'; cy.max_bounces = 3; cy.diffuse_bounces = 1; cy.glossy_bounces = 1; cy.transparent_max_bounces = 8; cy.use_light_tree = True; cy.caustics_reflective = cy.caustics_refractive = False; cy.sample_clamp_indirect = 3
    R.resolution_x, R.resolution_y = w, h; R.threads_mode = 'FIXED'; R.threads = int(os.environ.get('THREADS', '2')); R.image_settings.file_format = 'JPEG'; R.image_settings.quality = 93; sc.view_settings.view_transform = 'Standard'; sc.view_settings.exposure = float(os.environ.get('EXPOSE', '0')) + shot['over']
    mats = {}
    def mat(key, color, image=None, rough=.85, glow=0, alpha=1):
        if key in mats: return mats[key]
        m = bpy.data.materials.new(str(key)[:50]); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = rough; b.inputs['Base Color'].default_value = (*lin(color), 1); b.inputs['Specular IOR Level'].default_value = .25; b.inputs['Alpha'].default_value = alpha
        if image:
            i = t.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(image, check_existing=True); k = t.nodes.new('ShaderNodeMix'); k.data_type = 'RGBA'; k.blend_type = 'MULTIPLY'; k.inputs['Factor'].default_value = 1; k.inputs[7].default_value = (*lin(color), 1); t.links.new(i.outputs[0], k.inputs[6]); t.links.new(k.outputs[2], b.inputs['Base Color'])
            q = image.replace('.jpg', '_n.jpg')
            if os.path.exists(q) and q != image: e = t.nodes.new('ShaderNodeTexImage'); e.image = bpy.data.images.load(q, check_existing=True); e.image.colorspace_settings.name = 'Non-Color'; u = t.nodes.new('ShaderNodeNormalMap'); u.inputs[0].default_value = .8; t.links.new(e.outputs[0], u.inputs[1]); t.links.new(u.outputs[0], b.inputs['Normal'])
        if glow: b.inputs['Emission Color'].default_value = (*lin(color), 1); b.inputs['Emission Strength'].default_value = glow
        mats[key] = m; return m
    def box(name, size, sides, plain, hidden=False):
        v, f, uv, ms, mi = [], [], [], [], []
        for s, (c, ac, dn) in SIDES.items():
            t = sides.get(s)
            if hidden and not t: continue
            c, ac, dn = (np.array(q) * np.array(size) / 2 for q in (c, ac, dn)); n = len(v); v += [c, c + dn, c + dn + ac, c + ac]; f.append((n, n + 1, n + 2, n + 3)); W, D = np.linalg.norm(ac), np.linalg.norm(dn)
            if t: m, u_, v_ = t; uv += [(0, 1), (0, 1 - D / v_), (W / u_, 1 - D / v_), (W / u_, 1)]
            else: m = plain; uv += [(0, 1), (0, 0), (1, 0), (1, 1)]
            if m not in ms: ms.append(m)
            mi.append(ms.index(m))
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(q) for q in v], [], f); l = me.uv_layers.new(); l.data.foreach_set('uv', np.array(uv, np.float32).ravel())
        for m in ms: me.materials.append(m)
        me.polygons.foreach_set('material_index', mi); me.update(); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o
    meshes = {}
    def mesh(r):
        s = SHAPES.get(r['name'])
        if not s: return None
        if r['name'] not in meshes:
            me = bpy.data.meshes.new(r['name']); P = np.array(s['p']).reshape(-1, 3); I = np.array(s['i']).reshape(-1, 3); me.from_pydata(P.tolist(), [], I.tolist()); T = np.array(s['t']).reshape(-1, 2); uv = me.uv_layers.new(); k = np.zeros(len(me.loops), int); me.loops.foreach_get('vertex_index', k); q = T[k]; uv.data.foreach_set('uv', np.c_[q[:, 0], 1 - q[:, 1]].astype(np.float32).ravel())
            pc = s.get('pic') or ''; p = f'{TEX}/{pc}.jpg'; me.materials.append(mat(('mesh', r['name']), [c / 255 for c in s.get('color', [255 * q for q in r['color']])], p if pc and os.path.exists(p) else None)); me.normals_split_custom_set_from_vertices(np.array(s['n']).reshape(-1, 3).tolist()); meshes[r['name']] = me
        o = bpy.data.objects.new(r['name'], meshes[r['name']]); sc.collection.objects.link(o); z = r['size']; return o, Matrix.Diagonal((z[0] / s['size'][0], z[1] / s['size'][1], z[2] / s['size'][2], 1))
    made = []
    for r in shot['rooms']:
        M = C @ cf(r['cf']); one = dict(o=None, fix=None, l=None); made.append(one)
        if r['class'] == 'MeshPart' and not r['tex']:
            q = mesh(r)
            if q: q[0].matrix_world = M @ q[1]; one['o'], one['fix'] = q
        elif r['clear'] < 1 or r['tex']:
            s = {}
            for t in sorted(r['tex'] or [], key=lambda t: -t['z']):
                p = f"{TEX}/{t['name']}.jpg"
                if os.path.exists(p): s[t['face']] = (mat((t['name'], tuple(t['color'])), t['color'], p), t['u'], t['v'])
            lit = r['glow']; o = box(r['name'], r['size'], s, mat(('glow', tuple(r['color'])), r['color'], glow=2.2) if lit else mat(('plain', tuple(r['color']), r['clear']), r['color'], alpha=1 - r['clear']), r['clear'] >= 1); o.matrix_world = M; one['o'] = o
            if lit: o.visible_shadow = o.visible_diffuse = False
        l = r.get('light')
        if l:
            k = l['kind']; L = bpy.data.lights.new('l', 'POINT' if k == 'PointLight' else 'SPOT' if k == 'SpotLight' else 'AREA'); E = l['bright'] * l['range'] ** 1.5 * float(os.environ.get('LAMP', '9.5')); L.color = l['color']; L.energy = E
            q = bpy.data.objects.new('l', L); n_ = Vector(FACE.get(l['face'], (0, -1, 0)))
            one['l'], one['at'], one['much'] = q, Matrix(), E / max(1e-6, l['bright'])
            if k == 'PointLight': L.shadow_soft_size = .3; q.matrix_world = M
            else:
                z = r['size']; u = Vector((0, 1, 0)) if abs(n_.y) < .5 else Vector((1, 0, 0)); x = u.cross(-n_).normalized(); y = (-n_).cross(x); m = Matrix((x, y, -n_)).transposed().to_4x4()
                if k == 'SurfaceLight': L.shape = 'RECTANGLE'; L.size = max(.2, abs(x.dot(Vector(z)))); L.size_y = max(.2, abs(y.dot(Vector(z)))); L.spread = math.radians(160)
                else: L.spot_size = math.radians(l.get('angle') or 60); L.spot_blend = .6
                off = max(abs(n_.x) * z[0], abs(n_.y) * z[1], abs(n_.z) * z[2]) / 2 + .06; one['at'] = Matrix.Translation(n_ * off) @ m; q.matrix_world = M @ one['at']
            sc.collection.objects.link(q)
    A = shot['ambient']; sc.world = bpy.data.worlds.new('w'); sc.world.use_nodes = True; B = sc.world.node_tree.nodes['Background']; B.inputs[0].default_value = (*A, 1); B.inputs[1].default_value = 0
    # the light from nowhere: on everything, whatever is in the way
    for m in mats.values():
        b = m.node_tree.nodes['Principled BSDF']
        if b.inputs['Emission Strength'].default_value == 0 or not b.inputs['Base Color'].links and b.inputs['Emission Strength'].default_value < .001:
            k = b.inputs['Base Color'].links; t = m.node_tree; x = t.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs['Factor'].default_value = 1; x.inputs[7].default_value = (*lin(A), 1)
            if k: t.links.new(k[0].from_socket, x.inputs[6])
            else: x.inputs[6].default_value = b.inputs['Base Color'].default_value
            t.links.new(x.outputs[2], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = float(os.environ.get('NOWHERE', '1'))
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.sensor_fit = 'VERTICAL'; cam.data.clip_start = .1; cam.data.clip_end = 500; cam.matrix_world = C @ cf(shot['cam']); cam.data.angle = math.radians(shot['fov'])
    return sc, cam, made, mat, box
if __name__ == '__main__':
    for n, s in enumerate(d):
        if only is None or n == only: build(s)[0].render.filepath = f'{out}/{n}.jpg'; bpy.ops.render.render(write_still=True)
