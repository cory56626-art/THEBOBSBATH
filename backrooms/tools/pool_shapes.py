# fetches the arches and columns (arches.py) as Roblox holds them and writes assets/Pool.rbxm, ready for the game.  python pool_shapes.py [path to lune]
import cloud, json, os, subprocess, sys
ids = json.load(open(os.path.join(cloud.HERE, 'assets/ids.json')))
st, res, logs, err, out = cloud.run('''
local m = game:GetService("InsertService"):LoadAsset(%d)
for _, d in m:GetDescendants() do if d:IsA("MeshPart") then print(d.Name, d.Size, d.MeshId, d.CFrame.Rotation == CFrame.identity) end end
return { BinaryOutput = game:GetService("SerializationService"):SerializeInstancesAsync({ m }) }
''' % ids['pool'], binary=True)
print(st, err, *logs, sep='\n'); raw = os.path.join(cloud.HERE, 'assets/pool_raw.rbxm'); open(raw, 'wb').write(out)
subprocess.run([sys.argv[1] if len(sys.argv) > 1 else 'lune', 'run', 'tools/pool_shapes.luau'], cwd=cloud.HERE, check=True); os.remove(raw)
