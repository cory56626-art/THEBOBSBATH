--!strict
--!native
-- Puts up the walls and lamps around you, and further off the ones you can see, and takes down what is far behind.
-- The place is far too big to have all of it on a phone at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rooms = require(Shared:WaitForChild("Rooms"))
local Assets = require(Shared:WaitForChild("Assets"))
local paper = require(Shared:WaitForChild("Paper"))
local Tone = require(Shared:WaitForChild("Tone"))
local Place = require(Shared:WaitForChild("Place"))
local Pools = require(Shared:WaitForChild("Pools"))
local Street = require(Shared:WaitForChild("Street"))
local Finds = require(Shared:WaitForChild("Finds"))
local Office = require(Shared:WaitForChild("Office"))
local Glow = require(Shared:WaitForChild("Glow"))
local Hinges = require(script.Parent:WaitForChild("Hinges"))
local Lamps = require(script.Parent:WaitForChild("Lamps"))
local Glass = require(script.Parent:WaitForChild("Glass"))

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
local FAST = 6 -- walls and such that go up in one frame, whatever it takes.  More if there is time
local TIME = 0.0008 -- seconds
local SHINE, RIPPLES = 130, 75 -- studs: nearer than this the light from the water moves over the ceiling, and over the walls
local YELLOW, TRIM = Color3.fromRGB(203, 182, 110), Color3.fromRGB(187, 170, 120)

type Block = { x: number, z: number, seen: number, walls: { any }, lamps: { BasePart } }
local parent: Folder
local blocks: { [number]: Block } = {}
local wanted: { [number]: number } = {} -- block, when it was last seen
local standing: { [any]: { part: Instance?, uses: number } } = {} -- a long wall belongs to every block it goes through
local plans: { [number]: { [number]: { walls: { any }, lamps: { any } } } } = {}
local queue: { any }, head: number = {}, 1 -- still to be put up
local rubbish: { Instance } = {}
local shine: { [any]: { gui: SurfaceGui, one: ImageLabel, two: ImageLabel, x: number, z: number, reach: number, b: any, wall: boolean, near: boolean, look: number } } = {}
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
-- the shade a wall throws on the floor all round its foot, without which it looks like cardboard
local SHADE = 1.5 -- studs
local function shade(cx: number, cz: number, sx: number, sz: number): Part
	local p = part("Shade", Vector3.new(sx + 2 * SHADE, 0.05, sz + 2 * SHADE), Vector3.new(cx, 0, cz), TRIM)
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Top
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 16
	g.LightInfluence = 0
	g.MaxDistance = 120
	g.Active = false
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.Image = "rbxassetid://" .. Assets.shade
	l.ScaleType = Enum.ScaleType.Slice
	l.SliceCenter = Rect.new(63, 63, 65, 65)
	l.SliceScale = SHADE * 16 / 60
	l.Size = UDim2.fromScale(1, 1)
	l.Parent = g
	g.Parent = p
	return p
end

local function rgb(c: { number }): Color3 return Color3.fromRGB(math.round(c[1]), math.round(c[2]), math.round(c[3])) end
-- one side of a wall between the yellow rooms and whatever is behind it: in the office it is painted, everywhere else there is paper on it
local PAINT = rgb(Office.paint)
local SIDE: { [Enum.NormalId]: Vector3 } = { [Enum.NormalId.Front] = -Vector3.zAxis, [Enum.NormalId.Back] = Vector3.zAxis, [Enum.NormalId.Left] = -Vector3.xAxis, [Enum.NormalId.Right] = Vector3.xAxis }
local function side(p: BasePart, face: Enum.NormalId, grime: number?): (Texture, boolean)
	local n = SIDE[face]
	local q = p.Position + n * (p.Size / 2 + Vector3.one * 0.3)
	if Office.inside(q.X, q.Z) then
		local t = paper(p, face, "plaster", 12, 12, 1)
		t.Color3 = PAINT
		p.Color = Tone("plaster", PAINT)
		return t, true
	end
	local t = paper(p, face, "wall", 3, 3, 1)
	-- the wallpaper loses its colour the nearer you are to the office
	local near = Office.near(q.X, q.Z)
	if near > 0 then t.Color3 = Color3.new(1, 1, 1):Lerp(Color3.new(0.82, 0.9, 1), near * near) end
	if grime then paper(p, face, "grime", 12, grime, 2) end
	return t, false
end
-- a wall of the yellow rooms, or one of the big room round the street: those go up and up (y1), into the dark.  tint: the paper is another colour there
function Halls.wall(b: any): Model
	local high = b.y1 or H
	local m = Instance.new("Model")
	local sx, sz = b[3] - b[1], b[4] - b[2]
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local w = part("Wall", Vector3.new(sx, high, sz), Vector3.new(cx, high / 2, cz), YELLOW)
	for _, f in { { Enum.NormalId.Front, sx, 4 }, { Enum.NormalId.Back, sx, 8 }, { Enum.NormalId.Left, sz, 1 }, { Enum.NormalId.Right, sz, 2 } } do
		if bit32.band(b.mask or 15, f[3] :: number) == 0 then continue end
		local t, painted = side(w, f[1] :: Enum.NormalId, f[2] :: number > 1.2 and high or nil)
		if b.tint and not painted then t.Color3 = rgb(b.tint) end
		if b.y1 and not b.half then paper(w, f[1] :: Enum.NormalId, "gloom", 12, high, 3) end
	end
	w.Parent = m
	if b.half then
		local c = part("Cap", Vector3.new(sx + 0.14, 0.16, sz + 0.14), Vector3.new(cx, high + 0.04, cz), TRIM)
		c.CanQuery, c.CanTouch = false, false
		c.Parent = m
	end
	local s = part("Skirting", Vector3.new(sx + 0.072, 0.33, sz + 0.072), Vector3.new(cx, 0.165, cz), TRIM)
	s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = false, false, false, false
	s.Parent = m
	shade(cx, cz, sx, sz).Parent = m
	return m
