# draws what tests/play/film.luau wrote down: python film.py IN.json OUTDIR WIDTH HEIGHT FIRST LAST [STEP] [SAMPLES]   (Blender as a Python module; pictures of the walls: TEX=folder)
import sys, os, json, math, numpy as np
H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..")); a = sys.argv; src, out = os.path.abspath(a[1]), os.path.abspath(a[2]); w, h, i0, i1 = map(int, a[3:7]); step = int(a[7]) if len(a) > 7 else 1; spp = int(a[8]) if len(a) > 8 else 14
TEX = os.path.abspath(os.environ['TEX']); d = json.load(open(src)); os.makedirs(out, exist_ok=True); sys.path.insert(0, H + '/remainder/source'); os.chdir(H + '/remainder/source')
import bpy; from mathutils import Matrix, Vector
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))                        # Roblox's up is y, here it is z
def cf(c): return Matrix(((c[3], c[4], c[5], c[0]), (c[6], c[7], c[8], c[1]), (c[9], c[10], c[11], c[2]), (0, 0, 0, 1)))
sc = bpy.context.scene
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
R = sc.render; R.engine = 'CYCLES'; cy = sc.cycles; cy.samples = spp; cy.use_denoising = True; cy.device = 'CPU'; cy.max_bounces = 2; cy.diffuse_bounces = 1; cy.glossy_bounces = 1; cy.use_light_tree = True; cy.denoising_quality = 'FAST'; cy.denoising_input_passes = 'RGB_ALBEDO'; cy.use_adaptive_sampling = False; cy.caustics_reflective = cy.caustics_refractive = False; cy.sample_clamp_indirect = 3; R.resolution_x, R.resolution_y = w, h; R.threads_mode = 'FIXED'; R.threads = int(os.environ.get('THREADS', '1')); R.use_persistent_data = True
sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'; sc.view_settings.exposure = float(os.environ.get('EXPOSE', '0')); R.image_settings.file_format = 'JPEG'; R.image_settings.quality = 94
lin = lambda c: tuple((x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4) for x in c)
mats = {}
def mat(key, color, image=None, rough=.85, glow=0, alpha=1):
    if key in mats: return mats[key]
    m = bpy.data.materials.new(str(key)[:50]); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = rough; b.inputs['Base Color'].default_value = (*lin(color), 1); b.inputs['Specular IOR Level'].default_value = .25
    if image:
        i = t.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(image, check_existing=True); k = t.nodes.new('ShaderNodeMix'); k.data_type = 'RGBA'; k.blend_type = 'MULTIPLY'; k.inputs['Factor'].default_value = 1; k.inputs[7].default_value = (*lin(color), 1); t.links.new(i.outputs[0], k.inputs[6]); t.links.new(k.outputs[2], b.inputs['Base Color'])
        n = image.replace('.jpg', '_n.jpg')
        if os.path.exists(n) and n != image: q = t.nodes.new('ShaderNodeTexImage'); q.image = bpy.data.images.load(n, check_existing=True); q.image.colorspace_settings.name = 'Non-Color'; u = t.nodes.new('ShaderNodeNormalMap'); u.inputs[0].default_value = .8; t.links.new(q.outputs[0], u.inputs[1]); t.links.new(u.outputs[0], b.inputs['Normal'])
    if glow: b.inputs['Emission Color'].default_value = (*color, 1); b.inputs['Emission Strength'].default_value = glow
    mats[key] = m; return m
