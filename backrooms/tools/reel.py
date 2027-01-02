# draws what tests/play/reel.luau filmed: python reel.py SCENE.json OUTDIR FIRST LAST [WIDTH HEIGHT SAMPLES]    (Blender as a Python module.  TEX: the pictures of the walls, STILL: the finished Still Life)
import sys, os, json, math, numpy as np; sys.dont_write_bytecode = True
H = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..')); a = sys.argv; src, out = os.path.abspath(a[1]), os.path.abspath(a[2]); i0, i1 = int(a[3]), int(a[4]); w, h, spp = (list(map(int, a[5:8])) + [341, 256, 32][len(a) - 5:]) if len(a) > 5 else (341, 256, 32)
os.environ['TEX'] = os.path.abspath(os.environ['TEX']); STILL = os.path.abspath(os.environ['STILL']); J = json.load(open(src)); shot = J['shots'][0]; F = shot['frames']; os.makedirs(out, exist_ok=True)
g = {'__file__': H + '/backrooms/tests/play/still.py', '__name__': 'reel'}; sys.argv = ['still.py', src, out, str(w), str(h), str(spp)]; exec(compile(open(g['__file__']).read(), 'still.py', 'exec'), g); cf, C = g['cf'], g['C']
import bpy; from mathutils import Matrix, Vector
first = {}                                                        # a light needs to be there before it is switched on
for f in F:
    for c in f['changed'] or []: first[c[0]] = max(first.get(c[0], 0), c[3])
rooms = []
for i, p in enumerate(shot['parts']):
    p = dict(p); p['tex'] = p['tex'] or []
    if 'light' in p: p['light'] = dict(p['light'], bright=max(first.get(i + 1, 0), 1e-4), shadows=True)
    rooms.append(p)
sc, cam, made, mat, box = g['build'](dict(rooms=rooms, ambient=F[0]['ambient'], over=F[0]['over'], contrast=0, cam=F[0]['cam'], fov=F[0]['fov']))
R = sc.render; R.use_persistent_data = True; A = F[0]['ambient']; lin = g['lin']
# REMAINDER
him = None
if any('him' in f for f in F):
    sys.path.insert(0, H + '/remainder/source'); was = os.getcwd(); os.chdir(H + '/remainder/source'); from rig5 import Skin; from split import bone_names; sk = Skin(); N = bone_names(); os.chdir(was)
    B = json.load(open(H + '/backrooms/assets/bones.json'))['bones']; AS = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]]) * 3; X = np.c_[sk.v @ AS.T, np.ones(len(sk.v))]; near = np.stack([X @ np.linalg.inv(np.array(cf(B[n]['world']))).T for n in N])
    me = bpy.data.meshes.new('him'); me.from_pydata(X[:, :3].tolist(), [], [tuple(map(int, f)) for f in sk.f]); m = bpy.data.materials.new('him'); m.use_nodes = True; q = m.node_tree.nodes['Principled BSDF']; q.inputs['Base Color'].default_value = (.0055, .0055, .006, 1); q.inputs['Roughness'].default_value = .5
    me.materials.append(m); me.shade_smooth(); him = bpy.data.objects.new('him', me); sc.collection.objects.link(him); him.matrix_world = C
    def his(b):
        o = np.zeros((len(sk.v), 3))
        for i, n in enumerate(N):
            k = sk.w[:, i] > 1e-4
            if n in b and k.any(): o[k] += sk.w[k, i][:, None] * (near[i][k] @ np.array(cf(b[n])).T)[:, :3]
        me.vertices.foreach_set('co', o.astype(np.float32).ravel()); me.update()
# THE STILL LIFE
skin = {}
if any('still' in f for f in F):
    sys.path.insert(0, H + '/still/source'); import bones as SB, re
    T = open(H + '/backrooms/src/shared/Still/Moves.luau').read(); names = re.findall(r'"(\w+)"', T[T.index('bones = {'):T.index('}', T.index('bones = {'))]); par = list(map(int, re.findall(r'\d+', T[T.index('parent = {') + 10:T.index('}', T.index('parent = {'))])))
    i = T.index('lies = {') + 8; L = []
    for m in re.finditer(r'\{([^{}]*)\}', T[i:]):
        v = [float(x) for x in m.group(1).split(',') if x.strip()]
        if len(v) != 12 or len(L) == len(names): break
        L.append(np.array(cf(v)))
    Z = np.load(STILL + '/still.npz'); M = {n: {k: Z[n + '/' + k] for k in ('v', 'f', 'k', 'kw', 'uv', 'pic')} for n in sorted({k.split('/')[0] for k in Z.files})}; to = [names.index(n) for n in SB.NAMES]; S_ = np.eye(4); S_[:3, :3] = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0.]]) * 3; Si = np.linalg.inv(S_); ms = []
    for nm in ('face', 'dress', 'flesh'):
        m = bpy.data.materials.new(nm); m.use_nodes = True; t = m.node_tree; q = t.nodes['Principled BSDF']; i = t.nodes.new('ShaderNodeTexImage'); i.image = bpy.data.images.load(f'{STILL}/{nm}.png'); t.links.new(i.outputs[0], q.inputs['Base Color'])
        r = t.nodes.new('ShaderNodeTexImage'); r.image = bpy.data.images.load(f'{STILL}/{nm}_r.png'); r.image.colorspace_settings.name = 'Non-Color'; t.links.new(r.outputs[0], q.inputs['Roughness'])
        x = t.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs['Factor'].default_value = 1; x.inputs[7].default_value = (*lin(A), 1); t.links.new(i.outputs[0], x.inputs[6]); t.links.new(x.outputs[2], q.inputs['Emission Color']); q.inputs['Emission Strength'].default_value = 1; ms.append(m)
    for n, p in M.items():
        me_ = bpy.data.meshes.new(n); me_.from_pydata(p['v'].tolist(), [], p['f'].tolist()); me_.polygons.foreach_set('use_smooth', np.ones(len(p['f']), bool)); me_.uv_layers.new(name='uv').data.foreach_set('uv', p['uv'].ravel()); o = bpy.data.objects.new(n, me_); sc.collection.objects.link(o)
        for m in ms: me_.materials.append(m)
        me_.polygons.foreach_set('material_index', np.asarray(p['pic']).astype(int) if len(np.atleast_1d(p['pic'])) == len(p['f']) else np.full(len(p['f']), int(np.atleast_1d(p['pic'])[0]))); skin[n] = o
    def stills(f):
        P = []
        for i, p in enumerate(par): rest = L[i] if p == 0 else np.linalg.inv(L[p - 1]) @ L[i]; P.append((np.eye(4) if p == 0 else P[p - 1]) @ rest @ np.array(cf(f['bones'][i])))
        D = np.array([Si @ P[i] @ np.linalg.inv(L[i]) @ S_ for i in range(len(names))])[to]; W = C @ cf(f['root']) @ Matrix(S_.tolist())
        for n, p in M.items():
            v = np.c_[p['v'], np.ones(len(p['v']))]; q = np.zeros((len(v), 3))
            for j in range(4): q += p['kw'][:, j:j + 1] * np.einsum('nij,nj->ni', D[p['k'][:, j]][:, :3], v)
            skin[n].data.vertices.foreach_set('co', q.ravel()); skin[n].data.update(); skin[n].matrix_world = W