end

-- THE POOL ROOMS (Pools).  Which sides somebody can see: 1 west, 2 east, 4 north, 8 south
local TILE, MOSAIC = Color3.fromRGB(222, 230, 226), Color3.fromRGB(104, 160, 172)
local SIDES = { { 1, Enum.NormalId.Left }, { 2, Enum.NormalId.Right }, { 4, Enum.NormalId.Front }, { 8, Enum.NormalId.Back } }
local function block(b: any, color: Color3): Part
	return part("Pool", Vector3.new(b[3] - b[1], b.y1 - b.y0, b[4] - b[2]), Vector3.new((b[1] + b[3]) / 2, (b.y0 + b.y1) / 2, (b[2] + b[4]) / 2), color)
end
local function tiles(p: BasePart, mask: number, id: string)
	for _, s in SIDES do
		if bit32.band(mask, s[1] :: number) ~= 0 then paper(p, s[2] :: Enum.NormalId, id, 3, 3, 1) end
	end
end
-- the light the water throws on the ceiling: two of the same picture sliding over each other
local DOTS, WIDTH = 10, 21 -- dots to a stud, studs to a picture
local function shimmer(p: BasePart, b: any, face: Enum.NormalId?)
	local g = Instance.new("SurfaceGui")
	local kind = (Glow.kinds :: any)[b.light or "dim"]
	g.Face = face or Enum.NormalId.Bottom
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = DOTS
	g.LightInfluence = 0
	g.ClipsDescendants = true
	g.MaxDistance = 0
	g.Active = false
	local out = {}
	for i = 1, 2 do
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency = 1
		l.Image = "rbxassetid://" .. Assets.shimmer
		l.ImageTransparency = kind.ripple
		l.ImageColor3 = Color3.new(kind.tint[1], kind.tint[2], kind.tint[3])
		l.ScaleType = Enum.ScaleType.Tile
		l.TileSize = UDim2.fromOffset(WIDTH * DOTS, WIDTH * DOTS)
		l.Size = UDim2.new(1, WIDTH * DOTS, 1, WIDTH * DOTS)
		if face then -- clearest just above the water, and gone further up
			local fade = Instance.new("UIGradient")
			fade.Rotation = 90
			fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.62), NumberSequenceKeypoint.new(0.9, 0), NumberSequenceKeypoint.new(1, 0) })
			fade.Parent = l
		end
		l.Parent = g
		out[i] = l
	end
	g.Parent = p
	shine[b] = { gui = g, one = out[1], two = out[2], x = (b[1] + b[3]) / 2, z = (b[2] + b[4]) / 2, reach = face and RIPPLES or SHINE, b = b, wall = face ~= nil, near = true, look = 0 }
end
local shapes: { [string]: MeshPart } = {}
for _, f in { "Pool", "Street", "Finds", "Office", "Telly" } do
	for _, p in ReplicatedStorage:WaitForChild("Bodies"):WaitForChild(f):GetChildren() do shapes[p.Name] = p :: MeshPart end
end
local MAKE: { [string]: (any) -> Instance } = {
	tile = function(b)
		local p = block(b, TILE)
		tiles(p, b.mask, "tile")
		return p
	end,
	floor = function(b)
		local p = block(b, b.y1 == 0 and TILE or MOSAIC)
		paper(p, Enum.NormalId.Top, b.y1 == 0 and "tile" or "mosaic", 3, 3, 1)
		tiles(p, b.mask, "mosaic")
		p.CastShadow = false
		return p
	end,
	ceiling = function(b)
		local p = block(b, TILE)
		paper(p, Enum.NormalId.Bottom, "tile", 3, 3, 1)
		tiles(p, b.mask, "tile")
		p.CastShadow = false
		if b.wet then shimmer(p, b) end
		return p
	end,
	ripple = function(b)
		local p = part("Ripple", Vector3.new(b[3] - b[1], b.y1 - b.y0, b[4] - b[2]), Vector3.new((b[1] + b[3]) / 2, (b.y0 + b.y1) / 2, (b[2] + b[4]) / 2), TILE)
		p.Transparency = 1
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		shimmer(p, b, b.di == 1 and Enum.NormalId.Right or b.di == -1 and Enum.NormalId.Left or b.dj == 1 and Enum.NormalId.Back or Enum.NormalId.Front)
		return p
	end,
	rim = function(b)
		local p = block(b, TILE)
		paper(p, Enum.NormalId.Top, "tile", 3, 3, 1)
		tiles(p, 15, "tile")
		-- nobody falls down a well
		local guard = part("Guard", Vector3.new(b[3] - b[1], 9, b[4] - b[2]), Vector3.new((b[1] + b[3]) / 2, b.y1 + 4.5, (b[2] + b[4]) / 2), TILE)
		guard.Transparency = 1
		guard.CanQuery, guard.CanTouch, guard.CastShadow = false, false, false
		guard.Parent = p
		return p
	end,
	bottom = function(b)
		local p = block(b, MOSAIC)
		paper(p, Enum.NormalId.Top, "mosaic", 3, 3, 1)
		return p
	end,
	-- the round ones are single shapes (tools/arches.py)
	column = function(b)
		local p = shapes["Column" .. b.y1]:Clone()
		p.CFrame = CFrame.new((b[1] + b[3]) / 2, (b.y0 + b.y1) / 2, (b[2] + b[4]) / 2)
		return p
	end,
	arch = function(b)
		local p = shapes[b.shape]:Clone()
		p.CFrame = CFrame.new(b.x, b.y + p.Size.Y / 2, b.z) * CFrame.Angles(0, b.across and math.pi / 2 or 0, 0)
		return p
	end,
}
-- THE STREET AND THE HOUSE (Street)
local TOP = Street.top
local function papers(p: BasePart, mask: number, id: string, u: number, v: number, layer: number)
	for _, s in SIDES do
		if bit32.band(mask, s[1] :: number) ~= 0 then paper(p, s[2] :: Enum.NormalId, id, u, v, layer) end
	end
