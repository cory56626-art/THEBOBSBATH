# is everything we modelled the right way round on Roblox?  It turns what it is given half round, and for two weeks every door hung on its knob and the flashlight
# pointed at whoever held it.  Rays on Roblox's own servers against the same rays here.   python tests/way.py [VERSION]   (needs numpy)
import json, os, subprocess, sys, tempfile; import numpy as np
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(HERE, 'tools')); import cloud
A = np.array; S = {}
with tempfile.TemporaryDirectory() as tmp:
    for f in ('doors', 'things', 'street', 'finds'):
        if f in ('street', 'finds'): js = os.path.join(HERE, 'assets/%s.json' % f)
        else:
            js = os.path.join(tmp, f + '.json'); subprocess.run([sys.executable, f + '_shapes.py', os.path.join(tmp, f + '.glb'), js], cwd=os.path.join(HERE, 'tools'), check=True, stdout=subprocess.DEVNULL)
        for k, v in json.load(open(js)).items():
            if 'p' in v: P = A(v['p'], float).reshape(-1, 3); S[f, k] = P, A(v['i']).reshape(-1, 3), A(v['size'])
CODE = '''
local out = {}
for _, q in game:GetService("ReplicatedStorage").Bodies:GetDescendants() do
	if not q:IsA("MeshPart") or not q.Parent:IsA("Folder") then continue end
	local p = q:Clone()
	p.Anchored, p.CanCollide, p.CanQuery, p.PivotOffset, p.CFrame = true, true, true, CFrame.new(), CFrame.new(0, 500, 0)
	p.Parent = workspace
	local s, t = p.Size, {}
	for a = 1, 2 do for i = -4, 4 do for j = -4, 4 do
		local r = a == 1 and workspace:Raycast(Vector3.new(i / 9 * s.X, 500 + s.Y, j / 9 * s.Z), Vector3.new(0, -s.Y * 2, 0)) or a == 2 and workspace:Raycast(Vector3.new(i / 9 * s.X, 500 + j / 9 * s.Y, s.Z), Vector3.new(0, 0, -s.Z * 2))
		table.insert(t, r and string.format("%.2f", a == 1 and (r.Position.Y - 500) / s.Y or r.Position.Z / s.Z) or "9")
	end end end
	table.insert(out, q.Parent.Name:lower() .. " " .. q.Name .. " " .. table.concat(t, ","))
	p:Destroy()
end
return { BinaryOutput = buffer.fromstring(table.concat(out, ";")) }
'''
def hits(P, I, s, ax):                                             # 9 x 9 rays along ax: the highest and the lowest thing each of them meets
    u, v = [a for a in range(3) if a != ax]; g = np.arange(-4, 5) / 9; o = A([(i * s[u], j * s[v]) for i in g for j in g]); a, b, c = P[I[:, 0]], P[I[:, 1]], P[I[:, 2]]
    d = (b[:, u] - a[:, u]) * (c[:, v] - a[:, v]) - (b[:, v] - a[:, v]) * (c[:, u] - a[:, u]); ok = abs(d) > 1e-12; d = np.where(ok, d, 1); x, y = o[:, :1] - a[:, u], o[:, 1:] - a[:, v]
    k = (x * (c[:, v] - a[:, v]) - y * (c[:, u] - a[:, u])) / d; t = ((b[:, u] - a[:, u]) * y - (b[:, v] - a[:, v]) * x) / d; h = ok & (k >= -1e-6) & (t >= -1e-6) & (k + t <= 1 + 1e-6)
    z = (a[:, ax] + k * (b[:, ax] - a[:, ax]) + t * (c[:, ax] - a[:, ax])) / s[ax]; any_ = h.any(1)
    return [np.where(any_, w, 9).reshape(9, 9) for w in (np.where(h, z, -9).max(1), np.where(h, z, 9).min(1))]
def rays(P, I, s):                                                 # the same rays as on Roblox, for the shape as it is and for each way of getting it wrong
    top, _ = hits(P, I, s, 1); hi, lo = hits(P, I, s, 2); neg = lambda w: np.where(w == 9, 9, -w); cat = lambda p, q: np.r_[p.reshape(-1), q.reshape(-1)]
    return (('right', cat(top, hi)), ('TURNED', cat(top[::-1, ::-1], neg(lo)[::-1])), ('MIRRORED', cat(top[::-1], hi[::-1])), ('MIRRORED', cat(top[:, ::-1], neg(lo))))
if __name__ == '__main__':
    st, _, _, err, out = cloud.run(CODE, int(sys.argv[1]) if len(sys.argv) > 1 else None, binary=True); assert st == 'COMPLETE', err; bad = n = 0
    for l in out.decode().split(';'):
        f, name, t = l.split(' '); r = A([float(x) for x in t.split(',')]); q = S.get((f, name))
        if q is None: continue                                       # the same shape in another colour
        off = {}
        for way, e in rays(*q): off[way] = min(off.get(way, 9), np.where((e == 9) | (r == 9), 0, abs(e - r)).mean() + ((e == 9) != (r == 9)).mean() / 2)
        n += 1
        if min(off.values()) > .25: continue                         # panes of glass: a ray can't tell
        if off['right'] > min(off.values()) + .012: bad += 1; print('WRONG ', f, name, {k: round(float(v), 3) for k, v in off.items()})
    print('wrong', bad, 'of', n); sys.exit(bad > 0)
