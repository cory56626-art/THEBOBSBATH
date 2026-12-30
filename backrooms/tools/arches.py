# the round things of the pool rooms, each one smooth piece: archways one, two and three squares wide, the ribs of the low passages, and columns.  python arches.py OUT.glb  (needs Blender's bpy)
import bpy, sys, math
C, EDGE, N, BED = 6, .1, 28, -4.2
bpy.ops.wm.read_factory_settings(use_empty=True)
def make(name, verts, faces, uvs, smooth):
    me = bpy.data.meshes.new(name); me.from_pydata([(x, -z, y) for x, y, z in verts], [], faces); lay = me.uv_layers.new(name='UVMap')   # Blender's up is Z, Roblox's is Y
    for p, uv, s in zip(me.polygons, uvs, smooth):
        p.use_smooth = s
        for l, c in zip(p.loop_indices, uv): lay.data[l].uv = c
    me.validate(); bpy.context.collection.objects.link(bpy.data.objects.new(name, me))
def arch(name, r, depth):                                        # what is left of a rectangle when you cut a half circle out of it.  Pictures of 3 studs, in line with the walls' own
    v, f, uv, sm = [], [], [], []; d = depth / 2; R = r + EDGE
    def out(a): c, s = math.cos(a), math.sin(a); k = min(R / max(abs(c), 1e-6), R / max(s, 1e-6)); return c * k, s * k
    A = [math.pi * i / N for i in range(N + 1)]; corner = math.pi / 4
    def quad(p, t, soft=False): i = len(v); v.extend(p); f.append((i, i + 1, i + 2, i + 3)); uv.append(t); sm.append(soft)
    for a, b in zip(A, A[1:]):
        p, q, P, Q = (r * math.cos(a), r * math.sin(a)), (r * math.cos(b), r * math.sin(b)), out(a), out(b)
        t = lambda *s: [((x + C) / 3, y / 3) for x, y in s]
        quad([(*p, d), (*P, d), (*Q, d), (*q, d)], t(p, P, Q, q)); quad([(*p, -d), (*q, -d), (*Q, -d), (*P, -d)], t(p, q, Q, P))
        # the picture goes a whole number of times round the inside
        turns = round(math.pi * r / 3); s = lambda w: w / math.pi * turns
        quad([(*p, d), (*q, d), (*q, -d), (*p, -d)], [(depth / 3, s(a)), (depth / 3, s(b)), (0, s(b)), (0, s(a))], True)
    make(name, v, f, uv, sm)
def column(name, h, r=1.35, n=16):
    v, f, uv, sm = [], [], [], []; H = (h - BED) / 2
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; k = len(v)
        v += [(r * math.cos(a), -H, r * math.sin(a)), (r * math.cos(a), H, r * math.sin(a)), (r * math.cos(b), H, r * math.sin(b)), (r * math.cos(b), -H, r * math.sin(b))]
        f.append((k, k + 1, k + 2, k + 3)); u = lambda j: j / n * 3; uv.append([(u(i), -2 * H / 3), (u(i), 0), (u(i + 1), 0), (u(i + 1), -2 * H / 3)]); sm.append(True)
    make(name, v, f, uv, sm)
arch('Arch3', 3, C - .1); arch('Arch6', 6, C - .1); arch('Arch9', 9, C - .1); arch('Rib9', 9, 1.5)
for h in (12, 18, 27): column('Column%d' % h, h)
for o in bpy.data.objects:                                       # one skin for neighbouring faces, so round things look round
    bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=.0005); bpy.ops.object.mode_set(mode='OBJECT'); o.select_set(False)
    if not o.name.startswith('Column'):
        for e in o.data.edges:
            ps = [p for p in o.data.polygons if set(e.vertices) <= set(p.vertices)]
            if len(ps) == 2 and abs(ps[0].normal.dot(ps[1].normal)) < .5: e.use_edge_sharp = True
bpy.ops.export_scene.gltf(filepath=sys.argv[1], export_format='GLB', export_materials='NONE', export_yup=True)
for o in bpy.data.objects: print(o.name, [round(x, 3) for x in o.dimensions], len(o.data.polygons), 'faces')