end
local function ghost(p: BasePart)
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
end
MAKE.tall = function(b) return Halls.wall(b) end
-- the wall over a way in
MAKE.head = function(b)
	local p = block(b, YELLOW)
	papers(p, b.mask, "wall", 3, 3, 1)
	papers(p, b.mask, "grime", 12, TOP, 2)
	papers(p, b.mask, "gloom", 12, TOP, 3)
	return p
end
MAKE.boards = function(b)
	local p = block(b, Color3.fromRGB(214, 202, 178))
	papers(p, b.mask, "boards", 4.4, 4.4, 1)
	return p
end
MAKE.wood = function(b)
	local p = block(b, rgb(b.color))
	p.CanCollide = false
	return p
end
MAKE.rail = MAKE.wood
-- a mattress
MAKE.soft = function(b)
	local p = block(b, rgb(b.tint))
	p.CanCollide = false
	tiles(p, 15, "cloth")
	paper(p, Enum.NormalId.Top, "cloth", 3, 3, 1)
	return p
end
MAKE.slab = function(b)
	local p = block(b, Tone("concrete"))
	paper(p, Enum.NormalId.Top, "concrete", 12, 12, 1)
	return p
end
MAKE.wire = function(b)
	local p = block(b, Color3.fromRGB(176, 174, 164))
	p.Transparency = 1
	ghost(p)
	papers(p, b.mask, "wire", 0.5, 0.5, 1)
	return p
end
MAKE.guard = function(b)
	local p = block(b, YELLOW)
	p.Name, p.Transparency = "Guard", 1
	p.CanQuery, p.CanTouch, p.CastShadow = false, false, false
	return p
end
MAKE.window = function(b)
	local p = block(b, Color3.fromRGB(14, 14, 13))
	papers(p, b.mask, "window", b[3] - b[1], b.y1 - b.y0, 1)
	Glass.on(p, b)
	return p
end
MAKE.thing = function(b)
	local p = shapes[b.shape]:Clone()
	local at = CFrame.new(b.x, b.y, b.z) * CFrame.Angles(0, b.yaw, 0)
	p.CFrame = at * CFrame.Angles(b.tip, 0, b.roll)
	if b.color then p.Color = rgb(b.color) end -- the others have theirs already
	if b.scale then p.Size *= b.scale end
	p.CanCollide = b.solid ~= false
	p.CastShadow = not (b.flat or b.glow or b.far)
	if b.glow then p.Material = Enum.Material.Neon end
	if b.foot then
		-- the dark it stands in
		local s = shade(0, 0, b.foot[1], b.foot[2])
		s.CFrame = CFrame.new(b.x, 0, b.z) * CFrame.Angles(0, b.yaw, 0)
		s.Parent = p
	end
	return p
end
-- THE PLACES TO FIND (Finds)
-- something flat with a picture on it.  ghost: nobody bumps into it
MAKE.panel = function(b)
	local p = block(b, b.tint and rgb(b.tint) or YELLOW)
	p.Name = "Panel"
	local u = b.u or 3
	for _, s in SIDES do
		if bit32.band(b.mask, s[1] :: number) ~= 0 then
			local t = paper(p, s[2] :: Enum.NormalId, b.pic, u, u, 1)
			if b.tint then t.Color3 = rgb(b.tint) end
			p.Color = Tone(b.pic, t.Color3)
		end
	end
	if b.ghost then
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	elseif b.y0 == 0 then
		shade((b[1] + b[3]) / 2, (b[2] + b[4]) / 2, b[3] - b[1], b[4] - b[2]).Parent = p
	end
	return p
end
MAKE.dark = function(b)
	local p = block(b, Color3.fromRGB(5, 5, 4))
	p.Name, p.Reflectance = "Dark", 0
	ghost(p)
	return p
end
-- it gets darker the further down you look: thin black sheets, one under the other
MAKE.murk = function(b)
	local p = block(b, Color3.new(0, 0, 0))
	p.Name, p.Transparency = "Murk", 0.55
	ghost(p)
	return p
end
MAKE.roof = function(b)
	local tint = b.pale and Color3.new(0.42, 0.37, 0.28) or Color3.new(0.26, 0.24, 0.12)
	local p = block(b, Tone("ceiling", tint))
	p.Name = "Roof"
	paper(p, Enum.NormalId.Bottom, "ceiling", 14.4, 14.4, 1).Color3 = tint
	ghost(p)
	return p
end
-- carpet over nothing
MAKE.flap = function(b)
	local p = block(b, Color3.fromRGB(131, 114, 78))
	p.Name = "Flap"
	paper(p, Enum.NormalId.Top, "carpet", 4, 4, 1).Color3 = Color3.new(0.94, 0.94, 0.93)
	ghost(p)
	return p
