-- lune run by tools/fetch_shapes.py : the shapes of the street and the house front (street_shapes.py), made ready for the game
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local ids = serde.decode("json", fs.readFile("assets/ids.json"))
local want = serde.decode("json", fs.readFile("assets/street.json"))
local E, V = roblox.Enum, roblox.Vector3
local WEARS = { Fridge = "enamel", LawnA = "turf", LawnB = "turf", LawnC = "turf" } -- the others are one colour (Street)
local SOLID = { Fridge = true, Block = true } -- the others are in nobody's way, or have something plainer that is (Street, guard)
local function url(name) return roblox.Content.fromUri("rbxassetid://" .. ids[name]) end
local out = roblox.Instance.new("Folder")
out.Name = "Street"
local n = 0
for _ in want do n += 1 end
for _, d in roblox.deserializeModel(fs.readFile("assets/street_raw.rbxm"))[1]:GetDescendants() do
	local w = d:IsA("MeshPart") and want[d.Name]
	if w then
		local size = V.new(w.size[1], w.size[2], w.size[3])
		local s = d.Size / size
		assert(math.abs(s.X - s.Y) < 0.03 * s.X and math.abs(s.X - s.Z) < 0.03 * s.X, d.Name .. " is not the shape it was: " .. tostring(d.Size) .. " for " .. tostring(size))
		local p = d:Clone()
		for _, c in p:GetChildren() do c:Destroy() end
		p.Size, p.CFrame, p.Anchored = size, roblox.CFrame.new(), true
		p.Color, p.Material = roblox.Color3.fromRGB(255, 255, 255), E.Material.SmoothPlastic
		local skin = WEARS[d.Name]
		if skin then
			p.TextureContent = url(skin)
			local a = roblox.Instance.new("SurfaceAppearance")
			a.ColorMapContent, a.NormalMapContent, a.RoughnessMapContent = url(skin), url(skin .. "_n"), url(skin .. "_r")
			a.Parent = p
		end
		p.CollisionFidelity, p.RenderFidelity = E.CollisionFidelity.Box, E.RenderFidelity.Precise
		p.CanCollide, p.CanTouch, p.CanQuery = SOLID[d.Name] == true, false, false
		p.Parent = out
		n -= 1
		print(d.Name, size, "scaled", 1 / s.X)
	end
end
assert(n == 0, "some are missing")
fs.writeFile("assets/Street.rbxm", roblox.serializeModel({ out }))
