--!strict
-- Puts down the carpet and the ceiling of the whole place, one sheet of each for every piece.
-- The walls and lamps are far too many for one screen: every device puts up the ones around itself (client Halls).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Rooms = require(Shared:WaitForChild("Rooms"))
local Assets = require(Shared:WaitForChild("Assets"))

local H, S = Rooms.height, Rooms.piece

local function sheet(parent: Instance, name: string, y: number, x: number, z: number, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(S, 1, S)
	p.Position = Vector3.new(x + S / 2, y, z + S / 2)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function paper(p: BasePart, face: Enum.NormalId, id: number, size: number, layer: number)
	local t = Instance.new("Texture")
	t.Face = face
	t.Texture = "rbxassetid://" .. id
	t.StudsPerTileU, t.StudsPerTileV = size, size
	t.ZIndex = layer
	t.Parent = p
end

return function(parent: Instance)
	for px = 0, Rooms.pieces - 1 do
		for pz = 0, Rooms.pieces - 1 do
			-- every pattern fits a piece a whole number of times, so it runs on from one sheet to the next
			local floor = sheet(parent, "Carpet", -0.5, px * S, pz * S, Color3.fromRGB(137, 119, 82))
			paper(floor, Enum.NormalId.Top, Assets.carpet, 4, 1)
			paper(floor, Enum.NormalId.Top, Assets.stains, 36, 2)
			paper(sheet(parent, "Ceiling", H + 0.5, px * S, pz * S, Color3.fromRGB(203, 192, 160)), Enum.NormalId.Bottom, Assets.ceiling, 14.4, 1)
		end
	end
end
