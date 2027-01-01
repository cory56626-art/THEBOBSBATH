# the whole of it, made ready for the game: every piece as a mesh light enough for an iPad, hung on the skeleton, and painted.  python make.py OUTDIR PICTURES
import sys, os, time; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np, bpy; from scipy.sparse import coo_matrix
from field import *; import head, body, bones as Bn; from bones import ID, NB, P0, Q0
T0 = time.time(); say = lambda *a: print('%6.1f' % (time.time() - T0), *a, flush=True)
# piece: how many triangles, which picture, how much room there, and the chains of bones it may hang on (name, how thick it is at the start and the end, how soft the joint before it is)
CH = dict(
    body=[('Hips', .17, .16, 0), ('Waist', .15, .16, .12), ('Chest', .17, .16, .12)], long=[('LongUpper', .07, .05, 0), ('LongMiddle', .045, .04, .05), ('LongLower', .04, .03, .05), ('LongPalm', .04, .04, .03), ('LongFingers', .04, .03, .02), ('LongTips', .03, .02, .02)], thumb=[('LongThumb', .025, .012, 0)],
    right=[('RightUpper', .07, .05, 0), ('RightLower', .045, .03, .05), ('RightPalm', .03, .035, .025), ('RightFingers', .03, .02, .016), ('RightTips', .02, .015, .016)], extra=[('ExtraLower', .038, .025, 0), ('ExtraPalm', .026, .03, .022), ('ExtraFingers', .03, .018, .02)],
    rib=[('RibUpper', .036, .03, 0), ('RibLower', .03, .02, .03), ('RibPalm', .02, .03, .02), ('RibFingers', .028, .018, .018)], collar=[('CollarPalm', .022, .02, 0), ('CollarFingers', .025, .015, .014)],
    left=[('LeftThigh', .12, .08, 0), ('LeftShin', .08, .08, .08), ('LeftFoot', .06, .05, .03)], back=[('BackThigh', .12, .08, 0), ('BackShin', .08, .08, .08), ('BackFoot', .06, .05, .03)], tie=[('TieOne', .03, .03, 0), ('TieTwo', .03, .03, .04), ('TieThree', .03, .03, .04), ('TieFour', .03, .03, .04)])
PIECE = dict(head=(11000, 0, 1.75, None, 0), hair=(2600, 0, .55, ['Head'], 0), long=(6400, 0, .80, ['long', 'thumb'], 3), right=(7600, 0, .78, ['right', 'extra'], 3), rib=(2800, 0, .70, ['rib'], 2), collar=(2000, 0, .80, ['collar'], 2),
    shirt=(6800, 1, 1.0, ['body', 'long', 'right'], 30), tail=(700, 1, .9, ['tail'], 4), trousers=(4600, 1, .62, ['hips', 'left', 'back'], 20), belt=(500, 1, .8, ['Hips'], 0), shoeL=(900, 1, .8, ['LeftFoot'], 0), shoeR=(900, 1, .8, ['BackFoot'], 0), tie=(500, 1, .9, ['tie'], 0))
CH['hips'] = [('Hips', .17, .16, 0)]; CH['tail'] = [('Hips', .17, .16, 0)]
flat = lambda t: (t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 2, 0] - t[:, 0, 0]) * (t[:, 1, 1] - t[:, 0, 1])
ss = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
def weights(v, f, chains, soft):
    out = np.zeros((len(v), NB)); D = []; W = []
    for c in chains:
        q = CH[c] if c in CH else [(c, .1, .1, 0)]; A = np.array([P0[ID[n[0]]] for n in q]); E = np.array([Bn.B[ID[n[0]]]['b'] for n in q]); best = np.full(len(v), 9.); s = np.zeros(len(v)); L = np.r_[0, np.cumsum(np.linalg.norm(E - A, axis=1))]
        for i, (n, r0, r1, _) in enumerate(q):
            d = E[i] - A[i]; t = (v - A[i]) @ d / (d @ d); tc = np.clip(t, 0, 1); e = np.linalg.norm(v - (A[i] + tc[:, None] * d), axis=1) - (r0 + (r1 - r0) * tc); k = e < best; best[k] = e[k]; s[k] = (L[i] + tc * (L[i + 1] - L[i]))[k]
        w = np.ones((len(v), len(q)))
        for i in range(1, len(q)): u = ss((s - (L[i] - q[i][3])) / max(1e-6, 2 * q[i][3])); w[:, i:] *= u[:, None]; w[:, i - 1] *= 1 - u
        w /= w.sum(1, keepdims=True); D.append(best); W.append((q, w))
    D = np.stack(D, 1); e = np.exp(-(D - D.min(1, keepdims=True)) / .018); e /= e.sum(1, keepdims=True)
    for i, (q, w) in enumerate(W):
        for j, n in enumerate(q): out[:, ID[n[0]]] += w[:, j] * e[:, i]
    return smooth(out, f, soft)
