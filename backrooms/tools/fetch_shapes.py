# fetches shapes we uploaded as Roblox holds them and makes them ready for the game: the arches and columns (arches.py) into assets/Pool.rbxm, or what stands
# about in the street (street_shapes.py) into assets/Street.rbxm, or the places to find (finds_shapes.py) into assets/Finds.rbxm,
# or what people hold (things_shapes.py) into assets/Things.rbxm, or the doors (doors_shapes.py) into assets/Doors.rbxm, or the office (office_shapes.py) into assets/Office.rbxm.
# or the big sheets (sheets_shapes.py) into assets/Sheets.rbxm, or the television (telly_shapes.py) into assets/Telly.rbxm.
# python fetch_shapes.py [path to lune] [pool, street, finds, things, doors, office, sheets or telly]
import cloud, json, os, subprocess, sys
ids = json.load(open(os.path.join(cloud.HERE, 'assets/ids.json'))); what = sys.argv[2] if len(sys.argv) > 2 else 'pool'
st, res, logs, err, out = cloud.run('''
local m = game:GetService("InsertService"):LoadAsset(%d)
for _, d in m:GetDescendants() do if d:IsA("MeshPart") then print(d.Name, d.Size, d.MeshId, d.CFrame.Rotation == CFrame.identity) end end
return { BinaryOutput = game:GetService("SerializationService"):SerializeInstancesAsync({ m }) }
''' % ids[dict(office='bureau').get(what, what)], binary=True)
print(st, err, *logs, sep='\n'); raw = os.path.join(cloud.HERE, 'assets/%s_raw.rbxm' % what); open(raw, 'wb').write(out)
subprocess.run([sys.argv[1] if len(sys.argv) > 1 else 'lune', 'run', 'tools/%s_shapes.luau' % what], cwd=cloud.HERE, check=True); os.remove(raw)
