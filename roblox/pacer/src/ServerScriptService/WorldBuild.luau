-- Builds Level 1 out of parts from the generated layout (Level.generate). The floor's top is y = 0 and cell (x, z)
-- covers [x * CELL, (x + 1) * CELL) on both axes, so the parts line up exactly with the grid the AI uses.
--   WorldBuild.build(data, C) -> { folder, cabinets = { [idx] = cabinet }, lights = { panel } }
-- cabinet = { model, door, hinge, closedCF, openCF, inside: CFrame, out: CFrame, data, occupant }

local WorldBuild = {}

local WALL = Color3.fromRGB(196, 174, 98) -- yellow, carpet-like: the same stuff the Pacer is made of
local WALL_LOW = Color3.fromRGB(150, 128, 70)
local FLOOR = Color3.fromRGB(112, 104, 88)
local CEILING = Color3.fromRGB(206, 198, 170)
local PANEL = Color3.fromRGB(255, 246, 222)
local METAL = Color3.fromRGB(120, 124, 116)
local METAL_DARK = Color3.fromRGB(82, 86, 80)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material,
	collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = collide ~= false
	p.CanTouch = false
	p.CastShadow = collide ~= false
	p.Parent = parent
	return p
end

-- merge solid cells of one tile type into as few rectangles as possible (rows, then stacked rows)
local function rects(data: any, want: number): { { number } }
	local W, H = data.W, data.H
	local used = {}
	local out = {}
	local function solid(x: number, z: number): boolean
		return x >= 0 and z >= 0 and x < W and z < H and data.tiles[z * W + x + 1] == want and not used[z * W + x + 1]
	end
	for z = 0, H - 1 do
		local x = 0
		while x < W do
			if solid(x, z) then
				local x1 = x
				while solid(x1 + 1, z) do
					x1 += 1
				end
				local z1 = z
				local grow = true
				while grow do
					for xx = x, x1 do
						if not solid(xx, z1 + 1) then
							grow = false
							break
						end
					end
					if grow then
						z1 += 1
					end
				end
				for xx = x, x1 do
					for zz = z, z1 do
						used[zz * W + xx + 1] = true
					end
				end
				table.insert(out, { x, z, x1, z1 })
				x = x1 + 1
			else
				x += 1
			end
		end
	end
	return out
end

