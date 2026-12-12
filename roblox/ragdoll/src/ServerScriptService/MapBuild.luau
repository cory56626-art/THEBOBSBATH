--!strict
-- Builds Test Site 7 at runtime (so tests can check it). MapBuild.build() -> handles for Main and Traps.
-- A crash-test proving ground out in the desert, late in the afternoon. North is -Z.
--   the desert: sand to the horizon, dunes, a ring of layered mesas, a stone arch, salt flats, a road running south
--   the fence: chain-link and barbed wire round a 424-stud square, a gate with a sign gantry on the south side
--   south: the gate, the player spawn, the dummy dispenser; the trampoline (west) and the launch pad (east)
--   middle: the yard (crates, drums, cones, the sweeper arm), the wrecking ball (west), the cannon (east)
--   north: the drop tower (west), the long staircase (middle), the cannon's target wall (east)
--   east edge: the crash sled, a 200-stud rail that throws a dummy into a concrete barrier
--   round the edges: the control bunker with its radar, a hangar, a water tower, fuel tanks, container stacks,
--   floodlight towers, wrecked test cars, tyre stacks
-- Parts carrying attributes come alive on clients (Ambience.client): Spin (rad/s about the model's Y axis), Blink
-- (a period in seconds).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Assets = require(ReplicatedStorage:WaitForChild("Assets"))

local MapBuild = {}

local C = Color3.fromRGB
local M = Enum.Material
local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local RAD = math.rad
local NID = Enum.NormalId
local TAU = math.pi * 2

local TEX: { [string]: string } = (Assets :: any).map or {}
local MARKER: string = (Assets :: any).marker or ""

local SAND = C(214, 176, 124)
local DIRT = C(168, 132, 96)
local CONCRETE = C(178, 172, 162)
local CONCRETE_DARK = C(132, 128, 120)
local ASPHALT = C(62, 62, 66)
local YELLOW = C(240, 186, 30)
local ORANGE = C(236, 100, 26)
local STEEL = C(134, 138, 144)
local GALV = C(168, 172, 174)
local DARK = C(40, 42, 46)
local WHITE = C(236, 234, 228)
local RED = C(190, 40, 34)
local RUST = C(146, 82, 52)
local GLASS = C(52, 78, 96)

local FENCE = 212 -- the fence's half-width
local SLAB = 0.2 -- the top of concrete pads
local ROAD = 0.16 -- the top of asphalt

local SIDES = { NID.Front, NID.Back, NID.Left, NID.Right }

-------------------------------------------------------------------------------- building blocks
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material,
	shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function deco(p: BasePart): BasePart
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- a part from a to b (a bar, a brace, a pipe)
local function span(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, color: Color3,
	mat: Enum.Material, round: boolean?): Part
	local len = (b - a).Magnitude
	if round then
		-- a cylinder lies along its X axis
		return part(parent, name, V(len, thick, thick), CFrame.lookAt((a + b) / 2, b) * ANG(0, RAD(90), 0), color, mat,
			Enum.PartType.Cylinder)
	end
	return part(parent, name, V(thick, thick, len), CFrame.lookAt((a + b) / 2, b), color, mat)
end

-- an upright cylinder (a post, a tank, a pad)
local function column(parent: Instance, name: string, pos: Vector3, height: number, dia: number, color: Color3,
	mat: Enum.Material): Part
	return part(parent, name, V(height, dia, dia), CF(pos) * ANG(0, 0, RAD(90)), color, mat, Enum.PartType.Cylinder)
end

local function texture(p: BasePart, id: string?, faces: { Enum.NormalId }, su: number, sv: number?, color: Color3?,
	transparency: number?)
	if not id or id == "" then
		return
	end
	for _, f in faces do
		local t = Instance.new("Texture")
		t.Texture = id
		t.Face = f
		t.StudsPerTileU = su
		t.StudsPerTileV = sv or su
		if color then
			t.Color3 = color
		end
		t.Transparency = transparency or 0
		t.Parent = p
	end
end

local function decal(p: BasePart, id: string?, face: Enum.NormalId, color: Color3?, transparency: number?)
	if not id or id == "" then
		return
	end
	local d = Instance.new("Decal")
	d.Texture = id
	d.Face = face
	if color then
		d.Color3 = color
	end
	d.Transparency = transparency or 0
	d.Parent = p
end

-- a painted line or patch lying on a surface at height pos.Y
local function paint(parent: Instance, size: Vector3, pos: Vector3, color: Color3, rot: number?): BasePart
	return deco(part(parent, "Paint", V(size.X, 0.04, size.Z), CF(pos.X, pos.Y + 0.02, pos.Z) * ANG(0, rot or 0, 0),
		color, M.SmoothPlastic))
end

local function ring(parent: Instance, pos: Vector3, radius: number, width: number, color: Color3)
	local segs = math.max(16, math.floor(radius * 1.6))
	for i = 1, segs do
		local a = (i / segs) * TAU
		local len = TAU * radius / segs + 0.15
		local p = pos + V(math.cos(a) * radius, 0, math.sin(a) * radius)
		paint(parent, V(width, 0, len), p, color, -a)
	end
end

-- a stain or mark lying flat (an invisible plate carrying a decal)
local function mark(parent: Instance, id: string?, pos: Vector3, size: number, rot: number, color: Color3?,
	transparency: number?)
	if not id or id == "" then
		return
	end
	local p = deco(part(parent, "Mark", V(size, 0.05, size), CF(pos + V(0, 0.03, 0)) * ANG(0, rot, 0), DARK,
		M.SmoothPlastic))
	p.Transparency = 1
	decal(p, id, NID.Top, color, transparency)
end

local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3?, bg: Color3?, font: Enum.Font?)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 1
	g.Parent = p
	local f = Instance.new("TextLabel")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = bg or DARK
	f.BackgroundTransparency = if bg then 0 else 1
	f.TextColor3 = color or YELLOW
	f.Font = font or Enum.Font.GothamBlack
	f.TextScaled = true
	f.Text = text
	f.Parent = g
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = f
end

-- yellow-and-black stripes (the texture; plain yellow until it loads)
local function hazard(parent: Instance, name: string, size: Vector3, cf: CFrame): BasePart
	local p = part(parent, name, size, cf, YELLOW, M.SmoothPlastic)
	texture(p, TEX.hazard, { NID.Front, NID.Back, NID.Left, NID.Right, NID.Top }, 3)
	return p
end

local function prompt(parent: BasePart, action: string, object: string, hold: number?, dist: number?): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = object
	pp.HoldDuration = hold or 0
	pp.MaxActivationDistance = dist or 12
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

-- a control box on a footing: steel cabinet, a sign on top, a green lamp
local function kiosk(parent: Instance, name: string, pos: Vector3, face: number, title: string): BasePart
	local base = CF(pos) * ANG(0, face, 0)
	part(parent, name .. "Footing", V(4, 0.6, 3), base * CF(0, 0.3, 0), CONCRETE_DARK, M.Concrete)
	local body = part(parent, name, V(3, 5, 2), base * CF(0, 3.1, 0), STEEL, M.DiamondPlate)
	local top = part(parent, name .. "Sign", V(4.4, 1.4, 0.3), body.CFrame * CF(0, 3.4, 0), DARK, M.SmoothPlastic)
	sign(top, NID.Front, title)
	sign(top, NID.Back, title)
	hazard(parent, name .. "Stripe", V(3.04, 0.5, 2.04), body.CFrame * CF(0, -2.2, 0))
	local light = deco(part(parent, "Lamp", V(0.8, 0.3, 0.1), body.CFrame * CF(0, 1.4, -1.02), C(90, 255, 120), M.Neon))
	light:SetAttribute("Blink", 2.2)
	return body
end

local function crate(parent: Instance, pos: Vector3, s: number)
	local p = part(parent, "Crate", V(s, s, s), CF(pos) * ANG(0, math.random() * 6, 0), C(164, 120, 70), M.WoodPlanks)
	p.Anchored = false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.6, 0.1)
end

local function drum(parent: Instance, pos: Vector3, color: Color3)
	local p = part(parent, "Drum", V(3.2, 2.3, 2.3), CF(pos) * ANG(0, 0, RAD(90)), color, M.Metal, Enum.PartType.Cylinder)
	p.Anchored = false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.4, 0.2)
end

local function cone(parent: Instance, pos: Vector3)
	local b = part(parent, "Cone", V(1.6, 0.2, 1.6), CF(pos + V(0, 0.1, 0)), ORANGE, M.SmoothPlastic)
	local t = part(parent, "ConeTop", V(1.9, 0.7, 0.7), CF(pos + V(0, 1.1, 0)) * ANG(0, 0, RAD(90)), ORANGE,
		M.SmoothPlastic, Enum.PartType.Cylinder)
	b.Anchored, t.Anchored = false, false
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = b, t
	w.Parent = b
	t.Massless = true
end

-- a stack of tyres
local function tyres(parent: Instance, pos: Vector3, n: number)
	for i = 1, n do
		local j = V((math.random() - 0.5) * 0.4, 0, (math.random() - 0.5) * 0.4)
		column(parent, "Tyre", pos + j + V(0, SLAB + (i - 0.5) * 1.05, 0), 1.05, 3.1, C(30, 30, 33), M.SmoothPlastic)
	end
end

-- a concrete road barrier
local function jersey(parent: Instance, cf: CFrame, color: Color3?)
	part(parent, "Barrier", V(6, 1.2, 2.4), cf * CF(0, 0.6, 0), color or CONCRETE, M.Concrete)
	part(parent, "Barrier", V(6, 1.9, 1.1), cf * CF(0, 2.1, 0), color or CONCRETE, M.Concrete)
end

-- a shipping container (long = 40 ft) with corrugated sides, corner posts and door rods
local function container(parent: Instance, cf: CFrame, long: boolean, color: Color3)
	local L = if long then 40 else 20
	local body = part(parent, "Container", V(L, 8.6, 8), cf * CF(0, 4.3, 0), color, M.Metal)
	texture(body, TEX.corrugated, SIDES, 2.4, 8.6, color)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			part(parent, "ContainerPost", V(0.7, 8.7, 0.7), cf * CF(x * (L / 2 - 0.3), 4.35, z * 3.7),
				color:Lerp(DARK, 0.5), M.Metal)
		end
	end
	for _, z in { -1.6, -0.6, 0.6, 1.6 } do
		deco(part(parent, "DoorRod", V(0.15, 8, 0.15), cf * CF(L / 2 + 0.05, 4.3, z), GALV, M.Metal))
	end
end

