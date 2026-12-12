--!strict
-- Builds Test Site 7 at runtime (so tests can check it). MapBuild.build() -> handles for Main and Traps.
-- An outdoor crash-test yard inside concrete walls, north is -Z:
--   south: player spawn and the dummy dispenser; the trampoline (west) and the launch pad (east)
--   middle: the yard (crates, drums, cones, the sweeper arm), the wrecking ball (west), the cannon (east)
--   north: the drop tower with a diving board (west), the long staircase (middle), the cannon's target wall (east)

local MapBuild = {}

local C = Color3.fromRGB
local M = Enum.Material
local V = Vector3.new
local CF = CFrame.new

local CONCRETE = C(156, 154, 148)
local CONCRETE_DARK = C(118, 116, 112)
local ASPHALT = C(64, 64, 66)
local YELLOW = C(236, 190, 40)
local STEEL = C(120, 124, 130)
local DARK = C(40, 42, 46)
local WHITE = C(232, 232, 228)
local RED = C(196, 40, 36)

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

-- a painted line or patch on the ground (a thin part just above it)
local function paint(parent: Instance, size: Vector3, pos: Vector3, color: Color3, rot: number?): BasePart
	return deco(part(parent, "Paint", V(size.X, 0.04, size.Z), CF(pos.X, 0.02, pos.Z) * CFrame.Angles(0, rot or 0, 0),
		color, M.SmoothPlastic))
end

local function ring(parent: Instance, pos: Vector3, radius: number, width: number, color: Color3)
	local segs = math.max(16, math.floor(radius * 1.6))
	for i = 1, segs do
		local a = (i / segs) * math.pi * 2
		local len = 2 * math.pi * radius / segs + 0.15
		local p = pos + V(math.cos(a) * radius, 0, math.sin(a) * radius)
		paint(parent, V(width, 0, len), p, color, -a)
	end
end

local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3?, bg: Color3?)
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
	f.Font = Enum.Font.GothamBlack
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

-- yellow and black hazard stripes along a beam (alternating blocks)
local function hazard(parent: Instance, name: string, size: Vector3, cf: CFrame, n: number): { BasePart }
	local out = {}
	local seg = size.X / n
	for i = 0, n - 1 do
		local p = part(parent, name, V(seg, size.Y, size.Z), cf * CF(-size.X / 2 + seg * (i + 0.5), 0, 0),
			if i % 2 == 0 then YELLOW else DARK, M.SmoothPlastic)
		table.insert(out, p)
	end
	return out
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

local function kiosk(parent: Instance, name: string, pos: Vector3, face: number, title: string): BasePart
	local body = part(parent, name, V(3, 5, 2), CF(pos + V(0, 2.5, 0)) * CFrame.Angles(0, face, 0), STEEL, M.DiamondPlate)
	local top = part(parent, name .. "Sign", V(4, 1.4, 0.3), body.CFrame * CF(0, 3.4, 0), DARK, M.SmoothPlastic)
	sign(top, Enum.NormalId.Front, title)
	sign(top, Enum.NormalId.Back, title)
	local light = deco(part(parent, "Light", V(0.8, 0.3, 0.1), body.CFrame * CF(0, 1.4, -1.02), C(90, 255, 120), M.Neon))
	local _ = light
	return body
end

local function crate(parent: Instance, pos: Vector3, s: number)
	local p = part(parent, "Crate", V(s, s, s), CF(pos) * CFrame.Angles(0, math.random() * 6, 0), C(164, 120, 70), M.WoodPlanks)
	p.Anchored = false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.6, 0.1)
end

local function drum(parent: Instance, pos: Vector3, color: Color3)
	local p = part(parent, "Drum", V(3.2, 2.3, 2.3), CF(pos) * CFrame.Angles(0, 0, math.rad(90)), color, M.Metal,
		Enum.PartType.Cylinder)
	p.Anchored = false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.4, 0.2)
end