end
-- the light behind the door, and what drifts up in it
MAKE.shine = function(b)
	local p = block(b, rgb(b.color))
	p.Name, p.Material = "Shine", Enum.Material.Neon
	ghost(p)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxassetid://" .. Assets.halo
	e.Color = ColorSequence.new(Color3.fromRGB(150, 255, 180))
	e.Size = NumberSequence.new(0.09, 0.02)
	e.Transparency = NumberSequence.new(0.25, 1)
	e.LightEmission, e.LightInfluence = 1, 0
	e.EmissionDirection = Enum.NormalId.Back
	e.Rate, e.Speed, e.SpreadAngle = 14, NumberRange.new(0.4, 1.3), Vector2.new(50, 50)
	e.Lifetime, e.Acceleration = NumberRange.new(2, 4.5), Vector3.new(0, 0.5, 0)
	e.Parent = p
	return p
end
-- THE OFFICE (Office).  Its walls are painted, with a dark strip along the floor
local SKIRT = Color3.fromRGB(58, 58, 60)
local function skirting(b: any): Part
	local s = part("Skirting", Vector3.new(b[3] - b[1] + 0.06, 0.36, b[4] - b[2] + 0.06), Vector3.new((b[1] + b[3]) / 2, 0.18, (b[2] + b[4]) / 2), SKIRT)
	s.CanCollide, s.CanQuery, s.CanTouch, s.CastShadow = false, false, false, false
	return s
end
local function painted(p: BasePart, mask: number, tint: { number }?)
	p.Color = Tone("plaster", rgb(tint or Office.paint))
	for _, s in SIDES do
		if bit32.band(mask, s[1] :: number) ~= 0 then paper(p, s[2] :: Enum.NormalId, "plaster", 12, 12, 1).Color3 = rgb(tint or Office.paint) end
	end
end
MAKE.drywall = function(b)
	local m = Instance.new("Model")
	local sx, sz = b[3] - b[1], b[4] - b[2]
	local cx, cz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local w = part("Wall", Vector3.new(sx, H, sz), Vector3.new(cx, H / 2, cz), PAINT)
	painted(w, 15, b.tint)
	w.Parent = m
	skirting(b).Parent = m
	shade(cx, cz, sx, sz).Parent = m
	return m
end
-- a bit of one, from y0 to y1.  foot: it stands on the floor
MAKE.drypiece = function(b)
	local p = block(b, rgb(b.tint or Office.paint))
	p.Name = "Wall"
	painted(p, b.mask, b.tint)
	if b.foot then skirting(b).Parent = p end
	return p
end
-- the thin walls round the desks: fabric, and a rail on top
MAKE.felt = function(b)
	local p = block({ b[1], b[2], b[3], b[4], y0 = 0.3, y1 = b.y1 }, Tone("felt", Color3.fromRGB(146, 155, 159)))
	p.Name = "Felt"
	local flat = b[3] - b[1] > b[4] - b[2]
	for _, n in flat and { Enum.NormalId.Front, Enum.NormalId.Back } or { Enum.NormalId.Left, Enum.NormalId.Right } do paper(p, n, "felt", 3, 3, 1).Color3 = Color3.fromRGB(146, 155, 159) end
	local rail = part("Cap", Vector3.new(b[3] - b[1] + 0.06, 0.12, b[4] - b[2] + 0.06), Vector3.new((b[1] + b[3]) / 2, b.y1 + 0.04, (b[2] + b[4]) / 2), SKIRT)
	rail.CanCollide, rail.CanQuery, rail.CanTouch = false, false, false
	rail.Parent = p
	return p
end
-- a window in a wall inside.  black: from one side it is a black window, and whoever is on the other side looks out
MAKE.pane = function(b)
	local m = Instance.new("Model")
	local low, high = 2.8, 7.9
	local flat = b[3] - b[1] > b[4] - b[2]
	local function bit_(y0: number, y1: number): Part
		local p = MAKE.drypiece({ b[1], b[2], b[3], b[4], y0 = y0, y1 = y1, mask = flat and 12 or 3, tint = b.tint, foot = y0 == 0 }) :: Part
		p.Parent = m
		return p
	end
	bit_(0, low) bit_(high, H)
	local mx, mz = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	local glass = part("Glass", Vector3.new(flat and b[3] - b[1] or 0.08, high - low, flat and 0.08 or b[4] - b[2]), Vector3.new(mx, (low + high) / 2, mz), Color3.fromRGB(150, 166, 172))
	glass.Transparency, glass.CastShadow, glass.CanQuery = 0.9, false, false
	if b.black then
		-- a picture on something you can't see is there from its own side only
		glass.Transparency = 1
		paper(glass, Enum.NormalId.Front, "window", b[3] - b[1], high - low, 1)
	end
	glass.Parent = m
	for _, y in { low + 0.06, high - 0.06 } do
		local bar = part("Cap", Vector3.new(b[3] - b[1] + (flat and 0 or 0.1), 0.12, b[4] - b[2] + (flat and 0.1 or 0)), Vector3.new(mx, y, mz), SKIRT)
		bar.CanCollide, bar.CanQuery, bar.CanTouch, bar.CastShadow = false, false, false, false
		bar.Parent = m
	end
	shade(mx, mz, b[3] - b[1], b[4] - b[2]).Parent = m
	return m