def smooth(w, f, n, m=1.):
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); N = len(w); A = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(N, N)).tocsr(); A.data[:] = 1; g = np.maximum(1, np.asarray(A.sum(1)).ravel())[:, None]
    for _ in range(n): w = w * (1 - .6 * m) + (A @ w) / g * .6 * m
    return w
def jaw(v):                                                   # how much of a spot on the head goes with the jaw
    q = (v - head.O) / head.K; x, y, z = q.T; a = np.arctan2(x, -(y + .2)); zc, o = head.mouth(a); z2, o2 = head.mouth2(a); H = head.HINGE; deg = np.degrees(np.abs(a)); inside = ss((70 - deg) / 6)
    slit = ss((zc - z) / .5 + .5); th = np.degrees(np.arctan2(-(z - H[2]), -(y - H[1]))); corner = np.degrees(np.arctan2(3.85 + H[2] - 0., 2.9 + H[1])) ; behind = ss((th - corner + 2) / 34)
    w = slit * inside + behind * (1 - inside); t2 = ss((z2 - z) / .4 + .5) * ss((-np.degrees(a) - 48) / 14) * ss((-np.degrees(a) < 88) * 1.) ; w = np.maximum(w, t2 * np.maximum(.55, behind) * (z < z2 + .5)); w = np.where(y > 2.2, w * ss((4.4 - y) / 2.2), w)
    under = ss((-z - 9.2) / 5.2) * ss((y + 8.5) / 5.5); w = w * (1 - under); return np.clip(w, 0, 1) * (z > -17)
def head_weights(v, f):
    q = (v - head.O) / head.K; w = np.zeros((len(v), NB)); z, y = q[:, 2], q[:, 1]; n = ss((-z - 3.5 - .45 * np.maximum(0, -y)) / 7.5); c = ss((-z - 17) / 6.5); j = jaw(v) * (1 - c); w[:, ID['Chest']] = c; w[:, ID['Neck']] = (1 - c) * n * (1 - j); w[:, ID['Jaw']] = j; w[:, ID['Head']] = (1 - c) * (1 - n) * (1 - j); return w
def four(w): k = np.argsort(-w, 1)[:, :4]; kw = np.take_along_axis(w, k, 1); kw[kw < .012] = 0; return k, kw / kw.sum(1, keepdims=True)
def light(v, f, n):                                           # fewer triangles, the same shape
    me = bpy.data.meshes.new('m'); me.from_pydata(v.tolist(), [], f.tolist()); ob = bpy.data.objects.new('m', me); bpy.context.scene.collection.objects.link(ob); m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, n / len(f)); m.use_collapse_triangulate = True
    e = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); a = np.empty(len(e.vertices) * 3); e.vertices.foreach_get('co', a); e.calc_loop_triangles(); g = np.empty(len(e.loop_triangles) * 3, int); e.loop_triangles.foreach_get('vertices', g); bpy.data.objects.remove(ob); return a.reshape(-1, 3), g.reshape(-1, 3)
def sphere(c, r, d, n=10):                                    # round an eye, its pole where it looks
    u = np.linspace(0, np.pi, n); m = 2 * n; d = nz(d); e1 = nz(np.cross(d, V(0, 0, 1))); e2 = np.cross(d, e1); v = [c + d * r] + [c + r * (d * np.cos(a) + (e1 * np.cos(b) + e2 * np.sin(b)) * np.sin(a)) for a in u[1:-1] for b in np.arange(m) * 2 * np.pi / m] + [c - d * r]; f = [(0, 1 + (j + 1) % m, 1 + j) for j in range(m)]
    for i in range(n - 3): f += [t for j in range(m) for p, q, s, t_ in [(1 + i * m + j, 1 + i * m + (j + 1) % m, 1 + (i + 1) * m + (j + 1) % m, 1 + (i + 1) * m + j)] for t in ((p, q, s), (p, s, t_))]
    k = 1 + (n - 3) * m; f += [(k + j, k + (j + 1) % m, len(v) - 1) for j in range(m)]; v, f = np.array(v), np.array(f); nn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]); bad = np.einsum('ij,ij->i', nn, v[f].mean(1) - c) < 0; f[bad] = f[bad][:, ::-1]; return v, f
