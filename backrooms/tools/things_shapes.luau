-- lune run by tools/fetch_shapes.py : small things (things_shapes.py), made ready for the game
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local want = serde.decode("json", fs.readFile("assets/things.json"))
local E, V, RGB = roblox.Enum, roblox.Vector3, roblox.Color3.fromRGB
local LOOK = { Torch = { RGB(30, 30, 32), E.Material.Metal } }
local out = roblox.Instance.new("Folder")
out.Name = "Things"
local n = 0
for _ in want do n += 1 end
for _, d in roblox.deserializeModel(fs.readFile("assets/things_raw.rbxm"))[1]:GetDescendants() do
	local w = d:IsA("MeshPart") and want[d.Name]
	if w then
		local size = V.new(w.size[1], w.size[2], w.size[3])
		local s = d.Size / size
		assert(math.abs(s.X - s.Y) < 0.03 * s.X and math.abs(s.X - s.Z) < 0.03 * s.X, d.Name .. " is not the shape it was: " .. tostring(d.Size) .. " for " .. tostring(size))
		local p = d:Clone()
		for _, c in p:GetChildren() do c:Destroy() end
		p.Size, p.CFrame, p.Anchored = size, roblox.CFrame.new(), true
		p.Color, p.Material = LOOK[d.Name][1], LOOK[d.Name][2]
		p.CollisionFidelity, p.RenderFidelity = E.CollisionFidelity.Box, E.RenderFidelity.Precise
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.PivotOffset = roblox.CFrame.new(-w.mid[1], -w.mid[2], -w.mid[3]) -- held by where the hand is
		p.Parent = out
		n -= 1
		print(d.Name, size, "scaled", 1 / s.X)
	end
end
assert(n == 0, "some are missing")
fs.writeFile("assets/Things.rbxm", roblox.serializeModel({ out }))
