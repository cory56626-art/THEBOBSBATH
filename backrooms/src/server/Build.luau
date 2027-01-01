--!strict
-- Puts down the carpet and the ceiling of the whole place, one sheet of each for every piece.
-- Where there is a pool room instead there is neither, only its water; the street has a floor in strips and its own ceiling, far up; and there are floors with holes in them (Finds).
-- The walls and lamps are far too many for one screen: every device puts up the ones around itself (client Halls).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rooms = require(Shared:WaitForChild("Rooms"))
local paper = require(Shared:WaitForChild("Paper"))
local Tone = require(Shared:WaitForChild("Tone"))
local Pools = require(Shared:WaitForChild("Pools"))
local Street = require(Shared:WaitForChild("Street"))
local Finds = require(Shared:WaitForChild("Finds"))
local Office = require(Shared:WaitForChild("Office"))
local Stains = require(Shared:WaitForChild("Stains"))

local H, S = Rooms.height, Rooms.piece

local function sheet(parent: Instance, name: string, y: number, x: number, z: number, color: Color3, w: number?, d: number?, h: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(w or S, h or 1, d or S)
	p.Position = Vector3.new(x + (w or S) / 2, y, z + (d or S) / 2)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
-- the ceiling of a whole piece, y studs up.  What you see is one shape that has its picture in it (tools/sheets_shapes.py): nothing lies on anything, so nothing can show through.
-- Over it is a plain sheet of the same colour that keeps the light in.  damp: the rings are on something you can't see, a hair under it
local PANELS = ReplicatedStorage:WaitForChild("Bodies"):WaitForChild("Sheets"):WaitForChild("Panels") :: MeshPart
local function over(parent: Instance, y: number, x: number, z: number, tint: Color3, damp: boolean?)
	local top = sheet(parent, "Roof", y + 0.56, x, z, Tone("ceiling", tint))
	local p = PANELS:Clone()
	p.Name = "Ceiling"
	p.Position = Vector3.new(x + S / 2, y + p.Size.Y / 2, z + S / 2)
	p.Color = top.Color;
	(p:FindFirstChildOfClass("SurfaceAppearance") :: SurfaceAppearance).Color = tint
	p.Parent = parent
	if not damp then return end
	local d = sheet(parent, "Damp", y + 0.005, x, z, top.Color, nil, nil, 0.05)
	d.Transparency, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = 1, false, false, false, false
	paper(d, Enum.NormalId.Bottom, "damp", 48, 48, 1)
end
-- water is made of blocks of 4 studs; how full the top ones are says how high it stands
local function water()
	local terrain = workspace.Terrain
	terrain.WaterColor = Color3.fromRGB(98, 188, 186)
	terrain.WaterTransparency, terrain.WaterReflectance = 1, 0.22 -- it mirrors a tiled ceiling with lamps (Mood)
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

-- somebody was here before you (Stains)
local function blood(parent: Instance)
	for _, one in Stains.list() do
		local m = Instance.new("Model")
		m.Name = "Stain"
		for _, q in one.squares do
			local p = sheet(m, "Square", q[4] - 0.025, q[1] - q[3] / 2, q[2] - q[3] / 2, Color3.fromRGB(64, 18, 9):Lerp(Color3.fromRGB(40, 14, 7), q[5]), q[3], q[3], 0.05)
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		end
		m.Parent = parent
	end
end

return function(parent: Instance)
	water()
	blood(parent)
	for px = 0, Rooms.pieces - 1 do
		for pz = 0, Rooms.pieces - 1 do
			if Pools.of(px, pz) then continue end
			-- every pattern fits a piece a whole number of times, so it runs on from one sheet to the next
			for _, f in Street.floors(px, pz) or Finds.floors(px, pz) or Office.floors(px, pz) or { { px * S, pz * S, (px + 1) * S, (pz + 1) * S, "carpet", 4 } } do
				local deep = f.deep and -f.deep or 1
				local tint = f.tint and Color3.fromRGB(f.tint[1], f.tint[2], f.tint[3]) or Color3.new(1, 1, 1)
				local floor = sheet(parent, "Carpet", -deep / 2, f[1], f[2], Tone(f[5], tint), f[3] - f[1], f[4] - f[2], deep)
				paper(floor, Enum.NormalId.Top, f[5], f[6], f[6], 1).Color3 = tint
				-- the carpet goes on down the sides of a pit
				if f.deep then for _, n in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do paper(floor, n, f[5], f[6], f[6], 1).Color3 = tint:Lerp(Color3.new(0, 0, 0), 0.42) end end -- less light gets down there
				if f[5] ~= "concrete" and not f.plain then paper(floor, Enum.NormalId.Top, "stains", 36, 36, 2) end
			end
			if Street.of(px, pz) == "hall" then
				-- so high up that the lamps don't reach it
				over(parent, Street.top, px * S, pz * S, Color3.new(0.2, 0.18, 0.11))
				continue
			end
			local find = Finds.of(px, pz)
			if find and find.deep then sheet(parent, "Bottom", find.deep - 1, find.x, find.z, Color3.new(0, 0, 0), find.w, find.d) end -- nobody ever gets that far down
			-- the courtyard has a ceiling of its own, and takes up one side of its piece from end to end
			local from = find and find.hole and find.x + find.w or px * S
			if from == px * S then
				over(parent, H, px * S, pz * S, Office.of(px, pz) and Color3.fromRGB(Office.ceiling[1], Office.ceiling[2], Office.ceiling[3]) or Color3.new(1, 1, 1), true)
			else
				local ceiling = sheet(parent, "Ceiling", H + 0.5, from, pz * S, Tone("ceiling"), (px + 1) * S - from)
				paper(ceiling, Enum.NormalId.Bottom, "ceiling", 14.4, 14.4, 1)
				paper(ceiling, Enum.NormalId.Bottom, "damp", 48, 48, 2)
			end
		end
	end
end
