--!strict
-- Puts the yellow rooms up: walls, skirting, carpet, ceiling, lamps.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Rooms = require(Shared:WaitForChild("Rooms"))
local Assets = require(Shared:WaitForChild("Assets"))

local H = Rooms.height

local function part(parent: Instance, name: string, size: Vector3, at: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = at
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function paper(p: BasePart, face: Enum.NormalId, id: number, u: number, v: number, layer: number)
	local t = Instance.new("Texture")
	t.Face = face
	t.Texture = "rbxassetid://" .. id
	t.StudsPerTileU, t.StudsPerTileV = u, v
	t.ZIndex = layer
	t.Parent = p
end

return function(parent: Instance)
	local W, D = Rooms.width, Rooms.depth
	local yellow, trim = Color3.fromRGB(203, 182, 110), Color3.fromRGB(187, 170, 120)
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	local function wall(b: { number }, kind: string)
		local sx, sz = b[3] - b[1], b[4] - b[2]
		local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
		local w = part(walls, kind, Vector3.new(sx, H, sz), Vector3.new(cx, H / 2, cz), yellow)
		for _, f in { { Enum.NormalId.Front, sx }, { Enum.NormalId.Back, sx }, { Enum.NormalId.Left, sz }, { Enum.NormalId.Right, sz } } do
			paper(w, f[1] :: Enum.NormalId, Assets.wall, 3, 3, 1)
			if f[2] :: number > 1.2 then paper(w, f[1] :: Enum.NormalId, Assets.grime, 12, H, 2) end
		end
		local s = part(walls, "Skirting", Vector3.new(sx + 0.072, 0.33, sz + 0.072), Vector3.new(cx, 0.165, cz), trim)
		s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = false, false, false, false
	end
	for _, b in Rooms.walls do wall(b, "Wall") end
	for _, b in Rooms.pillars do wall(b, "Pillar") end
	walls.Parent = parent

	-- both a little bigger than the rooms, and a whole number of ceiling panels, so the lamps sit exactly in the grid
	local floor = part(parent, "Carpet", Vector3.new(W + 12, 1, D + 12), Vector3.new(W / 2, -0.5, D / 2), Color3.fromRGB(137, 119, 82))
	paper(floor, Enum.NormalId.Top, Assets.carpet, 4, 4, 1)
	paper(floor, Enum.NormalId.Top, Assets.stains, 33, 33, 2)
	local ceiling = part(parent, "Ceiling", Vector3.new(176.4, 1, 147.6), Vector3.new(84.6, H + 0.5, 72), Color3.fromRGB(203, 192, 160))
	paper(ceiling, Enum.NormalId.Bottom, Assets.ceiling, 14.4, 14.4, 1)

	local lamps = Instance.new("Folder")
	lamps.Name = "Lamps"
	for _, l in Rooms.lamps do
		local lit = l[3] > 0
		local p = part(lamps, lit and (l[3] == 2 and "Flicker" or "Lit") or "Dead", Vector3.new(3.42, 0.12, 1.62), Vector3.new(l[1], H - 0.03, l[2]), lit and Color3.fromRGB(255, 244, 214) or Color3.fromRGB(128, 118, 92))
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		if lit then
			p.Material = Enum.Material.Neon
			local s = Instance.new("SurfaceLight")
			s.Name = "Glow"
			s.Face = Enum.NormalId.Bottom
			s.Color = Color3.fromRGB(255, 229, 146)
			s.Angle, s.Range, s.Brightness = 160, 30, 0.6
			s.Enabled, s.Shadows = false, false
			s.Parent = p
		end
	end
	lamps.Parent = parent
end