# a box with its six sides the way Roblox has them: corner, across, down (seen from outside)
SIDES = dict(Right=((1, 1, 1), (0, 0, -2), (0, -2, 0)), Left=((-1, 1, -1), (0, 0, 2), (0, -2, 0)), Top=((-1, 1, -1), (2, 0, 0), (0, 0, 2)), Bottom=((-1, -1, 1), (2, 0, 0), (0, 0, -2)), Back=((-1, 1, 1), (2, 0, 0), (0, -2, 0)), Front=((1, 1, -1), (-2, 0, 0), (0, -2, 0)))
def box(name, size, sides, plain, bevel=0):
    v, f, uv, ms, mi = [], [], [], [plain], []
    for s, (c, ac, dn) in SIDES.items():
        c, ac, dn = (np.array(q) * np.array(size) / 2 for q in (c, ac, dn)); n = len(v); v += [c, c + dn, c + dn + ac, c + ac]; f.append((n, n + 1, n + 2, n + 3)); W, D = np.linalg.norm(ac), np.linalg.norm(dn); t = sides.get(s)
        if t: m, u_, v_ = t; uv += [(0, 1), (0, 1 - D / v_), (W / u_, 1 - D / v_), (W / u_, 1)]
        else: m = plain; uv += [(0, 1), (0, 0), (1, 0), (1, 1)]
        if m not in ms: ms.append(m)
        mi.append(ms.index(m))
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(q) for q in v], [], f); l = me.uv_layers.new(); l.data.foreach_set('uv', np.array(uv, np.float32).ravel())
    for m in ms: me.materials.append(m)
    me.polygons.foreach_set('material_index', mi); me.update()
    if bevel:
        import bmesh; b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-4); bmesh.ops.bevel(b, geom=b.edges[:], offset=bevel, segments=4, profile=.5, affect='EDGES'); b.to_mesh(me); b.free(); me.shade_smooth()
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o
GLOWS = ('Lit', 'Flicker'); mid = [f for f in d['frames'] if f['age'] >= 0][0]['cam']; LAMPS = sorted((math.dist(r['cf'][::2][:2], mid[::2][:2]), i) for i, r in enumerate(d['rooms']) if r['name'] in GLOWS)[:int(os.environ.get('LAMPS', '11'))]; LAMPS = {i for _, i in LAMPS}
for at, r in enumerate(d['rooms']):
    if r['class'] != 'Part' or r['name'] == 'Torch': continue
    s = {}
    for t in sorted(r['tex'] or [], key=lambda t: -t['z']):
        p = f"{TEX}/{t['name']}.jpg"
        if os.path.exists(p): s[t['face']] = (mat((t['name'], tuple(t['color'])), t['color'], p), t['u'], t['v'])
    lit = r['name'] in GLOWS; o = box(r['name'], r['size'], s, mat(('glow',), (1, .96, .86), glow=7) if lit else mat(('plain', r['name'], tuple(r['color'])), r['color'])); o.matrix_world = C @ cf(r['cf'])
    if lit: o.visible_shadow = False
    if at in LAMPS:
        L = bpy.data.lights.new('l', 'AREA'); L.shape = 'RECTANGLE'; L.size, L.size_y = r['size'][0], r['size'][2]; L.energy = float(os.environ.get('LAMP', '1500')); L.color = (1, .93, .78); q = bpy.data.objects.new('l', L); q.matrix_world = C @ cf(r['cf']) @ Matrix.Translation((0, -.12, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'X'); sc.collection.objects.link(q)
sc.world = bpy.data.worlds.new('w'); sc.world.use_nodes = True; B = sc.world.node_tree.nodes['Background']; B.inputs[0].default_value = (.9, .8, .5, 1); B.inputs[1].default_value = .12
# Remainder
him = None
if d['kind'] == 'rip':
    from rig5 import Skin; from split import bone_names
    sk = Skin(); N = bone_names(); J = json.load(open(H + '/backrooms/assets/bones.json'))['bones']; AS = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]]) * 3
    inv = [np.linalg.inv(np.array(cf(J[n]['world']))) for n in N]; X0 = np.c_[sk.v @ AS.T, np.ones(len(sk.v))]; near = np.stack([X0 @ m.T for m in inv])
    me = bpy.data.meshes.new('him'); me.from_pydata([tuple(v) for v in X0[:, :3]], [], [tuple(int(i) for i in f) for f in sk.f]); me.materials.append(mat('him', (.075, .075, .08), rough=.5)); me.shade_smooth(); him = bpy.data.objects.new('him', me); sc.collection.objects.link(him); him.matrix_world = C
    def pose(b):
        o = np.zeros((len(sk.v), 3))
        for i, n in enumerate(N):
            w_ = sk.w[:, i]; k = w_ > 1e-4
            if n in b and k.any(): o[k] += w_[k, None] * (near[i][k] @ np.array(cf(b[n])).T)[:, :3]
        me.vertices.foreach_set('co', o.astype(np.float32).ravel()); me.update()
