# python papers.py : writes assets/Papers.rbxm, one Texture for every picture that has bumps (_n) and a matt picture (_r) in assets/ids.json.
# The game's own scripts may not put those on something, only copy a Texture that has them already.  Roblox writes the file, so nothing gets lost in it
import cloud, json, os
ids = json.load(open(os.path.join(cloud.HERE, 'assets/ids.json')))
SAME = dict(mustard='carpet', beige='carpet', olive='wall')                                     # a picture that has another one's bumps
names = [k for k in ids if (k + '_n' in ids or k in SAME) and not k.startswith('still_')]      # (the Still Life has his on his body: tidy.luau)
st, res, logs, err, out = cloud.run('''
local f = Instance.new("Folder")
f.Name = "Papers"
for _, q in { %s } do
	local t = Instance.new("Texture")
	t.Name = q[1]
	t.Texture = "rbxassetid://" .. q[2]
	t.NormalMapContent, t.RoughnessMapContent = Content.fromUri("rbxassetid://" .. q[3]), Content.fromUri("rbxassetid://" .. q[4])
	t.Parent = f
end
return { BinaryOutput = game:GetService("SerializationService"):SerializeInstancesAsync({ f }) }
''' % ', '.join('{ "%s", "%d", "%d", "%d" }' % (k, ids[k], ids[SAME.get(k, k) + '_n'], ids[SAME.get(k, k) + '_r']) for k in names), binary=True)
print(st, err, *logs, names)
open(os.path.join(cloud.HERE, 'assets/Papers.rbxm'), 'wb').write(out)