end
-- where a panel of the ceiling has come down, and where something heavy stood on the carpet for twenty years
MAKE.hole = function(b)
	local p = block(b, Color3.fromRGB(9, 9, 9))
	p.Name = "Hole"
	ghost(p)
	return p
end
MAKE.mark = function(b)
	local p = block(b, Color3.fromRGB(20, 24, 14))
	p.Name, p.Transparency = "Mark", 0.72
	ghost(p)
	return p
end
-- something that shines without lighting anything up
MAKE.bright = function(b)
	local p = block(b, rgb(b.color))
	p.Name, p.Material = "Bright", Enum.Material.Neon
	ghost(p)
	return p
end

-- A CRAWL SPACE (Nooks).  What the wall has been boxed in with, and everything over the hole: the ceiling in there is the bottom of it
MAKE.partition = function(b) return Halls.wall({ b[1], b[2], b[3], b[4] }) end
MAKE.lid = function(b)
	local p = block(b, YELLOW)
	p.Name, p.CollisionGroup = "Hatch", "Hatch"
	side(p, b.oz == 1 and Enum.NormalId.Back or b.oz == -1 and Enum.NormalId.Front or b.ox == 1 and Enum.NormalId.Right or Enum.NormalId.Left, H)
	local under = part("Bit", Vector3.new(b[3] - b[1] + 0.03, 0.1, b[4] - b[2] + 0.03), Vector3.new((b[1] + b[3]) / 2, b.y0 - 0.02, (b[2] + b[4]) / 2), Color3.fromRGB(84, 68, 44))
	paper(under, Enum.NormalId.Bottom, "boards", 4.4, 4.4, 1).Color3 = Color3.fromRGB(150, 118, 78)
	for _, n in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do paper(under, n, "boards", 4.4, 4.4, 1).Color3 = Color3.fromRGB(170, 138, 94) end
	ghost(under)
	under.Parent = p
	return p
end

-- the wall over a crawl hole.  Somebody on their knees goes through under it (client Main)
local function hatch(b: any): Instance
	local low, sx, sz = Rooms.hole, b[3] - b[1], b[4] - b[2]
	local p = part("Hatch", Vector3.new(sx, H - low, sz), Vector3.new((b[1] + b[3]) / 2, (H + low) / 2, (b[2] + b[4]) / 2), YELLOW)
	p.CollisionGroup = "Hatch"
	for _, n in sx > sz and { Enum.NormalId.Front, Enum.NormalId.Back } or { Enum.NormalId.Left, Enum.NormalId.Right } do
		side(p, n, H)
	end
	return p
end
-- a door (Hinges), and the bit of wall over it
local function doorway(b: any): Instance
	local m = Hinges.hang(b)
	local low, sx, sz = 8.48, b[3] - b[1], b[4] - b[2]
	local p = part("Lintel", Vector3.new(sx, H - low, sz), Vector3.new((b[1] + b[3]) / 2, (H + low) / 2, (b[2] + b[4]) / 2), YELLOW)
	for _, n in b.flat and { Enum.NormalId.Front, Enum.NormalId.Back } or { Enum.NormalId.Left, Enum.NormalId.Right } do
		side(p, n, H)
	end
	p.Parent = m
	return m
end
local function put(b: any): Instance
	local make = b.kind and MAKE[b.kind] or b.crawl and hatch or b.door and doorway or Halls.wall
	return make(b)
end
-- one of each, to have the pictures here before they are needed
function Halls.samples(): { Instance }
	local b = { 0, 0, 3, 3, y0 = 0, y1 = 3, mask = 15 }
	local out: { Instance } = { Halls.wall({ 0, 0, 0.6, 12 }), MAKE.tile(b), MAKE.bottom(b) }
	local i = Instance.new("ImageLabel")
	i.Image = "rbxassetid://" .. Assets.shimmer
	table.insert(out, i)
	table.insert(out, Halls.lamp({ 0, 0, 1 }))
	table.insert(out, Halls.lamp({ 0, 0, 0 }))
	for _, p in ReplicatedStorage:WaitForChild("Bodies"):WaitForChild("Doors"):GetChildren() do table.insert(out, p) end
	for _, p in shapes do table.insert(out, p) end
	b.color, b.y1 = { 255, 255, 255 }, 3
	for _, k in { "tall", "head", "boards", "slab", "wire" } do table.insert(out, MAKE[k](b)) end
	table.insert(out, MAKE.felt(b))
	for _, k in { "plaster", "olive" } do
		b.pic = k
		table.insert(out, MAKE.panel(b))
	end
	for _, k in { "mustard", "asphalt", "beige" } do
		local p = part("Floor", Vector3.one, Vector3.zero, YELLOW)
		paper(p, Enum.NormalId.Top, k, 4, 4, 1)
		table.insert(out, p)
	end
	local w = Instance.new("ImageLabel")
	w.Image = "rbxassetid://" .. Assets.window
	table.insert(out, w)
	return out
end

-- the flat head of a street lamp, and the light in the lantern by the door
local function streetLamp(l: any): Part
	local how = Glow(l)
	local p = part("Lit", l.post and Vector3.new(2.2, 0.1, 0.74) or Vector3.new(0.1, 0.1, 0.1), Vector3.new(l[1], l.y, l[2]), Color3.fromRGB(255, 248, 226))
	ghost(p)
	local g: any
	if l.post then
		p.Material = Enum.Material.Neon
		g = Instance.new("SpotLight")
		g.Face, g.Angle = Enum.NormalId.Bottom, 106
	else
		p.Transparency = 1
		g = Instance.new("PointLight")
	end
	g.Name = "Glow"
	g.Color, g.Range, g.Brightness = Color3.new(how.color[1], how.color[2], how.color[3]), how.range, how.power
	g.Enabled, g.Shadows = false, false
	g.Parent = p
	p:SetAttribute("Far", how.far)
	return p