# people: an ordinary face, our own
def face(path, skin):
    from PIL import Image, ImageDraw; q = Image.new('RGB', (512, 512), skin); g = ImageDraw.Draw(q); k = (28, 20, 18)
    for x in (176, 336): g.ellipse((x - 24, 170, x + 24, 250), fill=k); g.ellipse((x - 2, 182, x + 14, 206), fill=(240, 240, 240))
    g.arc((170, 220, 342, 360), 25, 155, fill=k, width=13); q.save(path, quality=95)
PEOPLE = dict(you=dict(skin=(232, 184, 140), shirt=(52, 92, 150), pants=(44, 46, 58), hair=(70, 44, 26)), friend=dict(skin=(150, 146, 140), shirt=(46, 38, 36), pants=(24, 24, 26), hair=(20, 17, 15)))
for n, p in PEOPLE.items(): face(f'{out}/.{n}{i0}.png', p['skin'])
made = {}
def person(key, who, name):
    if (key, name) in made: return made[key, name]
    p = PEOPLE[who]; c = lambda k: tuple(x / 255 for x in p[k])
    if name == 'Head':
        o = box(name, (1.2, 1.2, 1.2), {'Front': (mat(('face', who), (1, 1, 1), f'{out}/.{who}{i0}.png', .6), 1.2, 1.2)}, mat((who, 'skin'), c('skin'), rough=.6)); o.modifiers.new('b', 'BEVEL').width = .2; o.modifiers['b'].segments = 4; hr = box('hair', (1.3, .5, 1.3), {}, mat((who, 'hair'), c('hair')), .15); hr.parent = o; hr.matrix_parent_inverse = Matrix(); hr.location = (0, .48, .06)
    else: o = box(name, (1, 1, 1), {}, mat((who, 'shirt' if name == 'Torso' or 'Arm' in name else 'pants'), c('shirt' if name == 'Torso' or 'Arm' in name else 'pants')))
    made[key, name] = o
    if 'Arm' in name: q = box('hand', (1.02, .32, 1.02), {}, mat((who, 'skin'), c('skin'), rough=.6)); q.parent = o; q.location = (0, -.345, 0)
    return o
drops = [box('b', (1, 1, 1), {}, mat('blood', (.30, .04, .035), rough=1)) for _ in range(24)]
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.sensor_fit = 'VERTICAL'; cam.data.clip_start = .1; cam.data.clip_end = 400
def hide(o, on):
    for q in [o, *o.children]: q.hide_render = on
for i in range(i0, min(i1, len(d['frames'])), step):
    f = d['frames'][i]
    if d['view'] == 'own' and f['age'] >= d['off']: continue
    cam.matrix_world = C @ cf(f['cam']); cam.data.angle = math.radians(f['fov'])
    if him: pose(f['bones'])
    for o in made.values(): hide(o, True)
    for k, p in enumerate(f['people']):
        if d['view'] == 'own' and p['name'] == 'Tester': continue        # you don't see that one
        arm = next((q for q in p['parts'] if q[0] == 'Right Arm'), None); tall = d['kind'] == 'snap' and arm and arm[2][1] > 2.05; key = 'friend' if tall else f'you{k}'
        for name, c, s, _, gone in p['parts']:
            if gone: continue
            o = person(key, 'friend' if tall else 'you', name); hide(o, False); o.matrix_world = C @ cf(c) @ (Matrix() if name == 'Head' else Matrix.Diagonal((*s, 1)))
    for k, o in enumerate(drops):
        on = k < len(f['blood']); o.hide_render = not on
        if on: o.matrix_world = C @ cf(f['blood'][k][0]) @ Matrix.Diagonal((*f['blood'][k][1], 1))
    R.filepath = f'{out}/{i:04d}.jpg'; bpy.ops.render.render(write_still=True)