# PEOPLE: an ordinary one, our own
LOOK = dict(skin=(206, 160, 122), shirt=(64, 74, 88), pants=(40, 42, 50), hair=(52, 36, 26)); made_ = {}
def gone(c): g = (.3 * c[0] + .59 * c[1] + .11 * c[2]) * .66 + 10; return tuple(int(x + (g - x) * .72) for x in c)   # the skin once it has turned (client Familiar)
def face(path, grey):
    from PIL import Image, ImageDraw; q = Image.new('RGB', (512, 512), gone(LOOK['skin']) if grey else LOOK['skin']); k = (28, 20, 18); d = ImageDraw.Draw(q)
    for x in (176, 336): d.ellipse((x - 22, 176, x + 22, 246), fill=k)
    d.arc((170, 210, 342, 350), 30, 150, fill=k, width=12); q.save(path, quality=95)
def person(key, name, grey):
    key = (key, grey)
    if (key, name) in made_: return made_[key, name]
    c = lambda k: tuple(x / 255 * (.3 if grey and k != 'skin' else 1) for x in (gone(LOOK[k]) if grey and k == 'skin' else LOOK[k])); n_ = str(grey)
    if name == 'Head':
        p = f'{out}/.face{i0}{n_}.png'; face(p, grey); o = box(name, (1.2, 1.2, 1.2), {'Front': (mat('face_' + n_, (1, 1, 1), p), 1.2, 1.2)}, mat('skin_' + n_, c('skin'))); o.modifiers.new('b', 'BEVEL').width = .22; o.modifiers['b'].segments = 4; q = box('hair', (1.3, .5, 1.3), {}, mat('hair_' + n_, c('hair'))); q.parent = o; q.location = (0, .48, .06)
    else: o = box(name, (1, 1, 1), {}, mat(('on', name[-3:], grey), c('shirt' if name == 'Torso' or 'Arm' in name else 'pants')))
    if 'Arm' in name: q = box('hand', (1.02, .32, 1.02), {}, mat('skin_' + n_, c('skin'))); q.parent = o; q.location = (0, -.345, 0)
    made_[key, name] = o; return o
def hide(o, on):
    for q in [o, *o.children]: q.hide_render = on
def change(f):
    for c in f['changed'] or []:
        one = made[c[0] - 1]; M_ = C @ cf(c[1]); away = len(c) > 4
        if one['o']: one['o'].matrix_world = M_ @ one['fix'] if one['fix'] else M_; one['o'].hide_render = away
        if one['l']: one['l'].matrix_world = M_ @ one['at']; one['l'].data.energy = one['much'] * c[3]; one['l'].hide_render = away or c[3] <= 0
for o in made:
    if o['o']: o['o'].hide_render = True
    if o['l']: o['l'].hide_render = True
for i, f in enumerate(F):
    if i >= i1: break
    change(f)
    if i < i0 or i % int(os.environ.get('STEP', '1')): continue
    cam.matrix_world = C @ cf(f['cam']); cam.data.angle = math.radians(f['fov']); sc.view_settings.exposure = f['over'] + float(os.environ.get('EXPOSE', '0'))
    if him: him.hide_render = 'him' not in f
    if 'him' in f: his(f['him'])
    for o in skin.values(): o.hide_render = 'still' not in f
    if 'still' in f: stills(f['still'])
    for o in made_.values(): hide(o, True)
    for k, p in enumerate(f.get('people') or []):
        t = next(q[1] for q in p['parts'] if q[0] == 'Torso')
        if p['mine'] or math.hypot(t[0] - f['cam'][0], t[2] - f['cam'][2]) < 1.5: continue  # whoever holds the camera
        for name, c, s in p['parts']: o = person(k, name, p['name'] == 'Body' and f.get('grown', 0) > .45); hide(o, False); o.matrix_world = C @ cf(c) @ (Matrix() if name == 'Head' else Matrix.Diagonal((*s, 1)))
    R.filepath = f'{out}/{i:04d}.jpg'; bpy.ops.render.render(write_still=True)
