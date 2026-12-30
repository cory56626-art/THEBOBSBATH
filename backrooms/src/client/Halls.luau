--!strict
--!native
-- Puts up the walls and lamps around you, and further off the ones you can see, and takes down what is far behind.
-- The place is far too big to have all of it on a phone at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rooms = require(Shared:WaitForChild("Rooms"))
local Assets = require(Shared:WaitForChild("Assets"))
local Place = require(Shared:WaitForChild("Place"))
local Lamps = require(script.Parent:WaitForChild("Lamps"))

local Halls = { up = 0, parts = 0 }
local BLOCK = 48 -- walls go up and come down in blocks of four squares by four
local NEAR = 60 -- this close, everything is up whether you can see it or not, so nothing appears when you come round a corner
local VIEW = 520 -- further than the longest hallway
local RAYS = 20 -- looks in every frame
local LINGER = 4 -- seconds a block stays up after you last could see it
local MOST = 32 -- blocks
local H = Rooms.height
local ACROSS = Rooms.width / BLOCK
local PER = Rooms.piece / BLOCK
local YELLOW, TRIM = Color3.fromRGB(203, 182, 110), Color3.fromRGB(187, 170, 120)

type Block = { x: number, z: number, seen: number, walls: { any }, lamps: { BasePart } }
local parent: Folder
local blocks: { [number]: Block } = {}
local wanted: { [number]: number } = {} -- block, when it was last seen
local standing: { [any]: { part: Model, uses: number } } = {} -- a long wall belongs to every block it goes through
local plans: { [number]: { [number]: { walls: { any }, lamps: { any } } } } = {}
local angle = 0

