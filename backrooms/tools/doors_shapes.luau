-- lune run by tools/fetch_shapes.py : the doors (doors_shapes.py), made ready for the game.  What each part wears is in assets/doors.json
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local ids = serde.decode("json", fs.readFile("assets/ids.json"))
local want = serde.decode("json", fs.readFile("assets/doors.json"))
local BUMPS = { olive = "wall" } -- a picture that has another one's bumps
local E, V = roblox.Enum, roblox.Vector3
local function url(name) return roblox.Content.fromUri("rbxassetid://" .. ids[name]) end
local out = roblox.Instance.new("Folder")
out.Name = "Doors"
local raw = {}
for _, d in roblox.deserializeModel(fs.readFile("assets/doors_raw.rbxm"))[1]:GetDescendants() do if d:IsA("MeshPart") then raw[d.Name] = d end end
for name, w in want do
	local d, of = raw[w.of or name], want[w.of or name]
	assert(d, name .. " is missing")
	local size = V.new(of.size[1], of.size[2], of.size[3])
	local s = d.Size / size
	local big = math.max(size.X, size.Y, size.Z)
	for _, a in { "X", "Y", "Z" } do if size[a] > big * 0.05 then assert(math.abs(s[a] * (size.X == big and 1 / s.X or size.Y == big and 1 / s.Y or 1 / s.Z) - 1) < 0.03, name .. " is not the shape it was: " .. tostring(d.Size) .. " for " .. tostring(size)) end end
	local p = d:Clone()
	for _, c in p:GetChildren() do c:Destroy() end
	p.Name, p.Size, p.CFrame, p.Anchored = name, size, roblox.CFrame.new(), true
	local color = roblox.Color3.fromRGB(w.color[1], w.color[2], w.color[3])
	p.Color, p.Material = color, name == "Brass" and E.Material.Metal or E.Material.SmoothPlastic
	if w.pic ~= "" then
		p.TextureContent = url(w.pic)
		local a, b = roblox.Instance.new("SurfaceAppearance"), BUMPS[w.pic] or w.pic
		a.ColorMapContent, a.NormalMapContent, a.RoughnessMapContent = url(w.pic), url(b .. "_n"), url(b .. "_r")
		a.Color = color
		a.Parent = p
	end
	p.CollisionFidelity, p.RenderFidelity = E.CollisionFidelity.Box, E.RenderFidelity.Precise
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false -- what stops you is a plain block (client Hinges)
	p.PivotOffset = roblox.CFrame.new(-of.mid[1], -of.mid[2], -of.mid[3]) -- held by the middle of its foot
	p.Parent = out
	print(name, size, "scaled", 1 / s.X)
end
fs.writeFile("assets/Doors.rbxm", roblox.serializeModel({ out }))
