# fetches Remainder's body as Roblox holds it, tidies it, and writes assets/Remainder.rbxm and assets/bones.json (where every bone rests)
import cloud, json, os, subprocess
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
''' % ids['body']
st, res, logs, err, out = cloud.run(SRC, binary=True)
print(st, err, len(out or b''), 'bytes'); d = json.loads(logs[0]); json.dump(d, open(os.path.join(cloud.HERE, 'assets/bones.json'), 'w'))
open(os.path.join(cloud.HERE, 'assets/raw.rbxm'), 'wb').write(out); print(len(d['bones']), 'bones, root', d['root'], d['rootcf'][:3], 'head at', [round(x, 3) for x in d['bones']['Head']['world'][:3]])
