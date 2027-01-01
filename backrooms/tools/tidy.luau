-- lune run tools/tidy.luau [still] : a raw body (tools/body.py), made ready for the game
local fs, roblox, process = require("@lune/fs"), require("@lune/roblox"), require("@lune/process")
local still = process.args[1] == "still"
local m = roblox.deserializeModel(fs.readFile(still and "assets/still_raw.rbxm" or "assets/raw.rbxm"))[1]
local parts = 0
local ids = require("@lune/serde").decode("json", fs.readFile("assets/ids.json"))
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") then
		d.CanCollide, d.CanTouch, d.CanQuery, d.Massless, d.Anchored = false, false, false, true, d.Name == "RootPart"
		d.CastShadow = true
	end
	if d:IsA("MeshPart") then
		parts += 1
		d.RenderFidelity = roblox.Enum.RenderFidelity.Precise
		d.CollisionFidelity = roblox.Enum.CollisionFidelity.Box
		d.Material = roblox.Enum.Material.SmoothPlastic
		for _, c in d:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
		local skin = roblox.Instance.new("SurfaceAppearance")
		if still then
			local of = "still_" .. d.Name:match("^Skin_(%a+)$"):lower()
			d.Color = roblox.Color3.new(1, 1, 1)
			skin.ColorMap, skin.NormalMap, skin.RoughnessMap = "rbxassetid://" .. ids[of], "rbxassetid://" .. ids[of .. "_n"], "rbxassetid://" .. ids[of .. "_r"]
		else
			-- skin that doesn't shine under the lamps: he stays black
			d.Color = roblox.Color3.fromRGB(7, 7, 7)
			skin.RoughnessMap = "rbxassetid://" .. ids.rough
		end
		skin.Parent = d
	end
end
m.Name = still and "Still" or "Remainder"
fs.writeFile(still and "assets/Still.rbxm" or "assets/Remainder.rbxm", roblox.serializeModel({ m }))
print(parts, "parts tidied")
for _, c in m:GetChildren() do print(c.ClassName, c.Name) end
