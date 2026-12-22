"""Pull the public-domain (CC0) Blender Studio base meshes out of the bundle as plain arrays."""
import bpy, sys, numpy as np
src, out = sys.argv[-2:]
bpy.ops.wm.open_mainfile(filepath=src)
def grab(name):
    o = bpy.data.objects[name]; m = o.data; M = np.array(o.matrix_world)
    v = np.empty(len(m.vertices)*3); m.vertices.foreach_get('co', v); v = v.reshape(-1,3)
    v = v @ M[:3,:3].T + M[:3,3]
    ls = np.empty(len(m.polygons), int); m.polygons.foreach_get('loop_start', ls)
    lt = np.empty(len(m.polygons), int); m.polygons.foreach_get('loop_total', lt)
    li = np.empty(len(m.loops), int); m.loops.foreach_get('vertex_index', li)
    f = [li[a:a+n].tolist() for a, n in zip(ls, lt)]
    quads = np.array([q if len(q)==4 else q+[q[0]]*(4-len(q)) if len(q)<4 else q[:4] for q in f])
    fs = None
    a = m.attributes.get('.sculpt_face_set')
    if a: fs = np.empty(len(m.polygons), int); a.data.foreach_get('value', fs)
    return v, quads, fs, max(lt)
d = {}
for key, name in dict(body='GEO-body_male_stylized', eyeL='GEO-body_male_stylized.eye.L', eyeR='GEO-body_male_stylized.eye.R',
                      real='GEO-body_male_realistic', head='GEO-head_stylized', headr='GEO-head_animation_realistic',
                      skull='Skull - Realistic').items():
    v, q, fs, mx = grab(name)
    d[key+'_v'] = v; d[key+'_f'] = q
    if fs is not None: d[key+'_fs'] = fs
    print(key, v.shape, q.shape, 'faceset' if fs is not None else '', mx, v.min(0).round(3), v.max(0).round(3))
np.savez_compressed(out, **d)
