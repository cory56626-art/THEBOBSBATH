-- lune run by tools/fetch_shapes.py : the furniture of the office (office_shapes.py), made ready for the game.  All of it wears one picture (office_textures.py)
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local ids = serde.decode("json", fs.readFile("assets/ids.json"))
local want = serde.decode("json", fs.readFile("assets/office.json"))
local E, V = roblox.Enum, roblox.Vector3
local out = roblox.Instance.new("Folder")
out.Name = "Office"
local raw = {}
for _, d in roblox.deserializeModel(fs.readFile("assets/office_raw.rbxm"))[1]:GetDescendants() do if d:IsA("MeshPart") then raw[d.Name] = d end end
for name, w in want do
	local d = raw[name]
	assert(d, name .. " is missing")
	local size = V.new(w.size[1], w.size[2], w.size[3])
	local s = d.Size / size
	local big = math.max(size.X, size.Y, size.Z)
	for _, a in { "X", "Y", "Z" } do if size[a] > big * 0.05 then assert(math.abs(s[a] * (size.X == big and 1 / s.X or size.Y == big and 1 / s.Y or 1 / s.Z) - 1) < 0.03, name .. " is not the shape it was: " .. tostring(d.Size) .. " for " .. tostring(size)) end end
	local p = d:Clone()
	for _, c in p:GetChildren() do c:Destroy() end
	p.Name, p.Size, p.CFrame, p.Anchored = name, size, roblox.CFrame.new(), true
	p.Color, p.Material = roblox.Color3.new(1, 1, 1), E.Material.SmoothPlastic
	p.TextureContent = roblox.Content.fromUri("rbxassetid://" .. ids.office)
	p.CollisionFidelity, p.RenderFidelity = E.CollisionFidelity.Box, E.RenderFidelity.Precise
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false -- what stops you is plainer than they are (Office, guard)
	p.Parent = out
	print(name, size, "scaled", 1 / s.X)
end
fs.writeFile("assets/Office.rbxm", roblox.serializeModel({ out }))