-- a crash-test car: clean (white, markers), wreck (crumpled) or flipped (on its roof)
local function car(parent: Instance, cf: CFrame, state: string, paintColor: Color3?)
	local col = paintColor or (if state == "clean" then WHITE else RUST)
	local base = if state == "flipped" then cf * CF(0, 5.6, 0) * ANG(RAD(180), 0, 0) else cf
	local crumple = if state == "wreck" then 2.4 else 0
	local body = part(parent, "CarBody", V(11.5 - crumple, 2.2, 5.2), base * CF(-crumple / 2, 1.9, 0), col, M.Metal)
	if state == "wreck" then
		-- the front folded up against the bulkhead
		part(parent, "CarCrumple", V(2.8, 2.2, 5.0), base * CF(4.9 - crumple, 2.1, 0) * ANG(0.15, 0.25, RAD(24)),
			col:Lerp(DARK, 0.25), M.CorrodedMetal)
	end
	local cabin = part(parent, "CarCabin", V(6, 2.0, 4.8), base * CF(-0.8 - crumple * 0.3, 4.0, 0), GLASS, M.Glass)
	cabin.Reflectance = 0.2
	part(parent, "CarRoof", V(5.4, 0.35, 5.0), base * CF(-1.0 - crumple * 0.3, 5.15, 0), col, M.Metal)
	part(parent, "CarBumper", V(0.5, 0.8, 5.4), base * CF(-5.9, 1.3, 0), DARK, M.SmoothPlastic)
	if state ~= "wreck" then
		part(parent, "CarBumper", V(0.5, 0.8, 5.4), base * CF(5.9, 1.3, 0), DARK, M.SmoothPlastic)
		deco(part(parent, "Headlight", V(0.1, 0.5, 1.1), base * CF(5.76, 2.2, 1.8), C(250, 246, 220), M.Glass))
		deco(part(parent, "Headlight", V(0.1, 0.5, 1.1), base * CF(5.76, 2.2, -1.8), C(250, 246, 220), M.Glass))
	end
	deco(part(parent, "Taillight", V(0.1, 0.5, 1.1), base * CF(-5.76, 2.2, 1.8), C(200, 30, 30), M.Glass))
	deco(part(parent, "Taillight", V(0.1, 0.5, 1.1), base * CF(-5.76, 2.2, -1.8), C(200, 30, 30), M.Glass))
	for i, w in { V(3.6, 1.4, 2.5), V(3.6, 1.4, -2.5), V(-3.6, 1.4, 2.5), V(-3.6, 1.4, -2.5) } do
		if not (state == "wreck" and i == 1) then
			part(parent, "Wheel", V(1, 2.8, 2.8), base * CF(w) * ANG(0, RAD(90), 0), C(28, 28, 30), M.SmoothPlastic,
				Enum.PartType.Cylinder)
		end
	end
	if state == "clean" then
		decal(body, MARKER, NID.Front)
		decal(body, MARKER, NID.Back)
		local roofMark = deco(part(parent, "Marker", V(2.4, 0.05, 2.4), base * CF(-1, 5.35, 0), col, M.SmoothPlastic))
		roofMark.Transparency = 1
		decal(roofMark, MARKER, NID.Top)
	end
end

