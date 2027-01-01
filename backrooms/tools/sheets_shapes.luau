-- lune run by tools/fetch_shapes.py : the big sheets (sheets_shapes.py), made ready for the game
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local ids = serde.decode("json", fs.readFile("assets/ids.json"))
local function url(name) return roblox.Content.fromUri("rbxassetid://" .. ids[name]) end
local out = roblox.Instance.new("Folder")
out.Name = "Sheets"
for _, d in roblox.deserializeModel(fs.readFile("assets/sheets_raw.rbxm"))[1]:GetDescendants() do
	if not d:IsA("MeshPart") then continue end
	assert(d.Name == "Panels" and math.abs(d.Size.X / d.Size.Z - 1) < 0.001, d.Name .. " is not the shape it was: " .. tostring(d.Size))
	local p = d:Clone()
	for _, c in p:GetChildren() do c:Destroy() end
	p.Size, p.CFrame, p.Anchored = roblox.Vector3.new(144, 0.05, 144), roblox.CFrame.new(), true
	p.Color, p.Material = roblox.Color3.fromRGB(227, 221, 200), roblox.Enum.Material.SmoothPlastic
	p.TextureContent = url("ceiling")
	local a = roblox.Instance.new("SurfaceAppearance")
	a.ColorMapContent, a.NormalMapContent, a.RoughnessMapContent = url("ceiling"), url("ceiling_n"), url("ceiling_r")
	a.Color = roblox.Color3.new(1, 1, 1)
	a.Parent = p
	p.CollisionFidelity, p.RenderFidelity = roblox.Enum.CollisionFidelity.Box, roblox.Enum.RenderFidelity.Precise
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false -- the sheet over it does all that (server Build)
	p.Parent = out
	print(d.Name, d.Size, "scaled", 144 / d.Size.X)
end
assert(#out:GetChildren() == 1, "one sheet, not " .. #out:GetChildren())
fs.writeFile("assets/Sheets.rbxm", roblox.serializeModel({ out }))
