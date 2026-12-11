-- Builds Level 1 out of parts from the generated layout (Level.generate). The floor's top is y = 0 and cell (x, z)
-- covers [x * CELL, (x + 1) * CELL) on both axes, so the parts line up exactly with the grid the AI uses.
--   WorldBuild.build(data, C) -> { folder, cabinets = { [idx] = cabinet }, panels = { Part } }
-- cabinet = { model, door, hinge, closedCF, openCF, inside: CFrame, out: CFrame, data, occupant }
-- What it looks like (the Backrooms wiki's Level 1): bare grey concrete, huge pillars with hazard-striped feet and
-- painted bay numbers, faded parking bays, a waffle of beams under the slab, pipes that leak into puddles,
-- fluorescent tubes on drop rods, metal shelving and stacks of crates, steel lockers, and the Corridors: white
-- concrete behind metal double doors under EXIT signs.

local Level = require(game:GetService("ReplicatedStorage"):WaitForChild("Level"))

local WorldBuild = {}

local CONCRETE = Color3.fromRGB(146, 145, 140)
local CONCRETE_DARK = Color3.fromRGB(84, 83, 80)
local GRIME = Color3.fromRGB(62, 60, 54)
local WHITE_CONCRETE = Color3.fromRGB(206, 204, 196)
local FLOOR = Color3.fromRGB(104, 104, 101)
local FLOOR_CORRIDOR = Color3.fromRGB(150, 148, 140)
local SLAB = Color3.fromRGB(78, 78, 76)
local PAINT = Color3.fromRGB(214, 176, 52) -- parking-garage yellow
local TUBE = Color3.fromRGB(236, 244, 255)
local TUBE_DEAD = Color3.fromRGB(120, 122, 120)
local METAL = Color3.fromRGB(120, 124, 120)
local METAL_DARK = Color3.fromRGB(70, 73, 72)
local RACK_POST = Color3.fromRGB(52, 74, 118)
local RACK_BEAM = Color3.fromRGB(196, 98, 38)
local LOCKERS = { Color3.fromRGB(82, 98, 104), Color3.fromRGB(92, 104, 88), Color3.fromRGB(104, 104, 98) }
local DOOR_GREEN = Color3.fromRGB(70, 88, 78)
local PIPES = { Color3.fromRGB(116, 74, 50), Color3.fromRGB(118, 120, 116), Color3.fromRGB(86, 100, 90) }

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

local function label(p: BasePart, face: Enum.NormalId, text: string, color: Color3, glow: boolean?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = if glow then 0 else 1
	g.Brightness = if glow then 2 else 1
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color
	t.TextScaled = true
	t.Font = Enum.Font.GothamBlack
	t.Parent = g
end

-- merge cells that pass a test into as few rectangles as possible (rows, then stacked rows)
local function rects(data: any, want: (number) -> boolean): { { number } }
	local W, H = data.W, data.H
	local used = {}
	local out = {}
	local function solid(x: number, z: number): boolean
		local i = z * W + x + 1
		return x >= 0 and z >= 0 and x < W and z < H and want(i) and not used[i]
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

-- a steel locker: hide inside (the door is louvred, so you can see out; the Pacer can't see in)
local function cabinet(parent: Instance, data: any, cab: any, C: any, color: Color3): any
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
	-- in this frame -z points out into the room, so the wall is at +z
	part(m, "Back", Vector3.new(w, h, 0.2), at(0, h / 2, -back), color, Enum.Material.Metal)
	local zc = -back - d / 2 -- the box's centre depth
	part(m, "SideL", Vector3.new(0.18, h, d), at(-w / 2 + 0.09, h / 2, zc), color, Enum.Material.Metal)
	part(m, "SideR", Vector3.new(0.18, h, d), at(w / 2 - 0.09, h / 2, zc), color, Enum.Material.Metal)
	part(m, "Top", Vector3.new(w, 0.2, d), at(0, h - 0.1, zc), color, Enum.Material.Metal)
	part(m, "Base", Vector3.new(w, 0.3, d), at(0, 0.15, zc), METAL_DARK, Enum.Material.Metal)
	-- the door: hinged on the left; a solid panel with louvres at eye height and at the foot
	local frontZ = zc - d / 2 - 0.08
	local hingeCF = at(-w / 2 + 0.05, h / 2, frontZ)
	local hinge = part(m, "Hinge", Vector3.new(0.1, 0.1, 0.1), hingeCF, METAL, Enum.Material.Metal, false)
	hinge.Transparency = 1
	local door = Instance.new("Model")
	door.Name = "Door"
	door.Parent = m
	local parts = {}
	local function dp(name: string, size: Vector3, y: number, z: number?, c: Color3?): Part
		local p = part(door, name, size, at(0, y, frontZ + (z or 0)), c or color, Enum.Material.Metal)
		table.insert(parts, p)
		return p
	end
	-- solid below the louvres, louvres from 3.6 to 6.4 (eye height inside), a band over them
	dp("Panel", Vector3.new(w - 0.1, 3.3, 0.12), 0.3 + 3.3 / 2)
	for k = 0, 5 do
		local slat = dp("Slat", Vector3.new(w - 0.5, 0.26, 0.1), 3.75 + k * 0.48)
		slat.CFrame *= CFrame.Angles(math.rad(-30), 0, 0)
	end
	dp("Band", Vector3.new(w - 0.1, h - 6.55, 0.12), (6.55 + h - 0.05) / 2)
	for _, sx in { -1, 1 } do
		local rail = part(door, "Rail", Vector3.new(0.24, h - 0.4, 0.16), at(sx * (w / 2 - 0.17), h / 2, frontZ - 0.01),
			color, Enum.Material.Metal)
		table.insert(parts, rail)
	end
	local handle = part(door, "Handle", Vector3.new(0.16, 0.8, 0.22), at(w / 2 - 0.45, h * 0.45, frontZ - 0.15),
		Color3.fromRGB(46, 46, 44), Enum.Material.Metal)
	table.insert(parts, handle)
	-- each door part remembered relative to the hinge, so the door can swing
	local rel = {}
	for _, p in parts do
		rel[p] = hingeCF:ToObjectSpace(p.CFrame)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HidePrompt"
	prompt.ActionText = "Hide"
	prompt.ObjectText = "Locker"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 6
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle
	m.Parent = parent
	return {
		model = m, door = door, parts = parts, rel = rel, hinge = hinge, hingeCF = hingeCF, prompt = prompt, data = cab,
		inside = at(0, 3.0, zc + 0.15),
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

-- an exit door: the doorway out of a Corridors sector, two metal leaves pushed open, EXIT signs both sides
local function exitDoor(parent: Instance, d: any, s: number, H: number)
	local c = Vector3.new((d.x + 0.5) * s, 0, (d.z + 0.5) * s)
	local along = Vector3.new(-d.dz, 0, d.dx)
	local F = CFrame.fromMatrix(c, along, Vector3.yAxis) -- local -z points out of the Corridors
	local m = Instance.new("Model")
	m.Name = "ExitDoor"
	local top = 7.6
	part(m, "Lintel", Vector3.new(s, H - top, s), F * CFrame.new(0, (top + H) / 2, 0), WHITE_CONCRETE, Enum.Material.Concrete)
	for _, sx in { -1, 1 } do
		part(m, "Jamb", Vector3.new(0.4, top, 0.5), F * CFrame.new(sx * (s / 2 - 0.2), top / 2, -(s / 2 - 0.25)), METAL_DARK,
			Enum.Material.Metal)
	end
	part(m, "Head", Vector3.new(s, 0.4, 0.5), F * CFrame.new(0, top - 0.2, -(s / 2 - 0.25)), METAL_DARK, Enum.Material.Metal)
	local lw = s / 2 - 0.4
	for _, sx in { -1, 1 } do
		-- hinged at the jamb, pushed open out of the Corridors
		local leaf = F * CFrame.new(sx * (s / 2 - 0.4), 3.7, -(s / 2) - 0.1) * CFrame.Angles(0, sx * math.rad(-100), 0)
			* CFrame.new(-sx * lw / 2, 0, 0)
		part(m, "Leaf", Vector3.new(lw, 7.2, 0.18), leaf, DOOR_GREEN, Enum.Material.Metal, false)
		part(m, "PushBar", Vector3.new(lw * 0.8, 0.18, 0.2), leaf * CFrame.new(0, -0.3, 0.17), METAL, Enum.Material.Metal, false)
		part(m, "Window", Vector3.new(0.6, 1.2, 0.2), leaf * CFrame.new(0, 1.9, 0), Color3.fromRGB(40, 44, 46),
			Enum.Material.Glass, false)
	end
	for _, side in { -1, 1 } do
		local sign = part(m, "ExitSign", Vector3.new(2.0, 0.7, 0.28), F * CFrame.new(0, top + 0.75, side * (s / 2 + 0.14)),
			Color3.fromRGB(30, 24, 22), Enum.Material.SmoothPlastic, false)
		label(sign, if side < 0 then Enum.NormalId.Front else Enum.NormalId.Back, "EXIT", Color3.fromRGB(255, 52, 40), true)
		local l = Instance.new("SurfaceLight")
		l.Face = if side < 0 then Enum.NormalId.Front else Enum.NormalId.Back
		l.Color = Color3.fromRGB(255, 60, 44)
		l.Brightness = 0.6
		l.Range = 9
		l.Angle = 120
		l.Shadows = false
		l.Parent = sign
	end
	m.Parent = parent
end

function WorldBuild.build(data: any, C: any): any
	local s = C.CELL
	local H = C.WALL_H
	local W, Wc = data.W * s, data.W
	local tiles, zone = data.tiles, data.zone
	local CORR = Level.CORRIDORS
	local folder = Instance.new("Folder")
	folder.Name = "Level1"
	local seed = 3
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local function cellCF(x: number, z: number, y: number): CFrame
		return CFrame.new((x + 0.5) * s, y, (z + 0.5) * s)
	end
	local function rectCF(r: { number }, y: number): (CFrame, number, number)
		local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
		return CFrame.new((x0 + x1 + 1) * s / 2, y, (z0 + z1 + 1) * s / 2), (x1 - x0 + 1) * s, (z1 - z0 + 1) * s
	end

	-- floor, the slab overhead, and the waffle of beams under it
	part(folder, "Floor", Vector3.new(W, 2, W), CFrame.new(W / 2, -1, W / 2), FLOOR, Enum.Material.Concrete)
	local slab = part(folder, "Ceiling", Vector3.new(W, 1, W), CFrame.new(W / 2, H + 0.5, W / 2), SLAB, Enum.Material.Concrete)
	slab.CastShadow = false
	local beams = Instance.new("Folder")
	beams.Name = "Beams"
	beams.Parent = folder
	-- (not over the Corridors: they have their own low, plain ceiling)
	for k = 2, Wc - 2, 4 do
		for _, alongZ in { true, false } do
			local a = 0
			while a < Wc do
				local function open(t: number): boolean
					local x, z = if alongZ then k else t, if alongZ then t else k
					return zone[z * Wc + x + 1] ~= CORR
				end
				if open(a) then
					local b = a
					while b + 1 < Wc and open(b + 1) do
						b += 1
					end
					local len, mid = (b - a + 1) * s, (a + b + 1) * s / 2
					local beam = part(beams, "Beam", if alongZ then Vector3.new(2.2, 1.1, len) else Vector3.new(len, 1.1, 2.2),
						if alongZ then CFrame.new((k + 0.5) * s, H - 0.55, mid) else CFrame.new(mid, H - 0.55, (k + 0.5) * s),
						CONCRETE_DARK, Enum.Material.Concrete, false)
					beam.CastShadow = false
					a = b + 1
				else
					a += 1
				end
			end
		end
	end
	-- the Corridors' floor is paler, smoother concrete
	for _, r in rects(data, function(i)
		return zone[i] == CORR and tiles[i] ~= 0
	end) do
		local cf, sx, sz = rectCF(r, 0.01)
		part(folder, "CorridorFloor", Vector3.new(sx, 0.02, sz), cf, FLOOR_CORRIDOR, Enum.Material.Concrete, false)
	end

	-- walls: grey concrete with a grimy foot and a yellow band in the open zones, white in the Corridors
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = folder
	for _, corr in { false, true } do
		for _, r in rects(data, function(i)
			return tiles[i] == 0 and (zone[i] == CORR) == corr
		end) do
			local cf, sx, sz = rectCF(r, H / 2)
			part(walls, "Wall", Vector3.new(sx, H, sz), cf, if corr then WHITE_CONCRETE else CONCRETE, Enum.Material.Concrete)
			part(walls, "Skirt", Vector3.new(sx + 0.1, 0.8, sz + 0.1), cf * CFrame.new(0, -H / 2 + 0.4, 0),
				if corr then Color3.fromRGB(150, 146, 136) else GRIME, Enum.Material.Concrete, false)
			if not corr then
				part(walls, "Band", Vector3.new(sx + 0.08, 0.7, sz + 0.08), cf * CFrame.new(0, -H / 2 + 3.4, 0), PAINT,
					Enum.Material.Concrete, false)
			end
		end
	end

	-- pillars: hazard-striped feet, bay codes painted on
	local pillarFolder = Instance.new("Folder")
	pillarFolder.Name = "Pillars"
	pillarFolder.Parent = folder
	for i = 1, #tiles do
		if tiles[i] == 2 then
			local x, z = (i - 1) % Wc, (i - 1) // Wc
			local p = part(pillarFolder, "Pillar", Vector3.new(s - 0.4, H, s - 0.4), cellCF(x, z, H / 2), CONCRETE,
				Enum.Material.Concrete)
			part(pillarFolder, "Hazard", Vector3.new(s - 0.3, 1.3, s - 0.3), cellCF(x, z, 0.65), PAINT, Enum.Material.Concrete, false)
			part(pillarFolder, "HazardTop", Vector3.new(s - 0.3, 0.22, s - 0.3), cellCF(x, z, 1.41), Color3.fromRGB(24, 24, 22),
				Enum.Material.Concrete, false)
			local code = string.char(65 + (z // 4) % 26) .. tostring(x // 4 + 1)
			local tag = part(pillarFolder, "Code", Vector3.new(1.6, 0.9, 0.05), cellCF(x, z, 5.2) * CFrame.new(0, 0, -(s - 0.4) / 2 - 0.03),
				Color3.fromRGB(28, 28, 26), Enum.Material.SmoothPlastic, false)
			label(tag, Enum.NormalId.Front, code, PAINT)
			p:SetAttribute("Code", code)
		end
	end

	-- faded parking bays between the garage pillars
	local paint = Instance.new("Folder")
	paint.Name = "Paint"
	paint.Parent = folder
	for i = 1, #tiles do
		local x, z = (i - 1) % Wc, (i - 1) // Wc
		if zone[i] == Level.GARAGE and tiles[i] == 1 and x % 4 == 0 and z % 4 == 2 then
			local line = part(paint, "BayLine", Vector3.new(0.25, 0.02, s * 1.6), cellCF(x, z, 0.01), PAINT,
				Enum.Material.SmoothPlastic, false)
			line.Transparency = 0.45
		end
	end

	-- shelving: blue uprights, orange beams, three levels of boxes and crates (solid to the eye, as to the Pacer)
	local shelfFolder = Instance.new("Folder")
	shelfFolder.Name = "Shelves"
	shelfFolder.Parent = folder
	for _, r in rects(data, function(i)
		return tiles[i] == 3
	end) do
		local cf, sx, sz = rectCF(r, 0)
		sx, sz = sx - 0.4, sz - 0.4
		local sh = H - 1.6
		for _, y in { 0.2, sh * 0.34, sh * 0.67, sh } do
			part(shelfFolder, "Beam", Vector3.new(sx, 0.25, sz), cf * CFrame.new(0, y, 0), RACK_BEAM, Enum.Material.Metal)
		end
		local long = math.max(sx, sz)
		local alongX = sx > sz
		local posts = math.max(2, math.floor(long / 8) + 1)
		for k = 0, posts - 1 do
			local a = -long / 2 + 0.15 + k * (long - 0.3) / (posts - 1)
			for _, side in { -1, 1 } do
				local off = if alongX then Vector3.new(a, sh / 2, side * (sz / 2 - 0.15)) else Vector3.new(side * (sx / 2 - 0.15), sh / 2, a)
				part(shelfFolder, "Upright", Vector3.new(0.25, sh, 0.25), cf * CFrame.new(off), RACK_POST, Enum.Material.Metal)
			end
		end
		for lvl = 0, 2 do
			local y0 = 0.35 + lvl * sh * 0.335
			local room = sh * 0.33 - 0.5
			-- a run of boxes along the shelf: a few long blocks of differing heights
			local n = math.max(1, math.floor(long / 5))
			for k = 0, n - 1 do
				local seg = long / n
				local bh = room * (0.55 + rnd() * 0.45)
				local isCrate = rnd() < 0.3
				local size = if alongX then Vector3.new(seg - 0.5, bh, sz - 0.3) else Vector3.new(sx - 0.3, bh, seg - 0.5)
				local a = -long / 2 + seg * (k + 0.5)
				local off = if alongX then Vector3.new(a, y0 + bh / 2, 0) else Vector3.new(0, y0 + bh / 2, a)
				part(shelfFolder, if isCrate then "Crate" else "Boxes", size, cf * CFrame.new(off),
					if isCrate then Color3.fromRGB(122 + math.floor(rnd() * 20), 92, 58)
						else Color3.fromRGB(150 + math.floor(rnd() * 30), 118 + math.floor(rnd() * 20), 78),
					if isCrate then Enum.Material.WoodPlanks else Enum.Material.Cardboard)
			end
		end
	end

	-- crates: stacks of two or three, slightly askew, up past eye height
	local crateFolder = Instance.new("Folder")
	crateFolder.Name = "Crates"
	crateFolder.Parent = folder
	for i = 1, #tiles do
		if tiles[i] == 5 then
			local x, z = (i - 1) % Wc, (i - 1) // Wc
			local y = 0
			local sizes = if rnd() < 0.5 then { 3.6, 3.2, 2.6 } else { 3.6, 3.3 }
			for k, c in sizes do
				local cf = cellCF(x, z, y + c / 2) * CFrame.Angles(0, (rnd() - 0.5) * (if k == 1 then 0.1 else 0.5), 0)
					* CFrame.new((rnd() - 0.5) * 0.3, 0, (rnd() - 0.5) * 0.3)
				part(crateFolder, "Crate", Vector3.new(c, c, c), cf, Color3.fromRGB(118 + math.floor(rnd() * 30), 90 + math.floor(rnd() * 16), 56),
					Enum.Material.WoodPlanks)
				y += c
			end
		end
	end

	-- lockers
	local cabFolder = Instance.new("Folder")
	cabFolder.Name = "Cabinets"
	cabFolder.Parent = folder
	local cabinets = {}
	for _, c in data.cabinets do
		cabinets[c.idx] = cabinet(cabFolder, data, c, C, LOCKERS[math.floor(rnd() * #LOCKERS) + 1])
	end

	-- exit doors into the Corridors
	local doorFolder = Instance.new("Folder")
	doorFolder.Name = "Doors"
	doorFolder.Parent = folder
	for _, d in data.doors or {} do
		exitDoor(doorFolder, d, s, H)
	end

	-- pipes under the slab, leaking
	local pipeFolder = Instance.new("Folder")
	pipeFolder.Name = "Pipes"
	pipeFolder.Parent = folder
	for pi, p in data.pipes or {} do
		local len = (p.to - p.from + 1) * s
		for k = 0, p.n - 1 do
			local dia = 0.5 + ((pi + k) % 3) * 0.25
			local y = H - 1.7 - k * 0.15
			local off = (k - (p.n - 1) / 2) * 1.1
			local mid = (p.from + p.to + 1) * s / 2
			local cf = if p.alongX then CFrame.new(mid, y, p.line * s + off)
				else CFrame.new(p.line * s + off, y, mid) * CFrame.Angles(0, math.pi / 2, 0)
			local pipe = part(pipeFolder, "Pipe", Vector3.new(len, dia, dia), cf, PIPES[(pi + k) % 3 + 1],
				Enum.Material.Metal, false)
			pipe.Shape = Enum.PartType.Cylinder
			pipe.CastShadow = true
		end
		for a = p.from, p.to, 4 do -- hangers
			local pos = if p.alongX then Vector3.new((a + 0.5) * s, H - 0.9, p.line * s)
				else Vector3.new(p.line * s, H - 0.9, (a + 0.5) * s)
			part(pipeFolder, "Hanger", Vector3.new(0.12, 1.6, 0.12), CFrame.new(pos), METAL_DARK, Enum.Material.Metal, false)
		end
		for _, a in p.drips do
			local pos = if p.alongX then Vector3.new((a + 0.5) * s, H - 2.1, p.line * s)
				else Vector3.new(p.line * s, H - 2.1, (a + 0.5) * s)
			local drip = part(pipeFolder, "Leak", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), METAL_DARK, Enum.Material.Metal, false)
			drip.Transparency = 1
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(170, 190, 200))
			e.LightEmission = 0.2
			e.Size = NumberSequence.new(0.09)
			e.Transparency = NumberSequence.new(0.25)
			e.Lifetime = NumberRange.new(0.5, 0.55)
			e.Rate = 2.5
			e.Speed = NumberRange.new(0)
			e.Acceleration = Vector3.new(0, -60, 0)
			e.EmissionDirection = Enum.NormalId.Bottom
			e.Parent = drip
		end
	end

	-- puddles: dark, still, reflecting the tubes
	for _, pd in data.puddles or {} do
		local r = pd.r
		local puddle = part(folder, "Puddle", Vector3.new(0.04, r * 2, r * 2),
			cellCF(pd.x, pd.z, 0.02) * CFrame.Angles(0, rnd() * 3, math.pi / 2), Color3.fromRGB(36, 40, 42), Enum.Material.Glass, false)
		puddle.Shape = Enum.PartType.Cylinder
		puddle.Transparency = 0.25
		puddle.Reflectance = 0.3
		puddle.CastShadow = false
	end

	-- fluorescent tubes on drop rods (the client lights the ones near you)
	local lightFolder = Instance.new("Folder")
	lightFolder.Name = "Lights"
	lightFolder.Parent = folder
	local fixtures = Instance.new("Folder")
	fixtures.Name = "Fixtures"
	fixtures.Parent = folder
	local panels = {}
	for _, l in data.lights do
		local corr = l.zone == CORR
		local y = if corr then H - 0.35 else H - 1.45
		local rot = if l.alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
		local base = cellCF(l.x, l.z, y) * rot
		local len = if corr then 2.4 else 3.6
		part(fixtures, "Housing", Vector3.new(len + 0.2, 0.22, 0.7), base * CFrame.new(0, 0.16, 0), METAL, Enum.Material.Metal, false)
		if not corr then
			part(fixtures, "Rod", Vector3.new(0.08, 1.3, 0.08), base * CFrame.new(0, 0.9, 0), METAL_DARK, Enum.Material.Metal, false)
		end
		local p = part(lightFolder, "Panel", Vector3.new(len, 0.14, 0.42), base,
			if l.state == "dead" then TUBE_DEAD else TUBE, if l.state == "dead" then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			false)
		p:SetAttribute("State", l.state)
		p:SetAttribute("Zone", l.zone)
		table.insert(panels, p)
	end

	folder.Parent = workspace
	return { folder = folder, cabinets = cabinets, panels = panels }
end

return WorldBuild