end

-- a lamp of one of the places to find, or only its light
local function findLamp(l: any): Part
	local how = Glow(l)
	if l.battery then
		-- the lantern in a crawl space (Nooks): it shines out of the hole
		local p = part("Lit", Vector3.new(0.1, 0.1, 0.1), Vector3.zero, YELLOW)
		p.CFrame = CFrame.lookAt(Vector3.new(l[1], l.y, l[2]), Vector3.new(l[1] + l.ox, l.y - 0.12, l[2] + l.oz))
		p.Transparency = 1
		ghost(p)
		local g = Instance.new("SpotLight")
		g.Name, g.Face, g.Angle = "Glow", Enum.NormalId.Front, 130
		g.Color, g.Range, g.Brightness = Color3.new(how.color[1], how.color[2], how.color[3]), how.range, how.power
		g.Enabled, g.Shadows = false, false
		g.Parent = p
		p:SetAttribute("Far", how.far)
		p:SetAttribute("Battery", true)
		return p
	end
	local p = part("Lit", Vector3.new(l.w or 0.1, 0.12, l.d or 0.1), Vector3.new(l[1], l.y - (l.w and 0.05 or 0), l[2]), Color3.fromRGB(255, 252, 226))
	ghost(p)
	local g: any
	if l.w then
		p.Material = Enum.Material.Neon
		g = Instance.new("SurfaceLight")
		g.Face, g.Angle = Enum.NormalId.Bottom, 170
	else
		p.Transparency = 1
		g = Instance.new("PointLight")
	end
	g.Name = "Glow"
	g.Color, g.Range, g.Brightness = Color3.new(how.color[1], how.color[2], how.color[3]), how.range, how.power
	g.Enabled, g.Shadows = false, false
	g.Parent = p
	p:SetAttribute("Far", how.far)
	p:SetAttribute("Door", l.behind and l.behind.door)
	return p
end

-- a window of the office: what shines stands outside it, so the blinds throw their shadows into the room
local function daylight(l: any): Part
	local how = Glow(l)
	local p = part(l[3] == 2 and "Flicker" or "Lit", Vector3.new(l.east and 0.1 or l.w, l.high, l.east and l.w or 0.1), Vector3.new(l.px, l.y, l.pz), Color3.fromRGB(118, 133, 148)) -- dull: you can look into it
	p.Material = Enum.Material.Neon
	ghost(p)
	local g = Instance.new("SurfaceLight")
	g.Name = "Glow"
	g.Face, g.Angle = l.east and Enum.NormalId.Left or Enum.NormalId.Back, 130
	g.Color, g.Range, g.Brightness = Color3.new(how.color[1], how.color[2], how.color[3]), how.range, how.power
	g.Enabled, g.Shadows = false, false
	g.Parent = p
	p:SetAttribute("Far", how.far)
	p:SetAttribute("At", Vector3.new(l[1], l.y, l[2])) -- it hangs outside the wall: from there nobody could see it
	p:SetAttribute("Window", l.east and l.k or -1 - l.k)
	return p
end

-- nothing you can touch, and nothing the light of other lamps falls through
local function bit(parent: Instance, size: Vector3, at: Vector3, color: Color3, shadow: boolean): Part
	local p = part("Bit", size, at, color)
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, shadow
	p.Parent = parent
	return p
end
local SUN = Vector3.new(Pools.sun[1], Pools.sun[2], Pools.sun[3])
local PANE, IRON = Color3.fromRGB(244, 250, 255), Color3.fromRGB(92, 100, 100)
-- a hole in the ceiling with bars across it, and daylight falling through.  What shines is above the ceiling, so the edge of the hole and the bars throw real shadows
local function sunLamp(l: any): Part
	local x, y, z, w = l[1], l.y, l[2], l.size
	local p = part("Lit", Vector3.new(0.2, 0.2, 0.2), Vector3.zero, PANE)
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.CFrame = CFrame.lookAt(Vector3.new(x, y, z) - SUN, Vector3.new(x, y, z), Vector3.xAxis)
	local pane = bit(p, Vector3.new(w, 0.1, w), Vector3.new(x, y - 0.06, z), PANE, false)
	pane.Material = Enum.Material.Neon
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local a, b = d[1], d[2]
		-- round the hole: unseen, inside the ceiling, and the frame that hangs out of it
		bit(p, Vector3.new(a ~= 0 and 5 or w + 10, 0.4, b ~= 0 and 5 or w + 10), Vector3.new(x + a * (w / 2 + 2.5), y + 0.5, z + b * (w / 2 + 2.5)), TILE, true)
		bit(p, Vector3.new(a ~= 0 and 0.45 or w + 0.9, 0.9, b ~= 0 and 0.45 or w + 0.9), Vector3.new(x + a * (w / 2 + 0.22), y - 0.45, z + b * (w / 2 + 0.22)), TILE, true)
	end
	for _, q in { -1, 1 } do
		bit(p, Vector3.new(0.26, 0.3, w), Vector3.new(x + q * w / 6, y - 0.3, z), IRON, true)
		bit(p, Vector3.new(w, 0.3, 0.26), Vector3.new(x, y - 0.3, z + q * w / 6), IRON, true)
	end
	-- the air it falls through
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = p, p
	a.WorldPosition, b.WorldPosition = Vector3.new(x, y - 0.2, z), Vector3.new(x, y, z) + SUN * ((y + 0.6) / -SUN.Y)
	local ray = Instance.new("Beam")
	ray.Attachment0, ray.Attachment1 = a, b
	ray.Width0, ray.Width1 = w * 1.05, w * (1 + y / -SUN.Y) * 1.05
	ray.Texture, ray.TextureMode, ray.TextureLength, ray.TextureSpeed = "rbxassetid://" .. Assets.shaft, Enum.TextureMode.Stretch, 1, 0
	ray.FaceCamera, ray.Segments = true, 1
	ray.LightEmission, ray.LightInfluence = 1, 0
	ray.Color = ColorSequence.new(Color3.fromRGB(226, 240, 246))
	ray.Transparency = NumberSequence.new(0.84, 0.95)
	ray.Parent = p
	return p