local function cabinet(parent: Instance, data: any, cab: any, C: any): any
	local s = C.CELL
	local cx, cz = (cab.x + 0.5) * s, (cab.z + 0.5) * s
	-- local frame: facing (fx, fz) out of the wall
	local look = CFrame.lookAt(Vector3.new(cx, 0, cz), Vector3.new(cx + cab.fx, 0, cz + cab.fz))
	local m = Instance.new("Model")
	m.Name = "Cabinet"
	m:SetAttribute("Cell", cab.idx)
	local w, h, d = 3.4, 7.4, 3.2
	local back = -s / 2 + 0.25 -- against the wall
	local function at(x: number, y: number, z: number): CFrame
		return look * CFrame.new(x, y, z)
	end
	-- the box: back, sides, top, floor plate (open front)
	-- in this frame -z points out into the room, so the wall is at +z
	part(m, "Back", Vector3.new(w, h, 0.2), at(0, h / 2, -back), METAL_DARK, Enum.Material.DiamondPlate)
	local zc = -back - d / 2 -- the box's centre depth
	part(m, "SideL", Vector3.new(0.18, h, d), at(-w / 2 + 0.09, h / 2, zc), METAL, Enum.Material.Metal)
	part(m, "SideR", Vector3.new(0.18, h, d), at(w / 2 - 0.09, h / 2, zc), METAL, Enum.Material.Metal)
	part(m, "Top", Vector3.new(w, 0.2, d), at(0, h - 0.1, zc), METAL, Enum.Material.Metal)
	part(m, "Base", Vector3.new(w, 0.3, d), at(0, 0.15, zc), METAL_DARK, Enum.Material.Metal)
	-- the door: hinged on the left, slatted so you can see out (and it can't see in)
	local frontZ = zc - d / 2 - 0.08
	local hingeCF = at(-w / 2 + 0.05, h / 2, frontZ)
	local hinge = part(m, "Hinge", Vector3.new(0.1, 0.1, 0.1), hingeCF, METAL, Enum.Material.Metal, false)
	hinge.Transparency = 1
	local door = Instance.new("Model")
	door.Name = "Door"
	door.Parent = m
	local slats = 9
	local gap = 0.22
	local sh = (h - 0.6 - gap * (slats - 1)) / slats
	local parts = {}
	for k = 0, slats - 1 do
		local y = 0.3 + sh / 2 + k * (sh + gap)
		local p = part(door, "Slat", Vector3.new(w - 0.1, sh, 0.12), at(0, y, frontZ), METAL, Enum.Material.Metal)
		table.insert(parts, p)
	end
	for _, sx in { -1, 1 } do
		table.insert(parts, part(door, "Rail", Vector3.new(0.22, h - 0.4, 0.16), at(sx * (w / 2 - 0.16), h / 2, frontZ - 0.02),
			METAL_DARK, Enum.Material.Metal))
	end
	local handle = part(door, "Handle", Vector3.new(0.16, 0.8, 0.22), at(w / 2 - 0.45, h * 0.52, frontZ - 0.15),
		Color3.fromRGB(60, 58, 52), Enum.Material.Metal)
	table.insert(parts, handle)
	-- each door part remembered relative to the hinge, so the door can swing
	local rel = {}
	for _, p in parts do
		rel[p] = hingeCF:ToObjectSpace(p.CFrame)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HidePrompt"
	prompt.ActionText = "Hide"
	prompt.ObjectText = "Cabinet"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 6
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle
	m.Parent = parent
	return {
		model = m, door = door, parts = parts, rel = rel, hinge = hinge, hingeCF = hingeCF, prompt = prompt, data = cab,
		inside = at(0, 3.0, zc + 0.15) * CFrame.Angles(0, 0, 0),
		out = CFrame.lookAt(Vector3.new((cab.x + cab.fx + 0.5) * s, 3, (cab.z + cab.fz + 0.5) * s),
			Vector3.new((cab.x + cab.fx * 2 + 0.5) * s, 3, (cab.z + cab.fz * 2 + 0.5) * s)),
		occupant = nil, open = 0,
	}
end

-- swing a cabinet's door: 0 shut, 1 wide open
function WorldBuild.setDoor(cab: any, t: number)
	cab.open = t
	local cf = cab.hingeCF * CFrame.Angles(0, t * math.rad(105), 0)
	for p, r in cab.rel do
		p.CFrame = cf * r
	end
end

function WorldBuild.build(data: any, C: any): any
	local s = C.CELL
	local H = C.WALL_H
	local folder = Instance.new("Folder")
	folder.Name = "Level1"
	local W = data.W * s
	-- floor and ceiling
	part(folder, "Floor", Vector3.new(W, 2, W), CFrame.new(W / 2, -1, W / 2), FLOOR, Enum.Material.Concrete)
	local ceil = part(folder, "Ceiling", Vector3.new(W, 1, W), CFrame.new(W / 2, H + 0.5, W / 2), CEILING,
		Enum.Material.Plaster)
	ceil.CastShadow = false
	-- walls
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = folder
	for _, r in rects(data, 0) do
		local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
		local sx, sz = (x1 - x0 + 1) * s, (z1 - z0 + 1) * s
		local cf = CFrame.new((x0 + x1 + 1) * s / 2, H / 2, (z0 + z1 + 1) * s / 2)
		part(walls, "Wall", Vector3.new(sx, H, sz), cf, WALL, Enum.Material.Fabric)
		-- a darker, grubbier strip along the bottom
		part(walls, "Skirt", Vector3.new(sx + 0.1, 0.9, sz + 0.1), cf * CFrame.new(0, -H / 2 + 0.45, 0), WALL_LOW,
			Enum.Material.Fabric, false)
	end
	-- pillars
	for _, r in rects(data, 2) do
		local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
		part(folder, "Pillar", Vector3.new((x1 - x0 + 1) * s - 0.6, H, (z1 - z0 + 1) * s - 0.6),
			CFrame.new((x0 + x1 + 1) * s / 2, H / 2, (z0 + z1 + 1) * s / 2), Color3.fromRGB(150, 146, 134),
			Enum.Material.Concrete)
	end
	-- shelving: a steel frame stacked with boxes (solid to the eye, like it is to the Pacer)
	local shelfFolder = Instance.new("Folder")
	shelfFolder.Name = "Shelves"
	shelfFolder.Parent = folder
	local seed = 3
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	for _, r in rects(data, 3) do
		local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
		local sx, sz = (x1 - x0 + 1) * s - 0.4, (z1 - z0 + 1) * s - 0.4
		local cx, cz = (x0 + x1 + 1) * s / 2, (z0 + z1 + 1) * s / 2
		local sh = H - 1.5
		for _, y in { 0.15, sh * 0.33, sh * 0.66, sh } do
			part(shelfFolder, "Shelf", Vector3.new(sx, 0.2, sz), CFrame.new(cx, y, cz), METAL, Enum.Material.Metal)
		end
		for _, c in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			part(shelfFolder, "Post", Vector3.new(0.25, sh, 0.25),
				CFrame.new(cx + c[1] * (sx / 2 - 0.15), sh / 2, cz + c[2] * (sz / 2 - 0.15)), METAL_DARK,
				Enum.Material.Metal)
		end
		local long = math.max(sx, sz)
		for lvl = 0, 2 do
			local y0 = 0.25 + lvl * sh * 0.33
			local box = Vector3.new(if sx > sz then long - 0.3 else sx - 0.2, sh * 0.33 - 0.45 - rnd() * 0.6,
				if sx > sz then sz - 0.2 else long - 0.3)
			part(shelfFolder, "Boxes", box, CFrame.new(cx, y0 + box.Y / 2, cz),
				Color3.fromRGB(150 + math.floor(rnd() * 30), 118 + math.floor(rnd() * 20), 78), Enum.Material.Cardboard)
		end
	end
	-- cabinets
	local cabFolder = Instance.new("Folder")
	cabFolder.Name = "Cabinets"
	cabFolder.Parent = folder
	local cabinets = {}
	for _, c in data.cabinets do
		cabinets[c.idx] = cabinet(cabFolder, data, c, C)
	end
	-- fluorescent panels (the client lights the ones near you)
	local lightFolder = Instance.new("Folder")
	lightFolder.Name = "Lights"
	lightFolder.Parent = folder
	local panels = {}
	for _, l in data.lights do
		local p = part(lightFolder, "Panel", Vector3.new(3.2, 0.12, 1.4),
			CFrame.new((l.x + 0.5) * s, H - 0.06, (l.z + 0.5) * s), if l.state == "dead" then Color3.fromRGB(150, 148, 140) else PANEL,
			if l.state == "dead" then Enum.Material.SmoothPlastic else Enum.Material.Neon, false)
		p:SetAttribute("State", l.state)
		table.insert(panels, p)
	end
	-- a few damp patches on the concrete
	for _ = 1, 70 do
		local i = data.tiles and math.floor(rnd() * #data.tiles) + 1
		if data.tiles[i] == 1 then
			local x, z = (i - 1) % data.W, (i - 1) // data.W
			local puddle = part(folder, "Damp", Vector3.new(2 + rnd() * 4, 0.04, 2 + rnd() * 4),
				CFrame.new((x + 0.5) * s, 0.02, (z + 0.5) * s) * CFrame.Angles(0, rnd() * 3, 0), Color3.fromRGB(70, 66, 56),
				Enum.Material.Glass, false)
			puddle.Transparency = 0.35
			puddle.Reflectance = 0.15
		end
	end
	folder.Parent = workspace
	return { folder = folder, cabinets = cabinets, panels = panels }
end

return WorldBuild
