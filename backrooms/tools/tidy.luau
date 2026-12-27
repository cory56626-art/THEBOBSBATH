-- lune run tools/tidy.luau : the raw body, made ready for the game
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local m = roblox.deserializeModel(fs.readFile("assets/raw.rbxm"))[1]
local parts = 0
local ids = require("@lune/serde").decode("json", fs.readFile("assets/ids.json"))
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") then
		d.CanCollide, d.CanTouch, d.CanQuery, d.Massless, d.Anchored = false, false, false, true, d.Name == "RootPart"
		d.CastShadow = true
	end
	if d:IsA("MeshPart") then
		parts += 1
		d.Color = roblox.Color3.fromRGB(7, 7, 7)
		d.Material = roblox.Enum.Material.SmoothPlastic
		d.RenderFidelity = roblox.Enum.RenderFidelity.Precise
		d.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
		-- skin that doesn't shine under the lamps: he stays black
		local skin = roblox.Instance.new("SurfaceAppearance")
		skin.RoughnessMap = "rbxassetid://" .. ids.rough
		skin.Parent = d
	end
end
m.Name = "Remainder"
fs.writeFile("assets/Remainder.rbxm", roblox.serializeModel({ m }))
print(parts, "parts tidied")
for _, c in m:GetChildren() do print(c.ClassName, c.Name) end
