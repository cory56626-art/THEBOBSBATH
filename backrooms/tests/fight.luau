-- part of tests/fight.py, run on Roblox's own machines: puts up the whole map with the game's own code and writes down every flat thing in it
local SSS, RS, SP = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer")
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
local Halls = require(SP.StarterPlayerScripts.Client.Halls)
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)
local PX0, PX1 = FROM, TO
for x = PX0 * 144 + 6, PX1 * 144 - 6, 24 do for z = 6, 1434, 24 do Halls.step(0, x, z, 0, 0, true) end end
local pics, n, out = {}, 0, {}
local SIDES = { Right = 1, Top = 2, Back = 3, Left = 4, Bottom = 5, Front = 6 }
for _, p in rooms:GetDescendants() do
	if not p:IsA("BasePart") then continue end
	if p:IsA("MeshPart") and p.Name ~= "Ceiling" then continue end
	if p:IsA("Part") and p.Shape ~= Enum.PartType.Block then continue end
	local t, any = { "-", "-", "-", "-", "-", "-" }, p.Transparency < 1
	for _, c in p:GetChildren() do
		if c:IsA("Texture") then
			if not pics[c.Texture] then n += 1 pics[c.Texture] = n end
			local s = SIDES[c.Face.Name]
			if t[s] == "-" or c.ZIndex == 1 then t[s] = pics[c.Texture] .. ":" .. c.Color3:ToHex() end
			any = true
		elseif c:IsA("SurfaceGui") then t[SIDES[c.Face.Name]] = "gui" any = true end
	end
	if not any then continue end
	local c, w = { p.CFrame:GetComponents() }, {}
	for i, v in c do w[i] = string.format(i < 4 and "%.4f" or "%.5f", v) end
	table.insert(out, table.concat({ p.Name, p.Parent.Name, table.concat(w, ","), string.format("%.4f,%.4f,%.4f", p.Size.X, p.Size.Y, p.Size.Z), string.format("%.2f", p.Transparency), p.Color:ToHex(), table.concat(t, ",") }, "|"))
end
for k, v in pics do table.insert(out, "PIC|" .. v .. "|" .. k) end
return { BinaryOutput = buffer.fromstring(table.concat(out, "\n")) }
