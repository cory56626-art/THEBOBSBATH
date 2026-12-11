-- Builds Level 0 out of parts from the generated layout (Level.generate). The floor's top is y = 0 and cell (x, z)
-- covers [x * CELL, (x + 1) * CELL) on both axes, so the parts line up exactly with the grid the AI uses.
--   WorldBuild.build(data, C) -> { folder, cabinets = { [cell idx] = closet }, panels = { Part } }
-- closet = { model, door, parts, rel, hinge, hingeCF, prompt, data, inside: CFrame, out: CFrame, occupant, open }
-- What it looks like (the Backrooms wiki's Level 0): mono-yellow wallpaper, stained and damp near the floor, over a
-- yellowed baseboard; old moist carpet with darker damp patches; a drop ceiling of stained tiles in a T-bar grid with
-- fluorescent troffers set into it; doorways with no doors; the odd wall socket. Nothing else. The textures are
-- painted by tools/level0_textures.py and uploaded by tools/upload_textures.py.
-- Each wall cell is drawn as a thin wall down its middle (walls run along even rows and columns; see Level.luau).

local RS = game:GetService("ReplicatedStorage")
local Tex = require(RS:WaitForChild("LevelTextures"))

local WorldBuild = {}

local T = 1.0 -- wall thickness
local WALLPAPER = Color3.fromRGB(206, 184, 104)
local CARPET = Color3.fromRGB(150, 128, 76)
local CEILING = Color3.fromRGB(222, 215, 186)
local TRIM = Color3.fromRGB(214, 204, 166)
local TUBE = Color3.fromRGB(255, 249, 230)
local TUBE_DEAD = Color3.fromRGB(150, 146, 128)
local FRAME = Color3.fromRGB(196, 194, 184)
local BRASS = Color3.fromRGB(176, 146, 78)
local WALL_TILE_U = 8.2 -- studs across the wallpaper image (its height is the wall's)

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

local function texture(p: BasePart, face: Enum.NormalId, image: string, u: number, v: number, offU: number?,
	offV: number?): Texture
	local t = Instance.new("Texture")
	t.Texture = image
	t.Face = face
	t.StudsPerTileU = u
	t.StudsPerTileV = v
	t.OffsetStudsU = offU or 0
	t.OffsetStudsV = offV or 0
	t.Parent = p
	return t
end

-- wallpaper on the given faces of a part that stands on the floor and reaches the ceiling (the image spans the
-- full wall height, baseboard included); `along` offsets the pattern so it runs on from part to part
local function paper(p: BasePart, faces: { Enum.NormalId }, H: number, along: number?)
	for _, f in faces do
		texture(p, f, Tex.wallpaper, WALL_TILE_U, H, along or 0, 0)
	end
end
local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

-- a closet built into the wall: hide inside (you can just see out through the louvres; the Pacer can't see in)
local function closet(parent: Instance, data: any, cab: any, C: any): any
	local s, H = C.CELL, C.WALL_H
	local W = data.W
	local function tile(x: number, z: number): number
		if x < 0 or z < 0 or x >= W or z >= data.H then
			return 0
		end
		return data.tiles[z * W + x + 1]
	end
	local cx, cz = (cab.x + 0.5) * s, (cab.z + 0.5) * s
	-- local frame: -z points out of the wall into the room, +z back to the wall it stands against
	local look = CFrame.lookAt(Vector3.new(cx, 0, cz), Vector3.new(cx + cab.fx, 0, cz + cab.fz))
	local function at(x: number, y: number, z: number): CFrame
		return look * CFrame.new(x, y, z)
	end
	-- which sides have a wall next to them (the box then reaches over to it, so there's no gap)
	local rx, rz = math.round(look.RightVector.X), math.round(look.RightVector.Z)
	local wallR = tile(cab.x + rx, cab.z + rz) ~= 1
	local wallL = tile(cab.x - rx, cab.z - rz) ~= 1
	local m = Instance.new("Model")
	m.Name = "Closet"
	m:SetAttribute("Cell", cab.idx)
	local front, back = -s / 2, s - T / 2
	local left, right = if wallL then -(s - T / 2) else -s / 2, if wallR then s - T / 2 else s / 2
	local depth = back - front
	local zc = (front + back) / 2
	local th = 0.3
	local dw, dh = 2.7, 7.2 -- the doorway
	-- the box: wallpapered sides, a front with the doorway in it
	local sideL = part(m, "SideL", Vector3.new(th, H, depth), at(left + th / 2, H / 2, zc), WALLPAPER, Enum.Material.SmoothPlastic)
	paper(sideL, { Enum.NormalId.Left, Enum.NormalId.Right }, H)
	local sideR = part(m, "SideR", Vector3.new(th, H, depth), at(right - th / 2, H / 2, zc), WALLPAPER, Enum.Material.SmoothPlastic)
	paper(sideR, { Enum.NormalId.Left, Enum.NormalId.Right }, H)
	local fz = front + th / 2
	local lw = (-dw / 2) - left
	local rw = right - dw / 2
	local fl = part(m, "FrontL", Vector3.new(lw, H, th), at(left + lw / 2, H / 2, fz), WALLPAPER, Enum.Material.SmoothPlastic)
	paper(fl, { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Right }, H)
	local fr = part(m, "FrontR", Vector3.new(rw, H, th), at(dw / 2 + rw / 2, H / 2, fz), WALLPAPER, Enum.Material.SmoothPlastic)
	paper(fr, { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left }, H)
	local hd = part(m, "Header", Vector3.new(dw, H - dh, th), at(0, (dh + H) / 2, fz), WALLPAPER, Enum.Material.SmoothPlastic)
	paper(hd, { Enum.NormalId.Front, Enum.NormalId.Back }, H)
	-- the casing round the doorway
	for _, sx in { -1, 1 } do
		part(m, "Casing", Vector3.new(0.32, dh + 0.3, 0.12), at(sx * (dw / 2 + 0.12), (dh + 0.3) / 2, front - 0.05), TRIM,
			Enum.Material.Wood, false)
	end
	part(m, "Casing", Vector3.new(dw + 0.56, 0.32, 0.12), at(0, dh + 0.14, front - 0.05), TRIM, Enum.Material.Wood, false)
	-- a dark inside (the light from the room doesn't reach)
	local shadow = part(m, "Dark", Vector3.new(right - left - 2 * th, 0.05, depth - th), at((left + right) / 2, 0.03, zc + th / 2),
		Color3.fromRGB(46, 38, 22), Enum.Material.Fabric, false)
	shadow.CastShadow = false
	-- the door: louvered, hinged on the left
	local hingeCF = at(-dw / 2 + 0.04, dh / 2, fz - 0.02)
	local hinge = part(m, "Hinge", Vector3.new(0.1, 0.1, 0.1), hingeCF, TRIM, Enum.Material.Wood, false)
	hinge.Transparency = 1
	local door = Instance.new("Model")
	door.Name = "Door"
	door.Parent = m
	local leaf = part(door, "Leaf", Vector3.new(dw - 0.1, dh - 0.08, 0.16), at(0, (dh - 0.08) / 2 + 0.04, fz - 0.02), TRIM,
		Enum.Material.SmoothPlastic)
	texture(leaf, Enum.NormalId.Front, Tex.door, dw - 0.1, dh - 0.08)
	texture(leaf, Enum.NormalId.Back, Tex.door, dw - 0.1, dh - 0.08)
	local handle = part(door, "Handle", Vector3.new(0.24, 0.24, 0.24), at(dw / 2 - 0.35, 3.2, fz - 0.2), BRASS,
		Enum.Material.Metal, false)
	handle.Shape = Enum.PartType.Ball
	local parts = { leaf, handle }
	local rel = {}
	for _, p in parts do
		rel[p] = hingeCF:ToObjectSpace(p.CFrame)
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HidePrompt"
	prompt.ActionText = "Hide"
	prompt.ObjectText = "Closet"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 6
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = handle
	m.Parent = parent
	return {
		model = m, door = door, parts = parts, rel = rel, hinge = hinge, hingeCF = hingeCF, prompt = prompt, data = cab,
		-- inside, facing the door
		inside = at(0, 3.0, zc + 0.5),
		out = CFrame.lookAt(Vector3.new((cab.x + cab.fx + 0.5) * s, 3, (cab.z + cab.fz + 0.5) * s),
			Vector3.new((cab.x + cab.fx * 2 + 0.5) * s, 3, (cab.z + cab.fz * 2 + 0.5) * s)),
		occupant = nil, open = 0,
	}
end

-- swing a closet's door: 0 shut, 1 wide open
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
	local Wc, Hc = data.W, data.H
	local W = Wc * s
	local tiles = data.tiles
	local folder = Instance.new("Folder")
	folder.Name = "Level"
	local seed = 3
	local function rnd(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local function tile(x: number, z: number): number
		if x < 0 or z < 0 or x >= Wc or z >= Hc then
			return -1
		end
		return tiles[z * Wc + x + 1]
	end
	local function isWall(x: number, z: number): boolean
		return tile(x, z) == 0
	end

	-- the carpet, with two much larger layers of damp patches over it so it never looks tiled
	local floor = part(folder, "Floor", Vector3.new(W, 2, W), CFrame.new(W / 2, -1, W / 2), CARPET, Enum.Material.Fabric)
	texture(floor, Enum.NormalId.Top, Tex.carpet, 8, 8)
	texture(floor, Enum.NormalId.Top, Tex.damp, 48, 48, 13, 29)
	texture(floor, Enum.NormalId.Top, Tex.damp, 71, 71, 40, 7).Transparency = 0.35
	-- the drop ceiling
	local ceil = part(folder, "Ceiling", Vector3.new(W, 1, W), CFrame.new(W / 2, H + 0.5, W / 2), CEILING,
		Enum.Material.SmoothPlastic)
	ceil.CastShadow = false
	texture(ceil, Enum.NormalId.Bottom, Tex.ceiling, 8.8, 8.8)

	-- walls: runs of wall cells along each row and each column, drawn as thin walls down the cells' middles. A run
	-- reaches the far edge of its end cell (so doorways are a cell wide), unless a wall meets it there from the side.
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = folder
	local covered: { [number]: boolean } = {}
	local wallParts = 0
	local function run(alongX: boolean, line: number, a0: number, a1: number)
		local function cell(a: number): (number, number)
			if alongX then
				return a, line
			end
			return line, a
		end
		local function junction(a: number): boolean
			local x, z = cell(a)
			if alongX then
				return isWall(x, z - 1) or isWall(x, z + 1)
			end
			return isWall(x - 1, z) or isWall(x + 1, z)
		end
		local lo = if junction(a0) then (a0 + 0.5) * s - T / 2 else a0 * s
		local hi = if junction(a1) then (a1 + 0.5) * s + T / 2 else (a1 + 1) * s
		local mid, len = (lo + hi) / 2, hi - lo
		local c = (line + 0.5) * s
		local p
		if alongX then
			p = part(walls, "Wall", Vector3.new(len, H, T), CFrame.new(mid, H / 2, c), WALLPAPER, Enum.Material.SmoothPlastic)
		else
			p = part(walls, "Wall", Vector3.new(T, H, len), CFrame.new(c, H / 2, mid), WALLPAPER, Enum.Material.SmoothPlastic)
		end
		paper(p, SIDES, H, lo % WALL_TILE_U)
		wallParts += 1
		for a = a0, a1 do
			local x, z = cell(a)
			covered[z * Wc + x + 1] = true
		end
	end
	for z = 0, Hc - 1 do
		local x = 0
		while x < Wc do
			if isWall(x, z) then
				local x1 = x
				while isWall(x1 + 1, z) do
					x1 += 1
				end
				if x1 > x then
					run(true, z, x, x1)
				end
				x = x1 + 1
			else
				x += 1
			end
		end
	end
	for x = 0, Wc - 1 do
		local z = 0
		while z < Hc do
			if isWall(x, z) then
				local z1 = z
				while isWall(x, z1 + 1) do
					z1 += 1
				end
				if z1 > z then
					run(false, x, z, z1)
				end
				z = z1 + 1
			else
				z += 1
			end
		end
	end
	-- lone wall cells: a stub of wall a cell long, along the line it sits on; pillars: square, papered all round
	for z = 0, Hc - 1 do
		for x = 0, Wc - 1 do
			local t = tile(x, z)
			local cf = CFrame.new((x + 0.5) * s, H / 2, (z + 0.5) * s)
			if t == 0 and not covered[z * Wc + x + 1] then
				local alongX = z % 2 == 0
				local p = part(walls, "Wall", if alongX then Vector3.new(s, H, T) else Vector3.new(T, H, s), cf, WALLPAPER,
					Enum.Material.SmoothPlastic)
				paper(p, SIDES, H, rnd() * WALL_TILE_U)
				wallParts += 1
			elseif t == 2 then
				local p = part(walls, "Pillar", Vector3.new(2.6, H, 2.6), cf, WALLPAPER, Enum.Material.SmoothPlastic)
				paper(p, SIDES, H, rnd() * WALL_TILE_U)
				wallParts += 1
			end
		end
	end

	-- lintels over about half the one-cell doorways (the rest go all the way up)
	local trims = Instance.new("Folder")
	trims.Name = "Trim"
	trims.Parent = folder
	for z = 1, Hc - 2 do
		for x = 1, Wc - 2 do
			if tile(x, z) == 1 then
				local ew = isWall(x - 1, z) and isWall(x + 1, z) and tile(x, z - 1) == 1 and tile(x, z + 1) == 1
				local ns = isWall(x, z - 1) and isWall(x, z + 1) and tile(x - 1, z) == 1 and tile(x + 1, z) == 1
				if (ew or ns) and rnd() < 0.5 then
					local top = 7.8 + rnd() * 0.6
					local cf = CFrame.new((x + 0.5) * s, (top + H) / 2, (z + 0.5) * s)
					local p = part(trims, "Lintel", if ew then Vector3.new(s, H - top, T) else Vector3.new(T, H - top, s), cf,
						WALLPAPER, Enum.Material.SmoothPlastic)
					paper(p, SIDES, H)
				end
			end
		end
	end

	-- wall sockets, here and there along the walls just above the baseboard
	local sockets = 0
	for _ = 1, 400 do
		if sockets >= 130 then
			break
		end
		local x, z = math.floor(rnd() * Wc), math.floor(rnd() * Hc)
		if isWall(x, z) then
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				-- a straight bit of wall (wall on both sides along it) with floor in front
				local along = isWall(x + d[2], z + d[1]) and isWall(x - d[2], z - d[1])
				if along and tile(x + d[1], z + d[2]) == 1 then
					local n = Vector3.new(d[1], 0, d[2])
					local pos = Vector3.new((x + 0.5) * s, 1.15, (z + 0.5) * s) + n * (T / 2 + 0.03)
					local plate = part(trims, "Socket", Vector3.new(0.42, 0.66, 0.06), CFrame.lookAt(pos, pos + n), TRIM,
						Enum.Material.SmoothPlastic, false)
					for _, oy in { 0.14, -0.14 } do
						part(trims, "Outlet", Vector3.new(0.16, 0.12, 0.04), plate.CFrame * CFrame.new(0, oy, -0.04),
							Color3.fromRGB(60, 56, 46), Enum.Material.SmoothPlastic, false)
					end
					sockets += 1
					break
				end
			end
		end
	end

	-- closets
	local cabFolder = Instance.new("Folder")
	cabFolder.Name = "Cabinets"
	cabFolder.Parent = folder
	local cabinets = {}
	for _, cab in data.cabinets do
		cabinets[cab.idx] = closet(cabFolder, data, cab, C)
	end

	-- wet spots in the carpet
	for _, pd in data.puddles or {} do
		local r = pd.r
		local spot = part(folder, "Wet", Vector3.new(r * 2, 0.02, r * 2),
			CFrame.new((pd.x + 0.5) * s, 0.012, (pd.z + 0.5) * s) * CFrame.Angles(0, math.rad(pd.rot or 0), 0), CARPET,
			Enum.Material.SmoothPlastic, false)
		spot.Transparency = 1
		spot.CanQuery = false
		spot.CastShadow = false
		local d = Instance.new("Decal")
		d.Texture = Tex.wet
		d.Face = Enum.NormalId.Top
		d.Parent = spot
	end

	-- fluorescent troffers set into the ceiling grid (the client lights the ones near you)
	local lightFolder = Instance.new("Folder")
	lightFolder.Name = "Lights"
	lightFolder.Parent = folder
	local fixtures = Instance.new("Folder")
	fixtures.Name = "Fixtures"
	fixtures.Parent = folder
	local panels = {}
	for _, l in data.lights do
		local rot = if l.alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
		local base = CFrame.new((l.x + 0.5) * s, H - 0.05, (l.z + 0.5) * s) * rot
		local fr = part(fixtures, "Troffer", Vector3.new(4.5, 0.1, 2.3), base * CFrame.new(0, 0.02, 0), FRAME,
			Enum.Material.Metal, false)
		fr.CastShadow = false
		local p = part(lightFolder, "Panel", Vector3.new(4.1, 0.1, 1.9), base * CFrame.new(0, -0.01, 0),
			if l.state == "dead" then TUBE_DEAD else TUBE,
			if l.state == "dead" then Enum.Material.SmoothPlastic else Enum.Material.Neon, false)
		p.CastShadow = false
		p:SetAttribute("State", l.state)
		p:SetAttribute("Zone", l.zone)
		p:SetAttribute("Dark", l.dark)
		table.insert(panels, p)
	end

	folder:SetAttribute("WallParts", wallParts)
	folder.Parent = workspace
	return { folder = folder, cabinets = cabinets, panels = panels }
end

return WorldBuild