-------------------------------------------------------------------------------- the desert
-- Smooth terrain draws its surface about half a voxel (2 studs) above the top of a fill, so every fill here is
-- sunk by SINK: the open ground then meets y = 0, a hair under the pads (0.2) and the asphalt (0.16).
local SINK = 2.1
local function desert(rng: Random)
	local Terr = workspace.Terrain
	local down = V(0, -SINK, 0)
	local T = {
		SetMaterialColor = function(_, mat: Enum.Material, c: Color3)
			Terr:SetMaterialColor(mat, c)
		end,
		FillBlock = function(_, cf: CFrame, size: Vector3, mat: Enum.Material)
			Terr:FillBlock(cf + down, size, mat)
		end,
		FillBall = function(_, pos: Vector3, r: number, mat: Enum.Material)
			Terr:FillBall(pos + down, r, mat)
		end,
		FillCylinder = function(_, cf: CFrame, h: number, r: number, mat: Enum.Material)
			Terr:FillCylinder(cf + down, h, r, mat)
		end,
	}
	T:SetMaterialColor(M.Sand, SAND)
	T:SetMaterialColor(M.Ground, DIRT)
	T:SetMaterialColor(M.Sandstone, C(196, 112, 70))
	T:SetMaterialColor(M.Rock, C(150, 98, 72))
	T:SetMaterialColor(M.Limestone, C(222, 192, 152))
	T:SetMaterialColor(M.Salt, C(234, 226, 212))

	-- the floor: sand to the horizon, packed dirt inside the fence
	T:FillBlock(CF(0, -8, 0), V(3200, 16, 3200), M.Sand)
	T:FillBlock(CF(0, -2, 0), V(FENCE * 2 + 8, 4, FENCE * 2 + 8), M.Ground)
	-- sand blown in over the dirt, and drifts against the fence
	for _ = 1, 14 do
		local x, z = rng:NextNumber(-190, 190), rng:NextNumber(-190, 190)
		T:FillBlock(CF(x, -2, z) * ANG(0, rng:NextNumber(0, TAU), 0), V(rng:NextNumber(18, 50), 4, rng:NextNumber(10, 26)),
			M.Sand)
	end
	for side = 1, 4 do
		for t = -FENCE + 6, FENCE - 6, 13 do
			if not (side == 4 and math.abs(t) < 40) and rng:NextNumber() < 0.6 then
				local r = rng:NextNumber(4, 8)
				local p = if side == 1 then V(t, 0, -FENCE) elseif side == 2 then V(FENCE, 0, t)
					elseif side == 3 then V(-FENCE, 0, t) else V(t, 0, FENCE)
				T:FillBall(p + V(rng:NextNumber(-3, 3), 2.2 - r, rng:NextNumber(-3, 3)), r, M.Sand)
			end
		end
	end

	-- a low berm round the outside of the fence (the road leaves through a gap in the south)
	for side = 1, 4 do
		for t = -FENCE - 40, FENCE + 40, 26 do
			if not (side == 4 and math.abs(t) < 46) then
				local d = FENCE + rng:NextNumber(30, 52)
				local p = if side == 1 then V(t, 0, -d) elseif side == 2 then V(d, 0, t) elseif side == 3 then V(-d, 0, t)
					else V(t, 0, d)
				local r = rng:NextNumber(22, 36)
				T:FillBall(p + V(rng:NextNumber(-6, 6), rng:NextNumber(7, 15) - r, rng:NextNumber(-6, 6)), r, M.Sand)
			end
		end
	end

	-- dunes rolling away (none on the road)
	for _ = 1, 110 do
		local a = rng:NextNumber(0, TAU)
		local d = rng:NextNumber(330, 1450)
		local x, z = math.cos(a) * d, math.sin(a) * d
		if not (math.abs(x) < 70 and z > 150) then
			local r = rng:NextNumber(40, 150)
			T:FillBall(V(x, r * rng:NextNumber(0.1, 0.28) - r, z), r, M.Sand)
		end
	end

	-- salt flats to the east, and dark hardpan patches
	for _ = 1, 9 do
		T:FillBlock(CF(rng:NextNumber(520, 820), -2, rng:NextNumber(-60, 380)) * ANG(0, rng:NextNumber(0, TAU), 0),
			V(rng:NextNumber(90, 220), 4, rng:NextNumber(60, 150)), M.Salt)
	end
	for _ = 1, 22 do
		local a = rng:NextNumber(0, TAU)
		local d = rng:NextNumber(280, 900)
		T:FillBlock(CF(math.cos(a) * d, -2, math.sin(a) * d) * ANG(0, rng:NextNumber(0, TAU), 0),
			V(rng:NextNumber(40, 120), 4, rng:NextNumber(30, 80)), M.Ground)
	end

	-- mesas: layered rock with near-sheer walls, a skirt of fallen rock at the foot
	local strata = { M.Sandstone, M.Sandstone, M.Rock, M.Sandstone, M.Limestone, M.Sandstone }
	local count = 12
	for i = 1, count do
		local a = (i / count) * TAU + rng:NextNumber(-0.18, 0.18)
		local d = rng:NextNumber(780, 1350)
		local c = V(math.cos(a) * d, 0, math.sin(a) * d)
		local R = rng:NextNumber(70, 150)
		local H = rng:NextNumber(70, 190)
		local layers = math.max(4, math.floor(H / 13))
		local h = H / layers
		local lobeA = rng:NextNumber(0, TAU)
		for l = 1, layers do
			local f = l / layers
			local r = R * (1 - f ^ 3 * 0.22) * rng:NextNumber(0.95, 1.03)
			local mat = strata[(l + i) % #strata + 1]
			local y = (l - 0.5) * h
			T:FillCylinder(CF(c + V(rng:NextNumber(-3, 3), y, rng:NextNumber(-3, 3))), h + 1, r, mat)
			-- a lobe, so the outline isn't a circle
			local lr = r * rng:NextNumber(0.5, 0.68)
			T:FillCylinder(CF(c + V(math.cos(lobeA), 0, math.sin(lobeA)) * r * 0.62 + V(0, y, 0)), h + 1, lr, mat)
		end
		for k = 1, 9 do
			local ka = k / 9 * TAU + rng:NextNumber(-0.3, 0.3)
			local p = c + V(math.cos(ka), 0, math.sin(ka)) * R * rng:NextNumber(0.85, 1.05)
			local r = R * rng:NextNumber(0.28, 0.42)
			T:FillBall(p + V(0, -r * 0.45, 0), r, if k % 3 == 0 then M.Rock else M.Sand)
		end
	end

	-- a stone arch to the north-west
	local fin = CF(-600, 0, -880) * ANG(0, 0.55, 0)
	T:FillBlock(fin * CF(0, 52, 0), V(210, 104, 40), M.Sandstone)
	T:FillBlock(fin * CF(0, 70, 0), V(214, 10, 42), M.Rock)
	T:FillBlock(fin * CF(0, 30, 0), V(214, 6, 42), M.Limestone)
	T:FillBall((fin * CF(0, 14, 0)).Position, 46, M.Air)
	T:FillBall((fin * CF(-112, 104, 0)).Position, 44, M.Air)
	T:FillBall((fin * CF(116, 110, 0)).Position, 48, M.Air)
	T:FillBlock(fin * CF(0, -8, 0), V(130, 16, 130), M.Sand)
	T:FillBall((fin * CF(-30, -18, 0)).Position, 30, M.Sand)

	-- boulders
	for _ = 1, 80 do
		local a = rng:NextNumber(0, TAU)
		local d = rng:NextNumber(240, 700)
		local x, z = math.cos(a) * d, math.sin(a) * d
		if not (math.abs(x) < 30 and z > 150) then
			local r = rng:NextNumber(2, 7)
			T:FillBall(V(x, -r * 0.35, z), r, if rng:NextNumber() < 0.7 then M.Rock else M.Sandstone)
		end
	end

	local clouds = Terr:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.42
	clouds.Density = 0.42
	clouds.Color = C(255, 224, 204)
	clouds.Parent = Terr
	workspace.GlobalWind = V(9, 0, 4)
end

-- a saguaro: a trunk and a couple of arms
local function cactus(parent: Instance, pos: Vector3, h: number, rng: Random)
	local green = C(84, 112, 66)
	column(parent, "Cactus", pos + V(0, h / 2, 0), h, 1.6, green, M.Grass)
	part(parent, "Cactus", V(1.6, 1.6, 1.6), CF(pos + V(0, h, 0)), green, M.Grass, Enum.PartType.Ball)
	for _ = 1, rng:NextInteger(0, 2) do
		local a = rng:NextNumber(0, TAU)
		local dir = V(math.cos(a), 0, math.sin(a))
		local y = h * rng:NextNumber(0.35, 0.6)
		local up = h * rng:NextNumber(0.25, 0.4)
		local out = pos + V(0, y, 0) + dir * 2.4
		span(parent, "CactusArm", pos + V(0, y, 0), out, 1.2, green, M.Grass, true)
		column(parent, "CactusArm", out + V(0, up / 2, 0), up, 1.2, green, M.Grass)
		part(parent, "Cactus", V(1.2, 1.2, 1.2), CF(out + V(0, up, 0)), green, M.Grass, Enum.PartType.Ball)
	end
end

-- timber power poles, three wires sagging from each to the next
local function poles(parent: Instance, points: { Vector3 })
	local prevOut: { Attachment }? = nil
	for i, p in points do
		column(parent, "Pole", p + V(0, 13, 0), 26, 1.1, C(92, 70, 50), M.Wood)
		local nextP = points[i + 1] or (p + (p - points[i - 1]))
		local dir = (nextP - p).Unit
		local across = dir:Cross(Vector3.yAxis).Unit
		local armPos = p + V(0, 24, 0)
		local arm = part(parent, "PoleArm", V(0.6, 0.6, 7), CFrame.lookAt(armPos, armPos + across), C(92, 70, 50), M.Wood)
		local outs: { Attachment } = {}
		for k, off in { -3, 0, 3 } do
			local at = p + V(0, 24.6, 0) + across * off
			deco(part(parent, "Insulator", V(0.4, 0.6, 0.4), CF(at), C(120, 150, 130), M.Glass))
			-- a wire leaves with its attachment's X axis down and arrives with it up: the beam sags between
			local aIn = Instance.new("Attachment")
			aIn.Parent = arm
			aIn.WorldCFrame = CFrame.fromMatrix(at, V(0, 1, 0), dir)
			local aOut = Instance.new("Attachment")
			aOut.Parent = arm
			aOut.WorldCFrame = CFrame.fromMatrix(at, V(0, -1, 0), dir)
			if prevOut then
				local b = Instance.new("Beam")
				b.Attachment0 = prevOut[k]
				b.Attachment1 = aIn
				b.Width0, b.Width1 = 0.12, 0.12
				b.Color = ColorSequence.new(C(30, 30, 32))
				b.FaceCamera = true
				b.Segments = 12
				b.CurveSize0, b.CurveSize1 = 3.2, 3.2
				b.LightInfluence = 1
				b.Parent = arm
			end
			outs[k] = aOut
		end
		prevOut = outs
	end
end

-------------------------------------------------------------------------------- the facility
local function fence(root: Instance)
	local H = 11
	for side = 1, 4 do
		-- sides 1 (north) and 4 (south) run along X; 2 (east) and 3 (west) along Z
		local horiz = side == 1 or side == 4
		local fixed = if side == 1 or side == 3 then -FENCE else FENCE
		local function at(t: number, y: number): Vector3
			return if horiz then V(t, y, fixed) else V(fixed, y, t)
		end
		local outward = if side == 1 then V(0, 0, -1) elseif side == 2 then V(1, 0, 0) elseif side == 3 then V(-1, 0, 0)
			else V(0, 0, 1)
		-- the runs either side of the gate (only the south side has one)
		local runs = if side == 4 then { { -FENCE, -16 }, { 16, FENCE } } else { { -FENCE, FENCE } }
		for _, run in runs do
			local a, b = run[1], run[2]
			local len = b - a
			local mesh = deco(part(root, "FenceMesh", if horiz then V(len, H - 1, 0.1) else V(0.1, H - 1, len),
				CF(at((a + b) / 2, H / 2 + 0.5)), GALV, M.Metal))
			mesh.Transparency = 1
			texture(mesh, TEX.chainlink, SIDES, 2.6, 2.6, C(200, 204, 206))
			span(root, "FenceRail", at(a, H), at(b, H), 0.35, GALV, M.Metal, true)
			span(root, "FenceRail", at(a, 1), at(b, 1), 0.25, GALV, M.Metal, true)
			local n = math.max(1, math.floor(len / 14 + 0.5))
			local wireTips: { { Vector3 } } = { {}, {}, {} }
			for i = 0, n do
				local t = a + len * i / n
				local base = at(t, 0)
				column(root, "FencePost", base + V(0, (H + 1) / 2, 0), H + 1, 0.55, GALV, M.Metal)
				-- the barbed-wire arm leans out at the top
				local root0 = base + V(0, H + 0.6, 0)
				local tip = base + V(0, H + 3, 0) + outward * 2
				span(root, "BarbArm", root0, tip, 0.18, GALV, M.Metal)
				for k = 1, 3 do
					table.insert(wireTips[k], root0:Lerp(tip, k / 3) + V(0, 0.2, 0))
				end
			end
			for k = 1, 3 do
				local tips = wireTips[k]
				deco(span(root, "BarbWire", tips[1], tips[#tips], 0.08, C(110, 112, 114), M.Metal))
			end
			-- warning signs
			local flip = false
			for t = a + 40, b - 20, 96 do
				flip = not flip
				local s = deco(part(root, "FenceSign", if horiz then V(4, 2.6, 0.1) else V(0.1, 2.6, 4),
					CF(at(t, 5.5) - outward * 0.25), WHITE, M.SmoothPlastic))
				local text = if flip then "DANGER\nCRASH TESTING" else "RESTRICTED\nAREA"
				for _, f in SIDES do
					sign(s, f, text, RED, WHITE)
				end
			end
		end
		-- the containment wall: invisible and tall; nothing but bodies meets it
		local wall = part(root, "Containment", if horiz then V(FENCE * 2 + 8, 600, 4) else V(4, 600, FENCE * 2 + 8),
			CF(at(0, 300) + outward * 2.4), DARK, M.SmoothPlastic)
		wall.Transparency = 1
		wall.CanQuery = false
		wall.CanTouch = false
		wall.CastShadow = false
	end
end

local function gate(root: Instance)
	local z = FENCE
	-- a gantry with the site's name over the road
	for _, x in { -17, 17 } do
		part(root, "GantryLeg", V(1.6, 24, 1.6), CF(x, 12, z), YELLOW, M.Metal)
		part(root, "GantryFoot", V(3.4, 1, 3.4), CF(x, 0.5, z), CONCRETE_DARK, M.Concrete)
		local beacon = deco(part(root, "Beacon", V(1, 1, 1), CF(x, 24.7, z), ORANGE, M.Neon, Enum.PartType.Ball))
		beacon:SetAttribute("Blink", 1.2)
	end
	part(root, "GantryBeam", V(36, 1.6, 1.6), CF(0, 23.2, z), YELLOW, M.Metal)
	local board = part(root, "GateSign", V(30, 5.6, 0.5), CF(0, 19.2, z), DARK, M.SmoothPlastic)
	sign(board, NID.Back, "TEST SITE 7", YELLOW)
	sign(board, NID.Front, "TEST SITE 7", YELLOW)
	local under = part(root, "GateSign2", V(22, 1.8, 0.4), CF(0, 15.4, z), YELLOW, M.SmoothPlastic)
	sign(under, NID.Back, "CRASH RESEARCH DIVISION", DARK, YELLOW)
	sign(under, NID.Front, "DRIVE SLOW · DUMMIES CROSSING", DARK, YELLOW)
	-- the sliding gate, pushed open along the inside of the fence
	local leaf = deco(part(root, "GateMesh", V(26, 9.6, 0.1), CF(30, 5.3, z - 1.2), GALV, M.Metal))
	leaf.Transparency = 1
	texture(leaf, TEX.chainlink, { NID.Front, NID.Back }, 2.6, 2.6, C(200, 204, 206))
	for _, y in { 0.6, 10.2 } do
		span(root, "GateFrame", V(17, y, z - 1.2), V(43, y, z - 1.2), 0.4, GALV, M.Metal, true)
	end
	for _, x in { 17, 30, 43 } do
		part(root, "GateFrame", V(0.4, 9.8, 0.4), CF(x, 5.4, z - 1.2), GALV, M.Metal)
	end
	-- the guard booth and the boom
	local booth = CF(-24, 0, z - 14)
	part(root, "Booth", V(7, 7.5, 7), booth * CF(0, 3.75, 0), WHITE, M.SmoothPlastic)
	local win = part(root, "BoothWindow", V(7.1, 2.6, 7.1), booth * CF(0, 4.9, 0), GLASS, M.Glass)
	win.Reflectance = 0.25
	part(root, "BoothRoof", V(9, 0.6, 9), booth * CF(0, 7.8, 0), DARK, M.Metal)
	local sb = part(root, "BoothSign", V(6, 1.2, 0.2), booth * CF(0, 6.9, -3.65), DARK, M.SmoothPlastic)
	sign(sb, NID.Front, "SECURITY", WHITE)
	part(root, "BoomPost", V(1.4, 3.6, 1.4), CF(-12, 1.8, z - 4), DARK, M.Metal)
	hazard(root, "Boom", V(0.5, 0.5, 20), CF(-12, 3.6, z - 4) * ANG(0, RAD(90), 0) * ANG(RAD(72), 0, 0) * CF(0, 0, -10))
	-- barriers funnelling the road in
	for i = 0, 3 do
		jersey(root, CF(-12, 0, z - 22 - i * 6.4) * ANG(0, RAD(90), 0))
		jersey(root, CF(12, 0, z - 22 - i * 6.4) * ANG(0, RAD(90), 0))
	end
end

-- a floodlight mast aimed at a point
local function floodlight(root: Instance, pos: Vector3, aim: Vector3)
	local Hh = 46
	column(root, "MastFooting", pos + V(0, 0.6, 0), 1.2, 4.4, CONCRETE_DARK, M.Concrete)
	column(root, "Mast", pos + V(0, Hh / 2, 0), Hh, 1.6, GALV, M.Metal)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "MastLadder"
	ladder.Anchored = true
	ladder.Size = V(2, Hh - 4, 2)
	ladder.CFrame = CF(pos + V(1.9, (Hh - 4) / 2 + 1, 0))
	ladder.Color = GALV
	ladder.Material = M.Metal
	ladder.Parent = root
	local top = pos + V(0, Hh + 2, 0)
	local flat = V(aim.X, top.Y, aim.Z)
	local look = CFrame.lookAt(top, flat)
	local rack = part(root, "LightRack", V(11, 6, 0.6), look * ANG(RAD(-18), 0, 0), DARK, M.Metal)
	part(root, "Catwalk", V(12, 0.4, 3), look * CF(0, -3.4, 0.6), GALV, M.DiamondPlate)
	for r = 0, 1 do
		for c = 0, 3 do
			local lamp = part(root, "Lamp", V(2.3, 2.3, 0.9), rack.CFrame * CF(-3.9 + c * 2.6, 1.4 - r * 2.8, -0.6),
				C(54, 56, 60), M.Metal)
			deco(part(root, "LampGlass", V(1.9, 1.9, 0.1), lamp.CFrame * CF(0, 0, -0.46), C(255, 244, 214), M.Glass))
		end
	end
	local light = Instance.new("SpotLight")
	light.Face = NID.Front
	light.Angle = 70
	light.Range = 60
	light.Brightness = 1.4
	light.Color = C(255, 238, 205)
	light.Shadows = false
	light.Parent = rack
	local red = deco(part(root, "AviationLight", V(0.9, 0.9, 0.9), CF(pos + V(0, Hh + 5.6, 0)), C(255, 40, 30), M.Neon,
		Enum.PartType.Ball))
	red:SetAttribute("Blink", 1.6)
	local pl = Instance.new("PointLight")
	pl.Color = C(255, 50, 40)
	pl.Range = 10
	pl.Brightness = 1.5
	pl.Parent = red
	span(root, "MastTop", pos + V(0, Hh, 0), pos + V(0, Hh + 5.2, 0), 0.3, GALV, M.Metal)
end

local function bunker(root: Instance)
	local c = CF(-150, 0, 172) -- the front (windows) faces north
	part(root, "BunkerApron", V(56, 0.6, 40), c * CF(0, -0.1, -6), CONCRETE, M.Concrete)
	local body = part(root, "Bunker", V(44, 12, 24), c * CF(0, 6, 0), C(164, 158, 148), M.Concrete)
	decal(body, TEX.grime, NID.Front, nil, 0.2)
	decal(body, TEX.grime, NID.Left, nil, 0.3)
	decal(body, TEX.grime, NID.Right, nil, 0.3)
	part(root, "BunkerParapet", V(45, 1.2, 25), c * CF(0, 12.6, 0), CONCRETE_DARK, M.Concrete)
	part(root, "BunkerCanopy", V(46, 0.8, 5), c * CF(0, 10.2, -14), CONCRETE_DARK, M.Concrete)
	-- a control room behind tinted glass: screens glowing in the dark
	part(root, "BunkerRoom", V(34, 3.6, 1), c * CF(-3, 7.6, -11.6), C(14, 16, 20), M.SmoothPlastic)
	local glass = part(root, "BunkerGlass", V(34, 3.2, 0.3), c * CF(-3, 7.6, -12.1), GLASS, M.Glass)
	glass.Transparency = 0.35
	glass.Reflectance = 0.25
	for i = 0, 7 do
		local col = if i % 3 == 0 then C(60, 230, 140) elseif i % 3 == 1 then C(70, 190, 255) else C(255, 176, 60)
		deco(part(root, "Screen", V(2.2, 1.4, 0.1), c * CF(-17 + i * 4.2, 7.3, -11.05), col, M.Neon))
	end
	-- the door
	part(root, "BunkerDoor", V(4.4, 7.4, 0.4), c * CF(17, 3.7, -12.1), C(80, 86, 92), M.DiamondPlate)
	hazard(root, "DoorFrame", V(5.6, 0.6, 0.5), c * CF(17, 7.7, -12.15))
	local dsign = part(root, "DoorSign", V(4, 1, 0.1), c * CF(17, 9, -12.3), WHITE, M.SmoothPlastic)
	sign(dsign, NID.Front, "CONTROL", DARK, WHITE)
	local name = part(root, "BunkerName", V(20, 2.6, 0.1), c * CF(-6, 11.4, -12.06), C(164, 158, 148), M.Concrete)
	sign(name, NID.Front, "TEST CONTROL 7", DARK)
	-- the roof: air units, a mast, a dish and the radar
	for _, x in { -14, -6 } do
		local ac = part(root, "AirUnit", V(5, 2.4, 4), c * CF(x, 14.4, 4), C(190, 190, 184), M.Metal)
		deco(part(root, "Fan", V(0.2, 2.8, 2.8), ac.CFrame * CF(0, 1.25, 0) * ANG(0, 0, RAD(90)), DARK, M.Metal,
			Enum.PartType.Cylinder))
	end
	column(root, "AntennaMast", (c * CF(18, 23, 6)).Position, 20, 0.5, GALV, M.Metal)
	for _, y in { 18, 24, 29 } do
		span(root, "AntennaBar", (c * CF(16, y, 6)).Position, (c * CF(20, y, 6)).Position, 0.2, GALV, M.Metal)
	end
	local tip = deco(part(root, "AviationLight", V(0.7, 0.7, 0.7), c * CF(18, 33.4, 6), C(255, 40, 30), M.Neon,
		Enum.PartType.Ball))
	tip:SetAttribute("Blink", 1.3)
	local dishCF = c * CF(4, 15.2, 6) * ANG(RAD(35), RAD(-30), 0)
	part(root, "DishPost", V(1, 3, 1), c * CF(4, 14, 6), DARK, M.Metal)
	local dish = part(root, "Dish", V(8, 8, 1), dishCF * CF(0, 1.2, 0), WHITE, M.SmoothPlastic)
	local dm = Instance.new("SpecialMesh")
	dm.MeshType = Enum.MeshType.Sphere
	dm.Scale = V(1, 1, 0.35)
	dm.Parent = dish
	span(root, "DishFeed", dish.Position, (dish.CFrame * CF(0, 0, -3.4)).Position, 0.2, DARK, M.Metal)
	-- the radar turns (on each client)
	local radar = Instance.new("Model")
	radar.Name = "Radar"
	column(root, "RadarBase", (c * CF(-17, 14.6, -4)).Position, 3, 2.4, DARK, M.Metal)
	local hubPos = (c * CF(-17, 16.8, -4)).Position
	local hub = column(radar, "RadarHub", hubPos, 1.4, 1.6, GALV, M.Metal)
	part(radar, "RadarBoom", V(1, 1.4, 1), CF(hubPos + V(0, 1.2, 0)), GALV, M.Metal)
	local antenna = part(radar, "RadarArray", V(12, 2.4, 0.5), CF(hubPos + V(0, 2.6, 0)), C(220, 220, 214), M.Metal)
	for i = -2, 2 do
		deco(part(radar, "RadarSlat", V(0.15, 2.5, 0.55), antenna.CFrame * CF(i * 2.4, 0, 0), DARK, M.Metal))
	end
	radar.PrimaryPart = hub
	radar:SetAttribute("Spin", 1.3)
	radar.Parent = root
	-- the windsock
	local sockBase = (c * CF(21, 13.2, 11)).Position
	column(root, "SockPole", sockBase + V(0, 4, 0), 8, 0.3, GALV, M.Metal)
	local sockCF = CFrame.lookAt(sockBase + V(0, 8, 0), sockBase + V(9, 7.2, 4))
	for i = 0, 3 do
		local d = 1.4 - i * 0.25
		part(root, "Windsock", V(1.2, d, d), sockCF * CF(0, 0, -0.7 - i * 1.2) * ANG(0, RAD(90), 0),
			if i % 2 == 0 then ORANGE else WHITE, M.Fabric, Enum.PartType.Cylinder)
	end
	-- the rotating beacon on the front corner
	local beacon = deco(part(root, "Beacon", V(1.4, 1.4, 1.4), c * CF(-21, 13.9, -11), ORANGE, M.Neon, Enum.PartType.Ball))
	beacon:SetAttribute("Blink", 0.9)
	local bl = Instance.new("PointLight")
	bl.Color = ORANGE
	bl.Range = 14
	bl.Brightness = 2
	bl.Parent = beacon
	-- sandbags by the door
	for i = 0, 5 do
		part(root, "Sandbag", V(2.4, 0.9, 1.3), c * CF(22 + (i % 3) * 2.3, 0.45 + math.floor(i / 3) * 0.85, -16)
			* ANG(0, (i % 2) * 0.12, 0), C(176, 154, 112), M.Fabric)
	end
end

local function hangar(root: Instance)
	local c = CF(-171, 0, -12) -- a half-buried tube running east-west; the doors face east
	part(root, "HangarApron", V(34, 0.6, 40), CF(-128, -0.1, -12), CONCRETE, M.Concrete)
	local shell = part(root, "Hangar", V(56, 42, 42), c, C(150, 152, 146), M.Metal, Enum.PartType.Cylinder)
	local _ = shell
	for i = -3, 3 do
		deco(part(root, "HangarRib", V(0.8, 43, 43), c * CF(i * 8.6, 0, 0), C(118, 120, 116), M.Metal,
			Enum.PartType.Cylinder))
	end
	part(root, "HangarDoorway", V(0.4, 15, 19), c * CF(28.1, 7.5, 0), C(16, 16, 18), M.SmoothPlastic)
	for _, z in { -12.5, 12.5 } do
		local leaf = part(root, "HangarDoor", V(0.8, 13.6, 6.2), c * CF(28.6, 6.8, z), C(126, 132, 128), M.Metal)
		texture(leaf, TEX.corrugated, { NID.Right, NID.Left }, 2.4, 13.6, C(126, 132, 128))
	end
	hazard(root, "HangarLintel", V(0.6, 1, 19.4), c * CF(28.4, 15.4, 0))
	local s = part(root, "HangarSign", V(0.3, 3, 14), c * CF(28.3, 18.4, 0), DARK, M.SmoothPlastic)
	sign(s, NID.Right, "HANGAR 07", YELLOW)
	car(root, CF(-136, SLAB, 6) * ANG(0, RAD(70), 0), "flipped", C(52, 92, 150))
end

local function waterTower(root: Instance)
	local base = V(-184, 0, -176)
	local top = 56
	local steel = C(120, 124, 128)
	local legs = {}
	for _, o in { V(-10, 0, -10), V(10, 0, -10), V(10, 0, 10), V(-10, 0, 10) } do
		local a = base + o
		local b = base + o * 0.62 + V(0, top, 0)
		span(root, "TowerLeg", a, b, 1.2, steel, M.Metal)
		part(root, "LegFooting", V(3, 1, 3), CF(a + V(0, 0.5, 0)), CONCRETE_DARK, M.Concrete)
		table.insert(legs, { a = a, b = b })
	end
	for i = 1, 4 do
		local l1, l2 = legs[i], legs[i % 4 + 1]
		for _, f in { 0.12, 0.55 } do
			span(root, "Brace", l1.a:Lerp(l1.b, f), l2.a:Lerp(l2.b, f + 0.4), 0.35, steel, M.Metal)
			span(root, "Brace", l2.a:Lerp(l2.b, f), l1.a:Lerp(l1.b, f + 0.4), 0.35, steel, M.Metal)
		end
	end
	local tankC = base + V(0, top + 11, 0)
	column(root, "Tank", tankC, 22, 25, C(206, 204, 196), M.Metal)
	column(root, "Catwalk", base + V(0, top + 0.3, 0), 0.6, 29, C(96, 100, 104), M.DiamondPlate)
	local cap = part(root, "TankRoof", V(25, 8, 25), CF(tankC + V(0, 11, 0)), C(190, 60, 48), M.Metal)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = cap
	column(root, "Finial", tankC + V(0, 16, 0), 2, 0.6, DARK, M.Metal)
	for _, s in { 1, -1 } do
		local band = part(root, "TankText", V(12, 5, 0.3), CF(tankC + V(0, 1, 12.4 * s)), C(206, 204, 196), M.Metal)
		sign(band, if s > 0 then NID.Back else NID.Front, "TS·7", RED)
	end
	local ladder = Instance.new("TrussPart")
	ladder.Name = "TowerLadder"
	ladder.Anchored = true
	ladder.Size = V(2, top, 2)
	ladder.CFrame = CF(base + V(0, top / 2, 11))
	ladder.Color = steel
	ladder.Parent = root
end

local function fuelTanks(root: Instance)
	for i, x in { 38, 78 } do
		local c = V(x, 0, -190)
		part(root, "TankPad", V(38, 0.6, 18), CF(c + V(0, -0.1, 0)), CONCRETE, M.Concrete)
		for _, dx in { -9, 9 } do
			part(root, "Saddle", V(2.4, 5, 11), CF(c + V(dx, 2.5, 0)), CONCRETE_DARK, M.Concrete)
		end
		part(root, "FuelTank", V(32, 12, 12), CF(c + V(0, 8.5, 0)), WHITE, M.Metal, Enum.PartType.Cylinder)
		for _, dx in { -16, 16 } do
			part(root, "TankEnd", V(11, 11, 11), CF(c + V(dx, 8.5, 0)), WHITE, M.Metal, Enum.PartType.Ball)
		end
		deco(part(root, "TankBand", V(2.4, 12.15, 12.15), CF(c + V(0, 8.5, 0)), RED, M.Metal, Enum.PartType.Cylinder))
		local s = part(root, "TankSign", V(8, 2.2, 0.2), CF(c + V(0, 8.5, 6.15)), WHITE, M.SmoothPlastic)
		sign(s, NID.Back, if i == 1 then "FLAMMABLE" else "DO NOT SHOOT", RED, WHITE)
		span(root, "Pipe", c + V(-12, 3, 0), c + V(-12, 3, 8), 0.6, C(180, 160, 40), M.Metal, true)
		span(root, "Pipe", c + V(-12, 3, 8), c + V(-12, 0.2, 8), 0.6, C(180, 160, 40), M.Metal, true)
	end
end

local function containers(root: Instance)
	local cols = { C(178, 82, 40), C(40, 66, 110), C(50, 110, 70), C(120, 36, 36), C(214, 212, 204), C(212, 160, 36),
		C(90, 96, 104) }
	local k = 0
	local function nextCol(): Color3
		k += 1
		return cols[(k * 3) % #cols + 1]
	end
	-- north-east yard: stacks two and three high
	local stacks: { { any } } = { { V(150, 0, -192), 0, 3, true }, { V(150, 0, -180), 0, 2, true },
		{ V(196, 0, -150), 90, 2, true }, { V(184, 0, -150), 90, 1, true }, { V(150, 0, -126), 5, 1, false },
		{ V(196, 0, -102), 90, 2, false } }
	for _, s in stacks do
		local pos, rot, n, long = s[1], s[2], s[3], s[4]
		for i = 0, n - 1 do
			container(root, CF(pos + V(0, i * 8.6, 0)) * ANG(0, RAD(rot + (i % 2) * 3 - 1.5), 0), long, nextCol())
		end
	end
	-- the east edge, beyond the sled track
	for i, z in { 40, 62, 112 } do
		container(root, CF(194, 0, z) * ANG(0, RAD(90), 0), false, nextCol())
		if i ~= 2 then
			container(root, CF(194, 8.6, z) * ANG(0, RAD(92), 0), false, nextCol())
		end
	end
	-- the west edge, by the bunker
	container(root, CF(-194, 0, 104) * ANG(0, RAD(90), 0), true, nextCol())
	container(root, CF(-194, 8.6, 104) * ANG(0, RAD(88), 0), false, nextCol())
	container(root, CF(-182, 0, 136) * ANG(0, RAD(10), 0), false, nextCol())
end

-- tyre marks curving across the ground
local function skids(root: Instance, center: Vector3, radius: number, a0: number, a1: number)
	if not TEX.skid or TEX.skid == "" then
		return
	end
	for _, r in { radius, radius + 5 } do
		local steps = math.max(3, math.floor(math.abs(a1 - a0) * r / 6))
		for i = 0, steps - 1 do
			local t0 = a0 + (a1 - a0) * i / steps
			local t1 = a0 + (a1 - a0) * (i + 1) / steps
			local p0 = center + V(math.cos(t0), 0, math.sin(t0)) * r + V(0, 0.03, 0)
			local p1 = center + V(math.cos(t1), 0, math.sin(t1)) * r + V(0, 0.03, 0)
			local len = (p1 - p0).Magnitude + 0.2
			local seg = deco(part(root, "Skid", V(1.2, 0.04, len), CFrame.lookAt((p0 + p1) / 2, p1), DARK, M.SmoothPlastic))
			seg.Transparency = 1
			texture(seg, TEX.skid, { NID.Top }, 1.2, 5, nil, 0.15)
		end
	end
end

-------------------------------------------------------------------------------- build
function MapBuild.build(): any
	local rng = Random.new(7)
	local root = Instance.new("Folder")
	root.Name = "Map"
	local props = Instance.new("Folder")
	props.Name = "Props"
	local out: any = { folder = root, props = props, traps = {} }
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = root

	local okDesert, err = pcall(desert, rng)
	if not okDesert then
		warn("MapBuild: the desert failed: " .. tostring(err))
		-- a plain floor so the yard still works
		part(root, "Ground", V(FENCE * 2 + 40, 4, FENCE * 2 + 40), CF(0, -2, 0), DIRT, M.Ground)
	end

	-- roads and stains ----------------------------------------------------------------------------------------
	local function road(a: Vector3, b: Vector3, w: number, centre: boolean?)
		local len = (b - a).Magnitude
		local pa, pb = V(a.X, ROAD - 0.3, a.Z), V(b.X, ROAD - 0.3, b.Z)
		local cf = CFrame.lookAt((pa + pb) / 2, pb)
		part(root, "Road", V(w, 0.6, len), cf, ASPHALT, M.Asphalt)
		for _, s in { -1, 1 } do
			deco(part(root, "Paint", V(0.35, 0.04, len), cf * CF(s * (w / 2 - 0.8), 0.32, 0), WHITE, M.SmoothPlastic))
		end
		if centre then
			for i = 0, math.floor(len / 10) - 1 do
				deco(part(root, "Paint", V(0.35, 0.04, 5), cf * CF(0, 0.32, -len / 2 + 5 + i * 10), YELLOW, M.SmoothPlastic))
			end
		end
	end
	road(V(0, 0, 1150), V(0, 0, FENCE + 1), 14, true) -- out into the desert
	road(V(0, 0, FENCE + 1), V(0, 0, 150), 16, true)
	road(V(0, 0, 112), V(0, 0, 58), 12, false)
	road(V(-FENCE + 14, 0, 66), V(FENCE - 14, 0, 66), 14, true)
	road(V(-24, 0, 140), V(-150, 0, 140), 10, false) -- to the bunker
	road(V(-111, 0, 60), V(-111, 0, -12), 10, false) -- to the hangar
	road(V(8, 0, 182), V(140, 0, 182), 10, false) -- to the sled
	road(V(140, 0, 178), V(140, 0, 150), 10, false)
	for _ = 1, 16 do
		local z = if rng:NextNumber() < 0.5 then 66 + rng:NextNumber(-5, 5) else rng:NextNumber(150, 205)
		local x = if z > 100 then rng:NextNumber(-6, 6) else rng:NextNumber(-150, 150)
		mark(decor, TEX.oil, V(x, ROAD, z), rng:NextNumber(3, 7), rng:NextNumber(0, TAU), nil, 0.1)
	end
	skids(decor, V(-60, ROAD, 40), 22, 0.2, 2.2)
	skids(decor, V(70, ROAD, 50), 16, 3.6, 5.6)
	skids(decor, V(0, ROAD, 175), 30, -0.4, 0.9)

	-- the perimeter ----------------------------------------------------------------------------------------
	fence(root)
	gate(root)
	for _, p in { V(-198, 0, -198), V(198, 0, -198), V(198, 0, 198), V(-198, 0, 198), V(205, 0, -20), V(-205, 0, 56) } do
		floodlight(root, p, V(0, 0, 10))
	end
	poles(decor, { V(-150, 0, 198), V(-90, 0, 202), V(-30, 0, 206), V(18, 0, 236), V(18, 0, 310), V(18, 0, 390),
		V(18, 0, 470), V(18, 0, 550), V(18, 0, 630), V(18, 0, 710), V(18, 0, 790), V(18, 0, 870), V(18, 0, 950) })

	-- the buildings round the edges, wrecks and clutter --------------------------------------------------
	bunker(root)
	hangar(root)
	waterTower(root)
	fuelTanks(root)
	containers(root)
	car(decor, CF(150, 0, -100) * ANG(0, RAD(-80), 0), "wreck")
	car(decor, CF(166, 0, -96) * ANG(0, RAD(-110), 0), "wreck", C(160, 150, 120))
	car(decor, CF(134, 0, -142) * ANG(0, RAD(20), 0), "wreck", C(110, 120, 96))
	car(decor, CF(-118, SLAB, -26) * ANG(0, RAD(185), 0), "clean")
	car(decor, CF(26, SLAB, 124) * ANG(0, RAD(90), 0), "clean")
	local stacks: { { any } } = { { V(-36, 0, 150), 5 }, { V(-33, 0, 152), 4 }, { V(-30, 0, 150), 3 },
		{ V(120, 0, 160), 5 }, { V(123, 0, 158), 3 }, { V(-130, 0, 40), 4 }, { V(-127, 0, 42), 6 }, { V(60, 0, -150), 4 },
		{ V(64, 0, -148), 3 }, { V(-60, 0, -150), 5 }, { V(180, 0, 160), 4 } }
	for _, t in stacks do
		tyres(decor, t[1], t[2])
	end
	local barrels: { { any } } = { { V(-176, 0, 150), 1 }, { V(-178, 0, 153), 2 }, { V(-174, 0, 154), 3 },
		{ V(88, 0, -176), 1 }, { V(91, 0, -177), 3 }, { V(-140, 0, -40), 2 }, { V(-137, 0, -42), 1 } }
	for _, d in barrels do
		local col = ({ C(170, 40, 32), C(36, 70, 140), C(56, 110, 60) })[d[2]]
		part(decor, "Barrel", V(3.2, 2.3, 2.3), CF(d[1] + V(0, 1.6, 0)) * ANG(0, 0, RAD(90)), col, M.Metal,
			Enum.PartType.Cylinder)
	end
	for _ = 1, 34 do
		local a = rng:NextNumber(0, TAU)
		local d = rng:NextNumber(250, 520)
		local x, z = math.cos(a) * d, math.sin(a) * d
		if not (math.abs(x) < 34 and z > 150) then
			cactus(decor, V(x, 0, z), rng:NextNumber(8, 17), rng)
		end
	end

	-- player spawn and the dummy dispenser ----------------------------------------------------------------
	part(root, "Plaza", V(48, 0.6, 40), CF(0, SLAB - 0.3, 130), CONCRETE, M.Concrete)
	for x = -24, 24, 8 do
		paint(root, V(0.15, 0, 40), V(x, SLAB, 130), CONCRETE_DARK)
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = V(12, 1, 12)
	spawn.CFrame = CF(0, SLAB + 0.5, 132)
	spawn.Color = C(112, 118, 126)
	spawn.Material = M.DiamondPlate
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
	-- the crash-test target painted on the pad, hazard tape all round it
	local spawnMark = deco(part(root, "SpawnMark", V(9, 0.05, 9), CF(0, SLAB + 1.03, 132), WHITE, M.SmoothPlastic))
	spawnMark.Transparency = 1
	decal(spawnMark, MARKER, NID.Top)
	for _, e in { { V(12.6, 0.3, 0.6), V(0, 0, -6.3) }, { V(12.6, 0.3, 0.6), V(0, 0, 6.3) },
		{ V(0.6, 0.3, 12), V(-6.3, 0, 0) }, { V(0.6, 0.3, 12), V(6.3, 0, 0) } } do
		hazard(root, "SpawnEdge", e[1], CF(V(0, SLAB + 0.15, 132) + e[2]))
	end
	out.playerSpawn = CF(0, 3, 132)
	-- the safety board
	-- (it faces the spawn, to the south)
	part(root, "SafetyBoard", V(14, 7, 0.6), CF(-16, 8.2, 118), WHITE, M.SmoothPlastic)
	local head = part(root, "SafetyHead", V(13, 2, 0.1), CF(-16, 10.4, 118.35), WHITE, M.SmoothPlastic)
	sign(head, NID.Back, "DAYS WITHOUT AN INCIDENT", DARK, WHITE)
	local zero = part(root, "SafetyCount", V(5, 3.8, 0.1), CF(-16, 7.1, 118.35), WHITE, M.SmoothPlastic)
	sign(zero, NID.Back, "0", RED, WHITE)
	for _, x in { -22, -10 } do
		part(root, "BoardLeg", V(0.5, 11, 0.5), CF(x, 5.5, 118.4), STEEL, M.Metal)
	end
	-- the dispenser stands at the plaza's north-east corner, facing the spawn; new dummies walk out north of it
	local disp = kiosk(root, "Dispenser", V(16, SLAB, 114), RAD(180), "DUMMIES")
	out.traps.dispenser = { prompt = prompt(disp, "Spawn dummy", "Dispenser"), at = CF(16, 0, 102) }

	-- the yard: dummies wander here; crates and drums to knock about; the sweeper arm --------------------
	local yard = V(0, 0, 18)
	part(root, "YardPad", V(0.6, 82, 82), CF(yard + V(0, SLAB - 0.3, 0)) * ANG(0, 0, RAD(90)), CONCRETE, M.Concrete,
		Enum.PartType.Cylinder)
	ring(root, yard + V(0, SLAB, 0), 38, 0.6, YELLOW)
	ring(root, yard + V(0, SLAB, 0), 16.5, 0.4, WHITE)
	for _, x in { -18, 18 } do
		paint(root, V(0.3, 0, 60), yard + V(x, SLAB, 0), WHITE)
		paint(root, V(60, 0, 0.3), yard + V(0, SLAB, x), WHITE)
	end
	for _ = 1, 5 do
		mark(decor, TEX.oil, yard + V(rng:NextNumber(-30, 30), SLAB, rng:NextNumber(-30, 30)), rng:NextNumber(2.5, 5),
			rng:NextNumber(0, TAU), nil, 0.25)
	end
	for _, c in { V(-26, 2, 2), V(-24, 2, 7), V(-24, 6.1, 4.5), V(27, 2, 30), V(22, 2, -10), V(-12, 1.5, 40) } do
		crate(props, yard + c + V(0, SLAB, 0), if c.Y > 5 then 3 else 4)
	end
	for i, c in { V(28, 1.7, 0), V(30, 1.7, 3), V(-30, 1.7, 26), V(10, 1.7, 44), V(-6, 1.7, -14) } do
		drum(props, yard + c + V(0, SLAB, 0), if i % 2 == 0 then C(36, 70, 140) else C(170, 40, 32))
	end
	for _, c in { V(-8, 0, 26), V(-4, 0, 26), V(0, 0, 26), V(4, 0, 26), V(8, 0, 26) } do
		cone(props, yard + c + V(0, SLAB, 0))
	end
	-- barriers round the yard, with gaps to walk through
	for i = 0, 11 do
		if i % 3 ~= 0 then
			local a = i / 12 * TAU + 0.26
			jersey(root, CF(yard + V(math.cos(a), 0, math.sin(a)) * 43) * ANG(0, -a, 0),
				if i % 2 == 0 then CONCRETE else C(230, 228, 222))
		end
	end
	-- the sweeper: a hazard-striped arm turning on a post, at knee height
	local post = part(root, "SweeperPost", V(3.6, 2.4, 2.4), CF(yard + V(0, 1.8, 0)) * ANG(0, 0, RAD(90)), DARK, M.Metal,
		Enum.PartType.Cylinder)
	local arm = part(root, "SweeperArm", V(30, 1.1, 1.1), CF(yard + V(0, 1.5, 0)), YELLOW, M.SmoothPlastic)
	arm.Anchored = false
	arm.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0.1)
	if TEX.hazard and TEX.hazard ~= "" then
		texture(arm, TEX.hazard, { NID.Front, NID.Back, NID.Top, NID.Bottom }, 3)
	else
		for i = -2, 2 do
			local s = deco(part(root, "SweeperStripe", V(2.6, 1.16, 1.16), arm.CFrame * CF(i * 6, 0, 0), DARK,
				M.SmoothPlastic))
			s.Anchored = false
			s.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = arm, s
			w.Parent = s
		end
	end
	local ax = CFrame.fromMatrix(Vector3.zero, V(0, 1, 0), V(1, 0, 0))
	local a0 = Instance.new("Attachment")
	-- the post is a cylinder turned upright, so its own X axis is the world's up: the hinge axis
	a0.CFrame = CF(post.CFrame:PointToObjectSpace(yard + V(0, 1.5, 0)))
	a0.Parent = post
	local noc = Instance.new("NoCollisionConstraint")
	noc.Part0, noc.Part1 = post, arm
	noc.Parent = arm
	local a1 = Instance.new("Attachment")
	a1.CFrame = ax
	a1.Parent = arm
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.MotorMaxTorque = 1e7
	hinge.MotorMaxAcceleration = 3
	hinge.AngularVelocity = 0.8
	hinge.Parent = arm
	local sweepBox = kiosk(root, "SweeperControl", yard + V(48, SLAB, -6), RAD(-90), "SWEEPER")
	out.traps.sweeper = { arm = arm, hinge = hinge, prompt = prompt(sweepBox, "Stop", "Sweeper") }

	-- wrecking ball ------------------------------------------------------------------------------------
	local wb = V(-95, 0, 22)
	part(root, "WreckPad", V(34, 0.6, 40), CF(wb + V(0, SLAB - 0.3, 0)), CONCRETE, M.Concrete)
	ring(root, wb + V(0, SLAB, 0), 10, 0.5, YELLOW)
	local pivotY = 50
	for _, dz in { -15, 15 } do
		part(root, "WreckPillar", V(2.4, pivotY + 2, 2.4), CF(wb + V(0, (pivotY + 2) / 2, dz)), YELLOW, M.Metal)
		part(root, "WreckFoot", V(5, 1.2, 5), CF(wb + V(0, 0.6, dz)), CONCRETE_DARK, M.Concrete)
		-- raking struts, outside the ball's swing
		span(root, "WreckStrut", wb + V(0, 0.5, dz + 10 * math.sign(dz)), wb + V(0, 26, dz), 1.2, YELLOW, M.Metal)
	end
	local beam = part(root, "WreckBeam", V(2.4, 2.4, 33), CF(wb + V(0, pivotY + 1, 0)), YELLOW, M.Metal)
	local ropeLen = 46
	local ball = part(root, "WreckingBall", V(7, 7, 7), CF(wb + V(0, pivotY - ropeLen, 0)), C(46, 46, 50), M.Metal,
		Enum.PartType.Ball)
	ball.CustomPhysicalProperties = PhysicalProperties.new(7, 0.3, 0.05)
	local holdAngle = RAD(65)
	local holdCF = CF(wb + V(math.sin(holdAngle) * ropeLen, pivotY - math.cos(holdAngle) * ropeLen, 0))
	ball.CFrame = holdCF
	local ra = Instance.new("Attachment")
	ra.Position = beam.CFrame:PointToObjectSpace(wb + V(0, pivotY, 0))
	ra.Parent = beam
	local rb = Instance.new("Attachment")
	rb.Parent = ball
	local rope = Instance.new("RodConstraint")
	rope.Attachment0 = ra
	rope.Attachment1 = rb
	rope.Length = ropeLen
	rope.Visible = true
	rope.Thickness = 0.35
	rope.Color = BrickColor.new("Dark stone grey")
	rope.Parent = ball
	local wbBox = kiosk(root, "WreckControl", wb + V(22, SLAB, 24), RAD(180), "WRECKING BALL")
	local wbSign = part(root, "WreckSign", V(14, 3, 0.4), CF(wb + V(0, 6, -21)), DARK, M.SmoothPlastic)
	sign(wbSign, NID.Back, "WRECKING BALL")
	out.traps.wreck = { ball = ball, hold = holdCF, prompt = prompt(wbBox, "Release", "Wrecking ball") }

	-- the cannon and its target wall ---------------------------------------------------------------------
	local cn = V(100, 0, 92)
	part(root, "CannonPad", V(22, 0.6, 22), CF(cn + V(0, SLAB - 0.3, 0)), CONCRETE, M.Concrete)
	local plinth = part(root, "CannonBase", V(10, 2, 10), CF(cn + V(0, 1, 0)), CONCRETE_DARK, M.Concrete)
	column(root, "Turntable", cn + V(0, 2.3, 0), 0.6, 9, DARK, M.Metal)
	local elev = RAD(22)
	local aim = CF(cn + V(0, 5, 0)) * ANG(elev, 0, 0) -- looking north (-Z), tipped up
	part(root, "CannonBarrel", V(10, 3.2, 3.2), aim * CF(0, 0, -2) * ANG(0, RAD(90), 0), C(52, 56, 52), M.Metal,
		Enum.PartType.Cylinder)
	for i = -1, 1 do
		deco(part(root, "CannonRing", V(0.6, 3.7, 3.7), aim * CF(0, 0, -2 + i * 3.6) * ANG(0, RAD(90), 0), C(34, 36, 34),
			M.Metal, Enum.PartType.Cylinder))
	end
	deco(part(root, "MuzzleBrake", V(1.4, 4.2, 4.2), aim * CF(0, 0, -7.2) * ANG(0, RAD(90), 0), C(34, 36, 34), M.Metal,
		Enum.PartType.Cylinder))
	for _, dx in { -2.3, 2.3 } do
		part(root, "CannonWheel", V(0.8, 5, 5), CF(cn + V(dx, 4.4, 0)), C(80, 56, 36), M.Wood, Enum.PartType.Cylinder)
	end
	for i = 0, 9 do
		local a = RAD(110 + i * 16)
		part(root, "Sandbag", V(2.6, 1, 1.4), CF(cn + V(math.cos(a) * 9, 0.5 + (i % 2) * 0.9, math.sin(a) * 9))
			* ANG(0, -a, 0), C(176, 154, 112), M.Fabric)
	end
	local cnBox = kiosk(root, "CannonControl", cn + V(9, SLAB, 7), RAD(-90), "CANNON")
	out.traps.cannon = { muzzle = aim * CF(0, 0, -7.5), speed = 130, prompt = prompt(cnBox, "Load & fire", "Cannon"),
		plinth = plinth }
	local wallZ = -62
	local target = part(root, "TargetWall", V(44, 32, 4), CF(100, 16, wallZ), C(204, 198, 186), M.Concrete)
	decal(target, TEX.grime, NID.Back, nil, 0.2)
	for _, dx in { -24, 24 } do
		part(root, "WallButtress", V(4, 30, 8), CF(100 + dx, 15, wallZ - 4), CONCRETE_DARK, M.Concrete)
	end
	for i, r in { 14, 10, 6, 2.5 } do
		deco(part(root, "Bullseye", V(0.3, r * 2, r * 2), CF(100, 14, wallZ + 2.1 + i * 0.02) * ANG(0, RAD(90), 0),
			if i % 2 == 1 then RED else WHITE, M.SmoothPlastic, Enum.PartType.Cylinder))
	end
	ring(root, V(100, 0, 30), 18, 0.4, WHITE)
	paint(root, V(0.6, 0, 120), V(100, 0, 20), WHITE)

	-- the drop tower ------------------------------------------------------------------------------------
	local tw = V(-95, 0, -88)
	local H = 60
	local towerRed = C(196, 60, 40)
	part(root, "TowerPad", V(30, 0.6, 30), CF(tw + V(-4, SLAB - 0.3, 0)), CONCRETE, M.Concrete)
	for _, c in { V(-7, 0, -7), V(7, 0, -7), V(-7, 0, 7), V(7, 0, 7) } do
		part(root, "TowerLeg", V(1.4, H, 1.4), CF(tw + c + V(0, H / 2, 0)), towerRed, M.Metal)
	end
	for _, f in { { V(-7, 0, -7), V(7, 0, -7) }, { V(-7, 0, 7), V(7, 0, 7) }, { V(7, 0, -7), V(7, 0, 7) } } do
		for y = 0, 40, 20 do
			span(root, "TowerBrace", tw + f[1] + V(0, y + 1, 0), tw + f[2] + V(0, y + 19, 0), 0.4, towerRed, M.Metal)
		end
	end
	for _, y in { 20, 40, H } do
		part(root, "TowerDeck", V(16, 1, 16), CF(tw + V(0, y - 0.5, 0)), C(96, 100, 106), M.DiamondPlate)
	end
	-- railings on the north and south sides at the top (the ladder comes up on the east, the board is west)
	for _, z in { -7.8, 7.8 } do
		hazard(root, "Rail", V(16, 1, 0.4), CF(tw + V(0, H + 3, z)))
		for _, x in { -7.5, 0, 7.5 } do
			part(root, "RailPost", V(0.3, 3, 0.3), CF(tw + V(x, H + 1.5, z)), STEEL, M.Metal)
		end
	end
	part(root, "DivingBoard", V(12, 0.6, 3.2), CF(tw + V(-13.5, H - 0.3, 0)), C(220, 220, 214), M.SmoothPlastic)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "Ladder"
	ladder.Anchored = true
	ladder.Size = V(2, H, 2)
	ladder.CFrame = CF(tw + V(9, H / 2, 0))
	ladder.Color = YELLOW
	ladder.Parent = root
	local towerTop = deco(part(root, "AviationLight", V(0.9, 0.9, 0.9), CF(tw + V(7, H + 4, 7)), C(255, 40, 30), M.Neon,
		Enum.PartType.Ball))
	towerTop:SetAttribute("Blink", 1.5)
	part(root, "LandingPad", V(22, 0.6, 22), CF(tw + V(-22, SLAB - 0.25, 0)), CONCRETE, M.Concrete)
	ring(root, tw + V(-22, SLAB + 0.05, 0), 9, 0.5, RED)
	ring(root, tw + V(-22, SLAB + 0.05, 0), 4, 0.5, RED)
	local twBox = kiosk(root, "TowerLift", tw + V(14, SLAB, 10), RAD(-90), "DROP TOWER")
	out.traps.tower = { top = CF(tw + V(0, H, 0)), board = CF(tw + V(-16, H, 0)),
		ride = prompt(twBox, "Ride to the top", "Lift"), send = prompt(twBox, "Send a dummy up", "Lift", 0.3) }

	-- the staircase -------------------------------------------------------------------------------------
	local st = V(0, 0, -34) -- bottom step
	local steps, rise, run, wide = 30, 1.2, 2.6, 16
	for i = 1, steps do
		local top = i * rise
		part(root, "Step", V(wide, top, run), CF(st + V(0, top / 2, -(i - 0.5) * run)), if i % 2 == 0 then CONCRETE
			else C(166, 160, 150), M.Concrete)
		deco(part(root, "Nosing", V(wide, 0.08, 0.3), CF(st + V(0, top + 0.04, -(i - 1) * run - 0.15)), YELLOW,
			M.SmoothPlastic))
	end
	local topY = steps * rise
	local landZ = st.Z - steps * run - 6
	-- stringers: a sloped concrete cheek each side (a wedge, high end north), with a red handrail on top
	local flight = steps * run
	for _, x in { -(wide / 2 + 0.5), wide / 2 + 0.5 } do
		part(root, "Stringer", V(1, topY, flight), CF(st + V(x, topY / 2, -flight / 2)) * ANG(0, math.pi, 0),
			CONCRETE_DARK, M.Concrete, Enum.PartType.Wedge)
		local a, b = st + V(x, 3.4, 0), st + V(x, topY + 3.4, -flight)
		span(root, "Handrail", a, b, 0.35, RED, M.Metal, true)
		for k = 0, 6 do
			local f = k / 6
			local base = st + V(x, topY * f, -flight * f)
			part(root, "RailPost", V(0.3, 3.4, 0.3), CF(base + V(0, 1.7, 0)), STEEL, M.Metal)
		end
	end
	part(root, "Landing", V(wide, topY, 12), CF(st.X, topY / 2, landZ), CONCRETE, M.Concrete)
	for _, x in { -8.2, 8.2 } do
		hazard(root, "LandingRail", V(0.4, 1, 12), CF(st.X + x, topY + 3, landZ))
		for _, z in { -5.5, 5.5 } do
			part(root, "RailPost", V(0.3, 3, 0.3), CF(st.X + x, topY + 1.5, landZ + z), STEEL, M.Metal)
		end
	end
	local stSign = part(root, "StairsSign", V(16, 3, 0.4), CF(st.X, topY + 7, landZ - 6), DARK, M.SmoothPlastic)
	sign(stSign, NID.Front, "THE STAIRS")
	sign(stSign, NID.Back, "THE STAIRS")
	for _, x in { -7.5, 7.5 } do
		part(root, "SignLeg", V(0.4, 7, 0.4), CF(st.X + x, topY + 3.5, landZ - 6), STEEL, M.Metal)
	end
	local stBox = kiosk(root, "StairsLift", st + V(12, SLAB, 4), RAD(-90), "STAIRS LIFT")
	out.traps.stairs = { top = CF(st.X, topY, landZ + 2) * ANG(0, RAD(180), 0),
		ride = prompt(stBox, "Ride to the top", "Lift"), send = prompt(stBox, "Send a dummy up", "Lift", 0.3) }

	-- trampoline and launch pad ---------------------------------------------------------------------------
	local tr = V(-55, 0, 96)
	part(root, "TrampPad", V(24, 0.6, 26), CF(tr + V(0, SLAB - 0.3, -2)), CONCRETE, M.Concrete)
	part(root, "TrampolineFrame", V(1.2, 15, 15), CF(tr + V(0, 0.9, 0)) * ANG(0, 0, RAD(90)), DARK, M.Metal,
		Enum.PartType.Cylinder)
	local bed = part(root, "Trampoline", V(0.4, 12.6, 12.6), CF(tr + V(0, 1.65, 0)) * ANG(0, 0, RAD(90)), C(30, 60, 140),
		M.Fabric, Enum.PartType.Cylinder)
	for i = 0, 15 do
		local a = i / 16 * TAU
		deco(part(root, "Spring", V(0.25, 0.25, 1.1), CFrame.lookAt(tr + V(math.cos(a) * 6.9, 1.75, math.sin(a) * 6.9),
			tr + V(0, 1.75, 0)), GALV, M.Metal))
	end
	out.traps.trampoline = { bed = bed, center = tr + V(0, 1.85, 0), radius = 6.3 }
	bed:SetAttribute("Bounce", 88) -- players' own clients bounce them (they own their characters' physics)
	local trSign = part(root, "TrampSign", V(12, 2.5, 0.4), CF(tr + V(0, 5, -9)), DARK, M.SmoothPlastic)
	sign(trSign, NID.Back, "TRAMPOLINE")
	sign(trSign, NID.Front, "TRAMPOLINE")
	local lp = V(55, 0, 96)
	part(root, "PadPad", V(22, 0.6, 26), CF(lp + V(0, SLAB - 0.3, -2)), CONCRETE, M.Concrete)
	local pad = part(root, "LaunchPad", V(10, 0.6, 10), CF(lp + V(0, 0.3 + SLAB, 0)) * ANG(0, RAD(35), 0), C(60, 62, 70),
		M.DiamondPlate)
	local arrows = deco(part(root, "PadArrows", V(8, 0.02, 8), pad.CFrame * CF(0, 0.31, 0), C(60, 62, 70), M.SmoothPlastic))
	sign(arrows, NID.Top, "▲▲▲", YELLOW)
	hazard(root, "PadEdge", V(11, 0.7, 0.6), pad.CFrame * CF(0, 0, 5.3))
	hazard(root, "PadEdge", V(11, 0.7, 0.6), pad.CFrame * CF(0, 0, -5.3))
	out.traps.pad = { part = pad, launch = (pad.CFrame.LookVector * 52 + V(0, 78, 0)) }
	pad:SetAttribute("Launch", out.traps.pad.launch * 0.9)
	local lpSign = part(root, "PadSign", V(12, 2.5, 0.4), CF(lp + V(0, 5, 9)), DARK, M.SmoothPlastic)
	sign(lpSign, NID.Front, "LAUNCH PAD")
	sign(lpSign, NID.Back, "LAUNCH PAD")

	-- the crash sled: a rail up the east side into a concrete barrier ------------------------------------
	local sx, z0, z1 = 155, 148, -56 -- the sled starts at z0 and is stopped at z1
	local barrierZ = -76 -- the barrier's face
	part(root, "SledBed", V(10, 0.6, (z0 - z1) + 26), CF(sx, SLAB - 0.3, (z0 + z1) / 2 + 3), CONCRETE, M.Concrete)
	for _, dx in { -2.6, 2.6 } do
		part(root, "SledRail", V(0.5, 0.6, z0 - z1 + 8), CF(sx + dx, SLAB + 0.3, (z0 + z1) / 2), STEEL, M.Metal)
	end
	for z = z1, z0, 8 do
		paint(root, V(0.5, 0, 4), V(sx - 4.6, SLAB, z), YELLOW)
		paint(root, V(0.5, 0, 4), V(sx + 4.6, SLAB, z), YELLOW)
	end
	-- the sled slides on a prismatic joint from an invisible anchor; its motor drives it
	local anchor = deco(part(root, "SledAnchor", V(1, 1, 1), CF(sx, SLAB + 1.2, z0), DARK, M.SmoothPlastic))
	anchor.Transparency = 1
	local sledModel = Instance.new("Model")
	sledModel.Name = "Sled"
	local sled = part(sledModel, "SledBase", V(5.6, 0.8, 7), CF(sx, SLAB + 1.2, z0), RED, M.Metal)
	sled.Anchored = false
	sled.CanCollide = false
	sled.CustomPhysicalProperties = PhysicalProperties.new(2, 0, 0)
	local seatBack = part(sledModel, "SledBack", V(5.6, 4.4, 0.6), sled.CFrame * CF(0, 2.6, 3.2), RED, M.Metal)
	local pushBar = part(sledModel, "SledBar", V(5.8, 0.5, 0.5), sled.CFrame * CF(0, 1.4, -3.4), DARK, M.Metal)
	local skidL = part(sledModel, "SledSkid", V(0.6, 0.5, 7.4), sled.CFrame * CF(-2.6, -0.55, 0), DARK, M.Metal)
	local skidR = part(sledModel, "SledSkid", V(0.6, 0.5, 7.4), sled.CFrame * CF(2.6, -0.55, 0), DARK, M.Metal)
	for _, p in { seatBack, pushBar, skidL, skidR } do
		p.Anchored = false
		p.CanCollide = false
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = sled, p
		w.Parent = p
	end
	decal(seatBack, MARKER, NID.Back)
	sledModel.PrimaryPart = sled
	sledModel.Parent = root
	local axis = CFrame.fromMatrix(Vector3.zero, V(0, 0, -1), V(0, 1, 0)) -- X pointing north: the sled's line
	local sa0 = Instance.new("Attachment")
	sa0.CFrame = axis
	sa0.Parent = anchor
	local sa1 = Instance.new("Attachment")
	sa1.CFrame = axis
	sa1.Parent = sled
	local slide = Instance.new("PrismaticConstraint")
	slide.Attachment0 = sa0
	slide.Attachment1 = sa1
	slide.LimitsEnabled = true
	slide.LowerLimit = 0
	slide.UpperLimit = z0 - z1
	slide.Restitution = 0
	slide.ActuatorType = Enum.ActuatorType.Motor
	slide.MotorMaxForce = 1e9
	slide.MotorMaxAcceleration = 60
	slide.Velocity = 0
	slide.Parent = sled
	-- the stop at the end of the line, and the barrier beyond it
	for _, dx in { -2.6, 2.6 } do
		span(root, "Buffer", V(sx + dx, SLAB + 1.2, z1 - 4.4), V(sx + dx, SLAB + 1.2, z1 - 7.5), 1.1, C(60, 62, 66), M.Metal,
			true)
	end
	hazard(root, "BufferBeam", V(8, 2.4, 1.4), CF(sx, SLAB + 1.2, z1 - 8.2))
	local barrier = part(root, "ImpactBarrier", V(30, 14, 12), CF(sx, 7, barrierZ - 6), C(196, 190, 178), M.Concrete)
	decal(barrier, TEX.grime, NID.Back, nil, 0.3)
	local face = deco(part(root, "BarrierFace", V(16, 9, 0.1), CF(sx, 6, barrierZ + 0.06), WHITE, M.SmoothPlastic))
	face.Transparency = 1
	decal(face, MARKER, NID.Back)
	local bsign = part(root, "BarrierSign", V(22, 2.4, 0.2), CF(sx, 12.4, barrierZ + 0.1), DARK, M.SmoothPlastic)
	sign(bsign, NID.Back, "IMPACT BARRIER 07", YELLOW)
	for _, dx in { -13, 13 } do
		tyres(decor, V(sx + dx, 0, barrierZ + 3), 5)
		tyres(decor, V(sx + dx * 0.78, 0, barrierZ + 3.4), 4)
	end
	-- a high-speed camera on a stand, watching the barrier
	local camPos = V(sx - 16, 0, barrierZ + 12)
	column(root, "CameraStand", camPos + V(0, 2.5, 0), 5, 0.4, DARK, M.Metal)
	local cam = part(root, "HighSpeedCamera", V(1.4, 1.4, 2.4), CFrame.lookAt(camPos + V(0, 5.6, 0), V(sx, 5, barrierZ)),
		C(30, 30, 34), M.Metal)
	deco(part(root, "Lens", V(0.9, 0.9, 0.5), cam.CFrame * CF(0, 0, -1.4), C(20, 40, 60), M.Glass))
	local rec = deco(part(root, "RecLight", V(0.25, 0.25, 0.25), cam.CFrame * CF(0.5, 0.75, 0.6), C(255, 30, 30), M.Neon,
		Enum.PartType.Ball))
	rec:SetAttribute("Blink", 1)
	local sledBox = kiosk(root, "SledControl", V(sx + 10, SLAB, z0 + 2), RAD(-90), "CRASH SLED")
	local sledSign = part(root, "SledSign", V(16, 2.6, 0.4), CF(sx, 6, z0 + 13), DARK, M.SmoothPlastic)
	sign(sledSign, NID.Back, "CRASH SLED", YELLOW)
	sign(sledSign, NID.Front, "CRASH SLED", YELLOW)
	for _, x in { -7, 7 } do
		part(root, "SignLeg", V(0.4, 6, 0.4), CF(sx + x, 3, z0 + 13), STEEL, M.Metal)
	end
	out.traps.sled = { sled = sled, slide = slide, start = sled.CFrame, length = z0 - z1, barrierZ = barrierZ,
		prompt = prompt(sledBox, "Launch sled", "Crash sled", 0.25) }

	-- dust drifting over the desert --------------------------------------------------------------------------
	if TEX.dust and TEX.dust ~= "" then
		for i, at in { V(0, 3, -330), V(330, 3, 0), V(-330, 3, 0), V(0, 3, 0) } do
			local e = deco(part(decor, "DustSource", if i == 4 then V(380, 1, 380) elseif i == 1 then V(560, 1, 120)
				else V(120, 1, 560), CF(at), SAND, M.SmoothPlastic))
			e.Transparency = 1
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = TEX.dust
			pe.Color = ColorSequence.new(C(226, 196, 150))
			pe.LightInfluence = 1
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 26) })
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82),
				NumberSequenceKeypoint.new(1, 1) })
			pe.Lifetime = NumberRange.new(9, 14)
			pe.Rate = if i == 4 then 1.2 else 2.5
			pe.Speed = NumberRange.new(2, 5)
			pe.SpreadAngle = Vector2.new(60, 10)
			pe.EmissionDirection = NID.Top
			pe.Acceleration = V(5, -0.2, 2)
			pe.Rotation = NumberRange.new(0, 360)
			pe.RotSpeed = NumberRange.new(-12, 12)
			pe.Shape = Enum.ParticleEmitterShape.Box
			pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			pe.Parent = e
		end
	end

	-- where dummies spawn and wander -------------------------------------------------------------------
	out.spawns = {}
	for _, p in { V(-20, 0, 6), V(20, 0, 6), V(-22, 0, 34), V(22, 0, 34), V(0, 0, 46), V(-95, 0, 30), V(100, 0, 20),
		V(-55, 0, 82), V(55, 0, 82), V(0, 0, -20) } do
		table.insert(out.spawns, CF(p) * ANG(0, math.random() * 6.28, 0))
	end
	out.zones = {
		{ center = yard, radius = 32 },
		{ center = wb, radius = 11 },
		{ center = V(100, 0, 20), radius = 22 },
		{ center = tr + V(0, 0, -10), radius = 10 },
		{ center = lp + V(0, 0, -10), radius = 10 },
		{ center = st + V(0, 0, 14), radius = 10 },
		{ center = tw + V(-20, 0, 0), radius = 10 },
	}
	root.Parent = workspace
	props.Parent = workspace
	return out
end

return MapBuild