def pieces():
    bpy.ops.wm.read_factory_settings(use_empty=True); body.NAILS.clear(); F = {'head': head.build(.0024), 'hair': head.hair(.0032)}; F.update(body.skin()); F.update(body.shirt()); F.update(body.trousers()); F.update(body.shoes()); F.update(body.tie()); say('sculpted'); out = {}
    for n, (many, pic, room, chains, soft) in PIECE.items():
        v, f = F[n].mesh(); e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]]]); from scipy.sparse.csgraph import connected_components; nc, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(v),) * 2), directed=False); big = np.bincount(lab[f[:, 0]], minlength=nc); f = f[big[lab[f[:, 0]]] > .02 * len(f)]; u, r = np.unique(f, return_inverse=True); v, f = v[u], r.reshape(-1, 3)
        v, f = light(v, f, many); w = head_weights(v, f) if n == 'head' else weights(v, f, chains, soft); out[n] = dict(v=v, f=f, w=w, pic=pic, room=room)
    # teeth, each on its own side; eyes
    tv, tf, tw, tl = [], [], [], []; k = 0
    for q in head.teeth(F['head']):
        a, g = head.tooth(q); g = [(p[0], p[i], p[i + 1]) for p in g for i in range(1, len(p) - 1)]; tv.append(a); tf.append(np.array(g) + k); k += len(a); w = np.zeros((len(a), NB)); w[:, ID['Jaw' if q['low'] else 'Head']] = 1; tw.append(w)
        if q['which'] == 1 and q['low']: w[:] = 0; w[:, ID['Jaw']] = .6; w[:, ID['Head']] = .4
        tl.append(np.c_[np.full(len(a), q['deep']), (a - q['c']) @ q['R'][:, 2] / q['s'][2] * (1 if q['low'] else -1)])
    out['teeth'] = dict(v=np.concatenate(tv), f=np.concatenate(tf), w=np.concatenate(tw), pic=0, room=.55, info=np.concatenate(tl)); ev, ef, ew, ei = [], [], [], []; k = 0
    for i, e in enumerate(head.EYES):
        p, d = head.eye(e); a, g = sphere(head.P(*p), e['r'] * head.K, d if i != 2 else d); ev.append(a); ef.append(g + k); k += len(a); w = np.zeros((len(a), NB)); w[:, ID['Eye' + 'ABC'[i]]] = 1; ew.append(w); ei.append(np.full(len(a), i))
    out['eyes'] = dict(v=np.concatenate(ev), f=np.concatenate(ef), w=np.concatenate(ew), pic=0, room=1.3, info=np.concatenate(ei)); say({n: len(p['f']) for n, p in out.items()}, sum(len(p['f']) for p in out.values())); return F, out
def unwrap(out):                                              # flat, for the two pictures
    for pic in (0, 1):
        obs = []
        for n, p in out.items():
            if p['pic'] != pic: continue
            me = bpy.data.meshes.new(n); me.from_pydata(p['v'].tolist(), [], p['f'].tolist()); ob = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(ob); bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
            bpy.ops.uv.smart_project(angle_limit=np.radians(74 if n != 'teeth' else 60), island_margin=0., area_weight=.3, correct_aspect=True, scale_to_bounds=False); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode='OBJECT')
            uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2); t = uv[np.arange(len(uv)).reshape(-1, 3)]; au = np.abs(flat(t)).sum(); a3 = np.linalg.norm(np.cross(p['v'][p['f'][:, 1]] - p['v'][p['f'][:, 0]], p['v'][p['f'][:, 2]] - p['v'][p['f'][:, 0]]), axis=1).sum(); me.uv_layers.active.data.foreach_set('uv', (uv * np.sqrt(a3 / au) * p['room']).ravel()); obs.append((n, ob))
        bpy.ops.object.select_all(action='DESELECT')
        for _, ob in obs: ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0][1]; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=.0035, shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
        for n, ob in obs: me = ob.data; uv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get('uv', uv); out[n]['uv'] = uv.reshape(-1, 3, 2); bpy.data.objects.remove(ob)
        say('picture', pic, 'used', round(sum(np.abs(flat(out[n]['uv'])).sum() / 2 for n, _ in obs), 2))
if __name__ == '__main__':
    OUT, PICS = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); os.makedirs(OUT, exist_ok=True); F, out = pieces(); unwrap(out); import paint, pickle; pickle.dump(out, open(OUT + '/pieces.pkl', 'wb')); paint.all(F, out, PICS, OUT, int(os.environ.get('SIZE', '1024')), say)
    d = {}
    for n, p in out.items():
        k, kw = four(p['w'])
        for a, b in (('v', p['v']), ('f', p['f']), ('k', k), ('kw', kw), ('uv', p['uv']), ('n', p['n'])): d[n + '/' + a] = b
        d[n + '/pic'] = p['pic']
    np.savez(OUT + '/still.npz', **d); say('done')
