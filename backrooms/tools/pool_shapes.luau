-- lune run by tools/fetch_shapes.py : the raw arches and columns, made ready for the game
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local ids = require("@lune/serde").decode("json", fs.readFile("assets/ids.json"))
local E, V = roblox.Enum, roblox.Vector3
local EDGE, BED = 0.1, -4.2 -- the same as in arches.py
local SIZE = { Arch3 = V.new(6.2, 3.1, 5.9), Arch6 = V.new(12.2, 6.1, 5.9), Arch9 = V.new(18.2, 9.1, 5.9), Rib9 = V.new(18.2, 9.1, 1.5), Column12 = V.new(2.7, 16.2, 2.7), Column18 = V.new(2.7, 22.2, 2.7), Column27 = V.new(2.7, 31.2, 2.7) }
local out = roblox.Instance.new("Folder")
out.Name = "Pool"
for _, d in roblox.deserializeModel(fs.readFile("assets/pool_raw.rbxm"))[1]:GetDescendants() do
	local want = d:IsA("MeshPart") and SIZE[d.Name]
	if want then
		local s = d.Size / want
		assert(math.abs(s.X - s.Y) < 0.01 * s.X and math.abs(s.X - s.Z) < 0.01 * s.X, d.Name .. " is lying on its side: " .. tostring(d.Size))
		local p = d:Clone()
		for _, c in p:GetChildren() do c:Destroy() end
		p.Size, p.CFrame, p.Anchored = want, roblox.CFrame.new(), true
		p.Color, p.Material = roblox.Color3.fromRGB(255, 255, 255), E.Material.SmoothPlastic
		p.TextureContent = roblox.Content.fromUri("rbxassetid://" .. ids.tile) -- not TextureID: lune does not write that into the file
		-- and how the tiles stand and shine
		local skin = roblox.Instance.new("SurfaceAppearance")
		skin.ColorMapContent, skin.NormalMapContent, skin.RoughnessMapContent = p.TextureContent, roblox.Content.fromUri("rbxassetid://" .. ids.tile_n), roblox.Content.fromUri("rbxassetid://" .. ids.tile_r)
		skin.Parent = p
		p.CollisionFidelity, p.RenderFidelity = E.CollisionFidelity.Box, E.RenderFidelity.Precise
		p.CanCollide, p.CanTouch, p.CanQuery = p.Name:sub(1, 6) == "Column", false, false
		p.Parent = out
		print(p.Name, want, "scaled", 1 / s.X)
	end
end
assert(#out:GetChildren() == 7, "some are missing")
fs.writeFile("assets/Pool.rbxm", roblox.serializeModel({ out }))
for _, p in roblox.deserializeModel(fs.readFile("assets/Pool.rbxm"))[1]:GetChildren() do assert(p.TextureContent.Uri == "rbxassetid://" .. ids.tile, p.Name .. " has no tiles on it") end