end
-- what shines, without anything to see
local function bare(l: any, height: number): Part
	local p = part("Lit", Vector3.new(0.2, 0.2, 0.2), Vector3.new(l[1], height, l[2]), PANE)
	p.Transparency = 1
	return p
end
-- a round lamp in the bottom of the pool
local function bedLamp(l: any, height: number): Part
	local c = (Glow.water :: any)[l.pool]
	local p = bare(l, height)
	local disc = bit(p, Vector3.new(0.12, l.size, l.size), Vector3.new(l[1], l.y + 0.05, l[2]), Color3.new(0.6 + 0.4 * c[1], 0.6 + 0.4 * c[2], 0.6 + 0.4 * c[3]), false)
	disc.Shape, disc.Material = Enum.PartType.Cylinder, Enum.Material.Neon
	disc.CFrame = CFrame.new(disc.Position) * CFrame.Angles(0, 0, math.pi / 2)
	local ring = bit(p, Vector3.new(0.1, l.size + 0.5, l.size + 0.5), Vector3.new(l[1], l.y + 0.03, l[2]), IRON, false)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame = CFrame.new(ring.Position) * CFrame.Angles(0, 0, math.pi / 2)
	return p
end
local function poolLamp(l: any): Part
	local deep = l.deep
	local p: Part
	if l.pool == "lamp" or deep then
		p = part(deep and "Deep" or l[3] == 0 and "Dead" or l[3] == 2 and "Flicker" or "Lit", Vector3.new(l.size, 0.12, l.size), Vector3.new(l[1], l.y - (deep and 0 or 0.05), l[2]), deep and Color3.fromRGB(120, 232, 222) or l[3] == 0 and Color3.fromRGB(112, 118, 114) or Color3.fromRGB(255, 246, 226))
		if l[3] ~= 0 then p.Material = Enum.Material.Neon end
	end
	if l[3] == 0 then
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		return p
	end
	local how = Glow(l)
	local g: any
	if l.pool == "sun" then
		p = sunLamp(l)
		g = Instance.new("SpotLight")
		g.Face, g.Angle = Enum.NormalId.Front, 52
	else
		p = p or (l.size > 2 and bedLamp(l, how.y) or bare(l, how.y))
		if how.round or deep then g = Instance.new("PointLight")
		else
			g = Instance.new("SurfaceLight")
			g.Face, g.Angle = Enum.NormalId.Bottom, 160
		end
	end
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	g.Color, g.Range, g.Brightness = Color3.new(how.color[1], how.color[2], how.color[3]), how.range, how.power
	g.Name = "Glow"
	g.Enabled, g.Shadows = false, false
	g.Parent = p
	p:SetAttribute("Far", how.far)
	p:SetAttribute("Soft", l.pool == "sky") -- light thrown back by everything round it has no shadow
	return p
end

