# fetches a body as Roblox holds it, and writes down where every bone of it rests.  Then lune run tools/tidy.luau makes it ready for the game
# python tools/body.py: Remainder's (assets/bones.json), python tools/body.py still: the Still Life's (assets/still_bones.json)
import cloud, json, os, sys
WHAT = sys.argv[1] if len(sys.argv) > 1 else 'body'; P = '' if WHAT == 'body' else WHAT + '_'
ids = json.load(open(os.path.join(cloud.HERE, 'assets/ids.json')))
SRC = '''
local m = game:GetService("InsertService"):LoadAsset(%d):GetChildren()[1]
for _, d in m:GetDescendants() do if d.Name == "InitialPoses" or d:IsA("AnimationController") then d:Destroy() end end
local at = {}
for _, d in m:GetDescendants() do if d:IsA("Bone") then at[d.Name] = { parent = d.Parent.Name, cf = { d.CFrame:GetComponents() }, world = { d.WorldCFrame:GetComponents() } } end end
local motors = {}
for _, d in m:GetDescendants() do if d:IsA("Motor6D") then motors[d.Part1.Name] = { d.C0:GetComponents() } end end
local root = m:FindFirstChild("RootPart", true)
print(game:GetService("HttpService"):JSONEncode({ bones = at, motors = motors, root = { root.Size.X, root.Size.Y, root.Size.Z }, rootcf = { root.CFrame:GetComponents() } }))
local ok, b = pcall(function() return game:GetService("SerializationService"):SerializeInstancesAsync({ m }) end)
if not ok then error(b) end
return { BinaryOutput = b }
''' % ids[WHAT]
st, res, logs, err, out = cloud.run(SRC, binary=True)
print(st, err, len(out or b''), 'bytes'); d = json.loads(logs[0]); json.dump(d, open(os.path.join(cloud.HERE, 'assets/%sbones.json' % P), 'w'))
open(os.path.join(cloud.HERE, 'assets/%sraw.rbxm' % P), 'wb').write(out); print(len(d['bones']), 'bones, root', d['root'], d['rootcf'][:3], 'head at', [round(x, 3) for x in d['bones']['Head']['world'][:3]])