local function cone(parent: Instance, pos: Vector3)
	local b = part(parent, "Cone", V(1.6, 0.2, 1.6), CF(pos + V(0, 0.1, 0)), C(236, 96, 24), M.SmoothPlastic)
	local t = part(parent, "ConeTop", V(1.8, 0.9, 0.9), CF(pos + V(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		C(236, 96, 24), M.SmoothPlastic, Enum.PartType.Cylinder)
	t.Size = V(1.9, 0.7, 0.7)
	b.Anchored, t.Anchored = false, false
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = b, t
	w.Parent = b
	t.Massless = true
end

function MapBuild.build(): any
	local root = Instance.new("Folder")
	root.Name = "Map"
	local props = Instance.new("Folder")
	props.Name = "Props"
	local out: any = { folder = root, props = props, traps = {} }

	-- ground, roads, walls -------------------------------------------------------------------------------
	part(root, "Ground", V(320, 4, 320), CF(0, -2, 0), CONCRETE, M.Concrete)
	paint(root, V(16, 0, 300), V(0, 0, 0), ASPHALT)
	paint(root, V(300, 0, 16), V(0, 0, 66), ASPHALT)
	for z = -140, 140, 12 do
		paint(root, V(0.4, 0, 6), V(0, 0, z), YELLOW)
	end
	for x = -140, 140, 12 do
		paint(root, V(6, 0, 0.4), V(x, 0, 66), YELLOW)
	end
	-- expansion joints in the slab
	for i = -150, 150, 20 do
		paint(root, V(0.15, 0, 300), V(i, 0, 0), CONCRETE_DARK)
		paint(root, V(300, 0, 0.15), V(0, 0, i), CONCRETE_DARK)
	end
	for _, w in { { V(320, 16, 4), V(0, 8, -158) }, { V(320, 16, 4), V(0, 8, 158) }, { V(4, 16, 320), V(-158, 8, 0) },
		{ V(4, 16, 320), V(158, 8, 0) } } do
		part(root, "Wall", w[1], CF(w[2]), CONCRETE_DARK, M.Concrete)
		local stripe = deco(part(root, "WallStripe", w[1] + V(0.1, -14.8, 0.1), CF(w[2] + V(0, -2.5, 0)), YELLOW,
			M.SmoothPlastic))
		local _ = stripe
	end
	local banner = part(root, "Banner", V(60, 8, 1), CF(0, 12, -155.5), DARK, M.SmoothPlastic)
	sign(banner, Enum.NormalId.Back, "TEST SITE 7", YELLOW)

	-- player spawn and the dummy dispenser ----------------------------------------------------------------
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = V(12, 1, 12)
	spawn.CFrame = CF(0, 0.5, 132)
	spawn.Color = C(52, 56, 64)
	spawn.Material = M.DiamondPlate
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
	out.playerSpawn = CF(0, 3, 132)
	local disp = kiosk(root, "Dispenser", V(0, 0, 108), 0, "DUMMIES")
	out.traps.dispenser = { prompt = prompt(disp, "Spawn dummy", "Dispenser"), at = CF(0, 0, 100) }

	-- the yard: dummies wander here; crates and drums to knock about; the sweeper arm --------------------
	local yard = V(0, 0, 18)
	ring(root, yard, 34, 0.5, YELLOW)
	for _, x in { -18, 0, 18 } do
		paint(root, V(0.3, 0, 60), yard + V(x, 0, 0), WHITE)
		paint(root, V(60, 0, 0.3), yard + V(0, 0, x), WHITE)
	end
	for _, c in { V(-26, 2, 2), V(-24, 2, 7), V(-24, 6.1, 4.5), V(27, 2, 30), V(22, 2, -10), V(-12, 1.5, 40) } do
		crate(props, yard + c, if c.Y > 5 then 3 else 4)
	end
	for i, c in { V(28, 1.7, 0), V(30, 1.7, 3), V(-30, 1.7, 26), V(10, 1.7, 44), V(-6, 1.7, -14) } do
		drum(props, yard + c, if i % 2 == 0 then C(36, 70, 140) else C(170, 40, 32))
	end
	for _, c in { V(-8, 0, 26), V(-4, 0, 26), V(0, 0, 26), V(4, 0, 26), V(8, 0, 26) } do
		cone(props, yard + c)
	end
	-- the sweeper: a hazard-striped arm turning on a post, at knee height
	local post = part(root, "SweeperPost", V(3.6, 2.4, 2.4), CF(yard + V(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		DARK, M.Metal, Enum.PartType.Cylinder)
	local arm = part(root, "SweeperArm", V(30, 1.1, 1.1), CF(yard + V(0, 1.5, 0)), YELLOW, M.SmoothPlastic)
	arm.Anchored = false
	arm.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0.1)
	for i = -2, 2 do
		local s = deco(part(root, "SweeperStripe", V(2.6, 1.16, 1.16), arm.CFrame * CF(i * 6, 0, 0), DARK, M.SmoothPlastic))
		s.Anchored = false
		s.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = arm, s
		w.Parent = s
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
	local sweepBox = kiosk(root, "SweeperControl", yard + V(40, 0, -6), math.rad(-90), "SWEEPER")
	out.traps.sweeper = { arm = arm, hinge = hinge, prompt = prompt(sweepBox, "Stop", "Sweeper") }

	-- wrecking ball ------------------------------------------------------------------------------------
	local wb = V(-95, 0, 22)
	ring(root, wb, 10, 0.5, YELLOW)
	local pivotY = 50
	for _, dz in { -15, 15 } do
		part(root, "WreckPillar", V(2.4, pivotY + 2, 2.4), CF(wb + V(0, (pivotY + 2) / 2, dz)), STEEL, M.Metal)
	end
	local beam = part(root, "WreckBeam", V(2.4, 2.4, 33), CF(wb + V(0, pivotY + 1, 0)), STEEL, M.Metal)
	local ropeLen = 46
	local ball = part(root, "WreckingBall", V(7, 7, 7), CF(wb + V(0, pivotY - ropeLen, 0)), C(46, 46, 50), M.Metal,
		Enum.PartType.Ball)
	ball.CustomPhysicalProperties = PhysicalProperties.new(7, 0.3, 0.05)
	local holdAngle = math.rad(65)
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
	local wbBox = kiosk(root, "WreckControl", wb + V(22, 0, 24), math.rad(180), "WRECKING BALL")
	local wbSign = part(root, "WreckSign", V(14, 3, 0.4), CF(wb + V(0, 6, -17)), DARK, M.SmoothPlastic)
	sign(wbSign, Enum.NormalId.Back, "WRECKING BALL")
	out.traps.wreck = { ball = ball, hold = holdCF, prompt = prompt(wbBox, "Release", "Wrecking ball") }

	-- the cannon and its target wall ---------------------------------------------------------------------
	local cn = V(100, 0, 92)
	local plinth = part(root, "CannonBase", V(10, 2, 10), CF(cn + V(0, 1, 0)), CONCRETE_DARK, M.Concrete)
	local elev = math.rad(22)
	local aim = CF(cn + V(0, 5, 0)) * CFrame.Angles(elev, 0, 0) -- looking north (-Z), tipped up
	local barrel = part(root, "CannonBarrel", V(10, 3.2, 3.2), aim * CF(0, 0, -2) * CFrame.Angles(0, math.rad(90), 0),
		C(52, 56, 52), M.Metal, Enum.PartType.Cylinder)
	for i = -1, 1 do
		deco(part(root, "CannonRing", V(0.6, 3.7, 3.7), aim * CF(0, 0, -2 + i * 3.6) * CFrame.Angles(0, math.rad(90), 0),
			C(34, 36, 34), M.Metal, Enum.PartType.Cylinder))
	end
	for _, dx in { -2.3, 2.3 } do
		part(root, "CannonWheel", V(0.8, 5, 5), CF(cn + V(dx, 4.4, 0)), C(80, 56, 36), M.Wood, Enum.PartType.Cylinder)
	end
	local _ = barrel
	local cnBox = kiosk(root, "CannonControl", cn + V(9, 0, 6), math.rad(-90), "CANNON")
	out.traps.cannon = { muzzle = aim * CF(0, 0, -7.5), speed = 130, prompt = prompt(cnBox, "Load & fire", "Cannon"),
		plinth = plinth }
	local wallZ = -62
	local target = part(root, "TargetWall", V(44, 32, 4), CF(100, 16, wallZ), C(210, 206, 196), M.Concrete)
	for i, r in { 14, 10, 6, 2.5 } do
		local disc = deco(part(root, "Bullseye", V(0.3, r * 2, r * 2), CF(100, 14, wallZ + 2.1 + i * 0.02) *
			CFrame.Angles(0, math.rad(90), 0), if i % 2 == 1 then RED else WHITE, M.SmoothPlastic, Enum.PartType.Cylinder))
		local _2 = disc
	end
	ring(root, V(100, 0, 30), 18, 0.4, WHITE)
	paint(root, V(0.6, 0, 120), V(100, 0, 20), WHITE)

	-- the drop tower ------------------------------------------------------------------------------------
	local tw = V(-95, 0, -88)
	local H = 60
	for _, c in { V(-7, 0, -7), V(7, 0, -7), V(-7, 0, 7), V(7, 0, 7) } do
		part(root, "TowerLeg", V(1.4, H, 1.4), CF(tw + c + V(0, H / 2, 0)), STEEL, M.Metal)
	end
	for _, y in { 20, 40, H } do
		part(root, "TowerDeck", V(16, 1, 16), CF(tw + V(0, y - 0.5, 0)), C(96, 100, 106), M.DiamondPlate)
	end
	-- railings on three sides at the top (the west side is the diving board)
	-- railings on the north and south sides at the top (the ladder comes up on the east, the board is west)
	for _, z in { -7.8, 7.8 } do
		hazard(root, "Rail", V(16, 1, 0.4), CF(tw + V(0, H + 3, z)), 8)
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
	ring(root, tw + V(-22, 0, 0), 9, 0.5, RED)
	ring(root, tw + V(-22, 0, 0), 4, 0.5, RED)
	local twBox = kiosk(root, "TowerLift", tw + V(14, 0, 10), math.rad(-90), "DROP TOWER")
	out.traps.tower = { top = CF(tw + V(0, H, 0)), board = CF(tw + V(-16, H, 0)),
		ride = prompt(twBox, "Ride to the top", "Lift"), send = prompt(twBox, "Send a dummy up", "Lift", 0.3) }

	-- the staircase -------------------------------------------------------------------------------------
	local st = V(0, 0, -34) -- bottom step
	local steps, rise, run, wide = 30, 1.2, 2.6, 16
	for i = 1, steps do
		local top = i * rise
		part(root, "Step", V(wide, top, run), CF(st + V(0, top / 2, -(i - 0.5) * run)), if i % 2 == 0 then CONCRETE else
			C(146, 144, 138), M.Concrete)
		deco(part(root, "Nosing", V(wide, 0.08, 0.3), CF(st + V(0, top + 0.04, -(i - 1) * run - 0.15)), YELLOW,
			M.SmoothPlastic))
	end
	local topY = steps * rise
	local landZ = st.Z - steps * run - 6
	part(root, "Landing", V(wide, topY, 12), CF(st.X, topY / 2, landZ), CONCRETE, M.Concrete)
	local stSign = part(root, "StairsSign", V(16, 3, 0.4), CF(st.X, topY + 6, landZ - 6), DARK, M.SmoothPlastic)
	sign(stSign, Enum.NormalId.Front, "THE STAIRS")
	local stBox = kiosk(root, "StairsLift", st + V(12, 0, 4), math.rad(-90), "STAIRS LIFT")
	out.traps.stairs = { top = CF(st.X, topY, landZ + 2) * CFrame.Angles(0, math.rad(180), 0),
		ride = prompt(stBox, "Ride to the top", "Lift"), send = prompt(stBox, "Send a dummy up", "Lift", 0.3) }

	-- trampoline and launch pad ---------------------------------------------------------------------------
	local tr = V(-55, 0, 96)
	part(root, "TrampolineFrame", V(1.2, 15, 15), CF(tr + V(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), DARK, M.Metal,
		Enum.PartType.Cylinder)
	local bed = part(root, "Trampoline", V(0.4, 12.6, 12.6), CF(tr + V(0, 1.65, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		C(30, 60, 140), M.Fabric, Enum.PartType.Cylinder)
	out.traps.trampoline = { bed = bed, center = tr + V(0, 1.85, 0), radius = 6.3 }
	bed:SetAttribute("Bounce", 88) -- players' own clients bounce them (they own their characters' physics)
	local trSign = part(root, "TrampSign", V(12, 2.5, 0.4), CF(tr + V(0, 5, -9)), DARK, M.SmoothPlastic)
	sign(trSign, Enum.NormalId.Back, "TRAMPOLINE")
	local lp = V(55, 0, 96)
	local pad = part(root, "LaunchPad", V(10, 0.6, 10), CF(lp + V(0, 0.3, 0)) * CFrame.Angles(0, math.rad(35), 0),
		C(60, 62, 70), M.DiamondPlate)
	local arrows = deco(part(root, "PadArrows", V(8, 0.02, 8), pad.CFrame * CF(0, 0.31, 0), C(60, 62, 70), M.SmoothPlastic))
	sign(arrows, Enum.NormalId.Top, "▲▲▲", YELLOW)
	hazard(root, "PadEdge", V(11, 0.7, 0.6), pad.CFrame * CF(0, 0, 5.3), 6)
	hazard(root, "PadEdge", V(11, 0.7, 0.6), pad.CFrame * CF(0, 0, -5.3), 6)
	out.traps.pad = { part = pad, launch = (pad.CFrame.LookVector * 52 + V(0, 78, 0)) }
	pad:SetAttribute("Launch", out.traps.pad.launch * 0.9)
	local lpSign = part(root, "PadSign", V(12, 2.5, 0.4), CF(lp + V(0, 5, 9)), DARK, M.SmoothPlastic)
	sign(lpSign, Enum.NormalId.Front, "LAUNCH PAD")

	-- where dummies spawn and wander -------------------------------------------------------------------
	out.spawns = {}
	for _, p in { V(-20, 0, 6), V(20, 0, 6), V(-22, 0, 34), V(22, 0, 34), V(0, 0, 46), V(-95, 0, 30), V(100, 0, 20),
		V(-55, 0, 82), V(55, 0, 82), V(0, 0, -20) } do
		table.insert(out.spawns, CF(p) * CFrame.Angles(0, math.random() * 6.28, 0))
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