local function part(name: string, size: Vector3, at: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = at
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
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

function Halls.wall(b: { number }): Model
	local m = Instance.new("Model")
	local sx, sz = b[3] - b[1], b[4] - b[2]
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local w = part("Wall", Vector3.new(sx, H, sz), Vector3.new(cx, H / 2, cz), YELLOW)
	for _, f in { { Enum.NormalId.Front, sx }, { Enum.NormalId.Back, sx }, { Enum.NormalId.Left, sz }, { Enum.NormalId.Right, sz } } do
		paper(w, f[1] :: Enum.NormalId, Assets.wall, 3, 3, 1)
		if f[2] :: number > 1.2 then paper(w, f[1] :: Enum.NormalId, Assets.grime, 12, H, 2) end
	end
	w.Parent = m
	local s = part("Skirting", Vector3.new(sx + 0.072, 0.33, sz + 0.072), Vector3.new(cx, 0.165, cz), TRIM)
	s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = false, false, false, false
	s.Parent = m
	return m
end

local function lamp(l: { number }): Part
	local lit = l[3] > 0
	local p = part(lit and (l[3] == 2 and "Flicker" or "Lit") or "Dead", Vector3.new(3.42, 0.12, 1.62), Vector3.new(l[1], H - 0.03, l[2]), lit and Color3.fromRGB(255, 244, 214) or Color3.fromRGB(128, 118, 92))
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
	return p
end

-- which walls and lamps of a piece belong to which of its blocks
local function plan(px: number, pz: number): { [number]: { walls: { any }, lamps: { any } } }
	local k = px * Rooms.pieces + pz
	local out = plans[k]
	if out then return out end
	out = {}
	for i = 0, PER * PER - 1 do out[i] = { walls = {}, lamps = {} } end
	local piece = Rooms.at(px, pz) :: any
	local x0, z0 = px * Rooms.piece, pz * Rooms.piece
	local function in_(v: number): number return math.clamp(v // BLOCK, 0, PER - 1) end
	for _, list in { piece.walls, piece.pillars } do
		for _, b in list do
			for i = in_(b[1] - x0 + 0.5), in_(b[3] - x0 - 0.5) do
				for j = in_(b[2] - z0 + 0.5), in_(b[4] - z0 - 0.5) do table.insert(out[i * PER + j].walls, b) end
			end
		end
	end
	for _, l in piece.lamps do table.insert(out[in_(l[1] - x0) * PER + in_(l[2] - z0)].lamps, l) end
	plans[k] = out
	return out
end

local function raise(k: number, now: number)
	local bx, bz = k // ACROSS, k % ACROSS
	local p = plan(bx // PER, bz // PER)[(bx % PER) * PER + bz % PER]
	local b: Block = { x = (bx + 0.5) * BLOCK, z = (bz + 0.5) * BLOCK, seen = now, walls = p.walls, lamps = {} }
	for _, w in p.walls do
		local s = standing[w]
		if s then s.uses += 1
		else
			local m = Halls.wall(w)
			m.Parent = parent
			standing[w] = { part = m, uses = 1 }
			Halls.parts += 1
		end
	end
	for _, l in p.lamps do
		local q = lamp(l)
		q.Parent = parent
		table.insert(b.lamps, q)
		Lamps.add(q)
	end
	blocks[k] = b
	Halls.up += 1
end
local function drop(k: number)
	local b = blocks[k]
	blocks[k] = nil
	for _, w in b.walls do
		local s = standing[w]
		s.uses -= 1
		if s.uses == 0 then
			s.part:Destroy()
			standing[w] = nil
			Halls.parts -= 1
		end
	end
	for _, l in b.lamps do
		Lamps.remove(l)
		l:Destroy()
	end
	Halls.up -= 1
end

local function mark(x: number, z: number, now: number)
	local i, j = x // BLOCK, z // BLOCK
	if i >= 0 and j >= 0 and i < ACROSS and j < ACROSS then wanted[i * ACROSS + j] = now end
end
-- everything one straight look goes through, and the wall it ends on
local function cast(x: number, z: number, now: number)
	angle += 2.399963 -- never the same direction twice, and evenly all round
	local dx, dz = math.cos(angle), math.sin(angle)
	local far = Place.reach(x, z, dx, dz, VIEW) + 0.8
	for t = 0, far, 16 do mark(x + dx * t, z + dz * t, now) end
	mark(x + dx * far, z + dz * far, now)
end

function Halls.load(folder: Folder) parent = folder end
-- are the walls up here?
function Halls.there(x: number, z: number): boolean return blocks[x // BLOCK * ACROSS + z // BLOCK] ~= nil end

-- once a frame.  jump: you are suddenly somewhere else, so all of it has to be there at once
function Halls.step(now: number, x: number, z: number, vx: number, vz: number, jump: boolean?)
	for i = (x - NEAR) // BLOCK, (x + NEAR) // BLOCK do
		for j = (z - NEAR) // BLOCK, (z + NEAR) // BLOCK do
			local cx, cz = math.clamp(x, i * BLOCK, (i + 1) * BLOCK), math.clamp(z, j * BLOCK, (j + 1) * BLOCK)
			if (cx - x) ^ 2 + (cz - z) ^ 2 < NEAR * NEAR then mark((i + 0.5) * BLOCK, (j + 0.5) * BLOCK, now) end
		end
	end
	for n = 1, jump and 700 or RAYS do
		-- half the looks are from where you will be in a moment, so round the corner it is already there
		if n % 2 == 0 then
			local a = angle * 0.37
			local px, pz = x + vx * 0.5 + math.cos(a) * 5, z + vz * 0.5 + math.sin(a) * 5
			if Place.clear(x, z, px, pz) then cast(px, pz, now) else cast(x, z, now) end
		else
			cast(x, z, now)
		end
	end
	-- the nearest that is missing goes up first; one a frame, so it never costs you a frame
	local pick, best = nil, math.huge
	for k, seen in wanted do
		if blocks[k] then blocks[k].seen = seen
		elseif now - seen > 1 then wanted[k] = nil
		elseif jump then raise(k, now)
		else
			local d = ((k // ACROSS + 0.5) * BLOCK - x) ^ 2 + ((k % ACROSS + 0.5) * BLOCK - z) ^ 2
			if d < best then pick, best = k, d end
		end
	end
	if pick then raise(pick, now) end
	-- and what you haven't seen for a while comes down, one a frame as well
	local worst, old = nil, now - (Halls.up > MOST and 1.5 or LINGER)
	for k, b in blocks do
		if b.seen < old then worst, old = k, b.seen end
	end
	if jump then
		for k, b in blocks do if b.seen < now then drop(k) end end
	elseif worst then
		drop(worst)
	end
	if worst then wanted[worst] = nil end
end
return Halls