-- one in the yellow rooms: a sheet of milky plastic with two tubes behind it, and its light on the panels round it (a lamp that shines down lights
-- no ceiling, so that is a picture)
function Halls.lamp(l: any): Part
	if l.window then return daylight(l) end
	if l.glow then return findLamp(l) end
	if l.post or l.lantern then return streetLamp(l) end
	if l.y then return poolLamp(l) end
	local lit = l[3] > 0
	local p = part(lit and (l[3] == 2 and "Flicker" or "Lit") or "Dead", Vector3.new(3.42, 0.12, 1.62), Vector3.new(l[1], H - 0.02, l[2]), lit and (l.cold and Color3.fromRGB(232, 244, 255) or Color3.fromRGB(255, 247, 226)) or Color3.fromRGB(96, 92, 80))
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	if lit then
		if l.cold then p:SetAttribute("Far", 3) end -- the office (Lamps, ACROSS)
		p.Material = Enum.Material.Neon
		local s = Instance.new("SurfaceLight")
		s.Name = "Glow"
		s.Face = Enum.NormalId.Bottom
		local how = Glow(l)
		s.Color, s.Angle, s.Range, s.Brightness = Color3.new(how.color[1], how.color[2], how.color[3]), 160, how.range, how.power
		s.Enabled, s.Shadows = false, false
		s.Parent = p
		local around = part("Halo", Vector3.new(12, 0.05, 10), Vector3.new(l[1], H - 0.08, l[2]), TRIM)
		around.Transparency = 1
		around.CanCollide, around.CanQuery, around.CanTouch, around.CastShadow = false, false, false, false
		local g = Instance.new("SurfaceGui")
		g.Name = "Face"
		g.Face = Enum.NormalId.Bottom
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 20
		g.LightInfluence = 0
		g.Brightness = 1.5
		g.MaxDistance = 0
		g.Active = false
		for _, q in { { "Glow", Assets.halo, 1, 1 }, { "Lens", Assets.lens, 3.6 / 12, 1.8 / 10 } } do
			local i = Instance.new("ImageLabel")
			i.Name = q[1] :: string
			i.BackgroundTransparency = 1
			local id = q[2] :: number
			i.Image = "rbxassetid://" .. id
			i.AnchorPoint, i.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			i.Size = UDim2.fromScale(q[3] :: number, q[4] :: number)
			i.ZIndex = q[1] == "Lens" and 2 or 1
			i.Parent = g
		end
		g.Parent = around
		around.Parent = p
	else
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Bottom
		d.Texture = "rbxassetid://" .. Assets.lens
		d.Color3 = Color3.new(0.36, 0.35, 0.31)
		d.Parent = p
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
	local solids = {}
	if Pools.of(px, pz) then
		for _, b in Pools.solids(px, pz) do
			if b.kind == "arch" then
				-- it hangs over the squares it goes across
				local r = b.r
				local a, c = b.across and b.depth / 2 or r, b.across and r or b.depth / 2
				b[1], b[2], b[3], b[4] = b.x - a, b.z - c, b.x + a, b.z + c
			end
			table.insert(solids, b)
		end
	end
	for _, b in Street.solids(px, pz) do table.insert(solids, b) end
	local find = Finds.of(px, pz)
	for _, b in find and find.solids or piece.solids or {} do table.insert(solids, b) end
	local function in_(v: number): number return math.clamp(v // BLOCK, 0, PER - 1) end
	for _, list in { piece.walls, piece.pillars, solids } do
		for _, b in list do
			local i1, j1 = in_(b[3] - x0 - 0.5), in_(b[4] - z0 - 0.5)
			for i = math.min(i1, in_(b[1] - x0 + 0.5)), i1 do
				for j = math.min(j1, in_(b[2] - z0 + 0.5)), j1 do table.insert(out[i * PER + j].walls, b) end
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
			standing[w] = { part = nil, uses = 1 }
			table.insert(queue, w)
		end
	end
	for _, l in p.lamps do
		local q = Halls.lamp(l)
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
			if s.part then
				table.insert(rubbish, s.part)
				Halls.parts -= 1
			end
			shine[w] = nil
			standing[w] = nil
		end
	end
	for _, l in b.lamps do
		Lamps.remove(l)
		l:Destroy()
	end
	Halls.up -= 1
end

-- puts up what is in the queue.  all: every bit of it, now
local function work(all: boolean?)
	local began, n = os.clock(), 0
	while head <= #queue and (all or n < FAST or os.clock() - began < TIME) do
		local w = queue[head]
		head += 1
		local s = standing[w]
		if s and not s.part then
			local m = put(w)
			m.Parent = parent
			s.part = m
			Halls.parts += 1
			n += 1
		end
	end
	if head > #queue then
		table.clear(queue)
		head = 1
	end
	for _ = 1, all and #rubbish or math.min(#rubbish, 24) do (table.remove(rubbish) :: Instance):Destroy() end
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
function Halls.there(x: number, z: number): boolean
	local b = blocks[x // BLOCK * ACROSS + z // BLOCK]
	if not b then return false end
	for _, w in b.walls do if not standing[w].part then return false end end
	return true
end
-- which squares of the pool rooms have what in them, worked out while you are still looking at the loading screen
function Halls.study(pause: () -> ())
	for px = 0, Rooms.pieces - 1 do
		for pz = 0, Rooms.pieces - 1 do
			if Pools.of(px, pz) or Street.of(px, pz) or Finds.of(px, pz) or Office.of(px, pz) then plan(px, pz) pause() end
		end
	end
end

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
	if pick and #queue - head < 30 then raise(pick, now) end
	work(jump)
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
	-- the light on the ceilings
	local size = WIDTH * DOTS
	local a, b, c, d = now * 9 % size, now * 5 % size, now * 7 % size, now * 8 % size
	for _, s in shine do
		-- three times a second or so: is any of it near, and can you see it from here?
		if now > s.look or jump then
			s.look = now + 0.25 + math.random() * 0.15
			local reach = Lamps.ease < 3 and s.reach or s.reach * 0.5
			local q = s.b
			local cx, cz = math.clamp(x, q[1], q[3]), math.clamp(z, q[2], q[4])
			local yes = math.abs(s.x - x) < SHINE and math.abs(s.z - z) < SHINE and (cx - x) ^ 2 + (cz - z) ^ 2 < reach * reach
			if yes then
				local function seen(px: number, pz: number): boolean return Place.clear(x, z, px + (q.di or 0) * 0.4, pz + (q.dj or 0) * 0.4) end
				yes = (cx - x) ^ 2 + (cz - z) ^ 2 < 144 or seen(cx, cz) or seen(s.x, s.z) or seen(q[1] + 1, q[2] + 1) or seen(q[3] - 1, q[4] - 1) or seen(q[1] + 1, q[4] - 1) or seen(q[3] - 1, q[2] + 1)
				-- and the back of a wall has nothing on it you could see
				if s.wall and ((q.di or 0) * (x - s.x) < 0 or (q.dj or 0) * (z - s.z) < 0) then yes = false end
			end
			s.near = yes
		end
		local on = s.near
		if s.gui.Enabled ~= on then s.gui.Enabled = on end
		if on then
			s.one.Position = UDim2.fromOffset(a - size, b - size)
			s.two.Position = UDim2.fromOffset(-c, -d)
		end
	end
end
return Halls
