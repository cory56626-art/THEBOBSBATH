--!strict
-- Puts down the carpet and the ceiling of the whole place, one sheet of each for every piece.
-- Where there is a pool room instead there is neither, only its water.
-- The walls and lamps are far too many for one screen: every device puts up the ones around itself (client Halls).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Rooms = require(Shared:WaitForChild("Rooms"))
local Assets = require(Shared:WaitForChild("Assets"))
local Pools = require(Shared:WaitForChild("Pools"))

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

-- water is made of blocks of 4 studs; how full the top ones are says how high it stands
local function water()
	local terrain = workspace.Terrain
	terrain.WaterColor = Color3.fromRGB(98, 188, 186)
	terrain.WaterTransparency, terrain.WaterReflectance = 0.86, 0.22 -- it mirrors a tiled ceiling with lamps (Mood)
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.035, 6
	for _, b in Pools.fill() do
		local lo = Vector3.new(b[1] // 4 * 4, b[2] // 4 * 4, b[3] // 4 * 4)
		local hi = Vector3.new(-(-b[4] // 4) * 4, -(-b[5] // 4) * 4, -(-b[6] // 4) * 4)
		local nx, ny, nz = (hi.X - lo.X) / 4, (hi.Y - lo.Y) / 4, (hi.Z - lo.Z) / 4
		local kind, full = table.create(nx), table.create(nx)
		for x = 1, nx do
			kind[x], full[x] = table.create(ny), table.create(ny)
			for y = 1, ny do
				kind[x][y] = table.create(nz, Enum.Material.Water)
				full[x][y] = table.create(nz, math.clamp((b[5] - lo.Y) / 4 - y + 1, 0, 1))
			end
		end
		terrain:WriteVoxels(Region3.new(lo, hi), 4, kind, full)
	end
end

return function(parent: Instance)
	water()
	for px = 0, Rooms.pieces - 1 do
		for pz = 0, Rooms.pieces - 1 do
			if Pools.of(px, pz) then continue end
			-- every pattern fits a piece a whole number of times, so it runs on from one sheet to the next
			local floor = sheet(parent, "Carpet", -0.5, px * S, pz * S, Color3.fromRGB(137, 119, 82))
			paper(floor, Enum.NormalId.Top, Assets.carpet, 4, 1)
			paper(floor, Enum.NormalId.Top, Assets.stains, 36, 2)
			paper(sheet(parent, "Ceiling", H + 0.5, px * S, pz * S, Color3.fromRGB(203, 192, 160)), Enum.NormalId.Bottom, Assets.ceiling, 14.4, 1)
		end
	end
end
