-- lune run tools/pack.luau <place.rbxl> <characters folder>
-- Puts the baked characters into the place's ServerStorage (folder "Characters") and sets what only a file can hold: the glow
-- masks (a running game may not write SurfaceAppearance.EmissiveMaskContent).
local fs, process, roblox = require("@lune/fs"), require("@lune/process"), require("@lune/roblox")
local place, folder = process.args[1], process.args[2]
local Characters = require("../src/ReplicatedStorage/Characters")
local game = roblox.deserializePlace(fs.readFile(place))
local storage = game:GetService("ServerStorage")
local out = roblox.Instance.new("Folder")
out.Name = "Characters"
local n = 0
for _, f in fs.readDir(folder) do
	if f:sub(-5) == ".rbxm" then
		for _, m in roblox.deserializeModel(fs.readFile(folder .. "/" .. f)) do
			local info = Characters.LIST[m.Name]
			assert(info, "no such character: " .. m.Name)
			for _, d in m:GetDescendants() do
				if d.ClassName == "SurfaceAppearance" then
					if info.glow then
						d.EmissiveMaskContent = roblox.Content.fromUri("rbxassetid://" .. info.glow.mask)
						d.EmissiveStrength = info.glow.strength
						d.EmissiveTint = roblox.Color3.fromHex(info.glow.tint)
					else
						d.EmissiveMaskContent = roblox.Content.none
					end
				end
			end
			m.Parent = out
			n += 1
		end
	end
end
local want = 0
for _ in Characters.LIST do want += 1 end
assert(n == want, ("%d characters baked, %d in the list"):format(n, want))
out.Parent = storage
fs.writeFile(place, roblox.serializePlace(game))
print(n .. " characters packed")
