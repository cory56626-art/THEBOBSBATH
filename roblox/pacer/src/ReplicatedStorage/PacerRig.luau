-- The Pacer's body on each client: the sculpted model (tools/pacer_model.py; the server loads the asset into
-- ReplicatedStorage.PacerModel) animated procedurally every frame.
--   rig = PacerRig.build(template)       -- a clone of the model, in workspace
--   foot = PacerRig.step(rig, dt, st)    -- st: pos (ground), look, head, speed, state, stage, silent,
--                                        --     kill: Vector3?, check: Vector3?, slam
--                                        -- returns "L"/"R" the moment a foot lands; rig.footAt[side] is where
-- What it is (the user's design): a 7'9" humanoid of yellow carpet with a normal household lightbulb for a head
-- (the filament is its eyes), and no arms: its arms ARE pull-chain strings, which coil and tighten like tentacles.
--   legs    a gait cycle whose feet stay put while they're down (it bounds at a run: its legs can't keep up),
--           two-bone IK puts the knees where they have to go
--   spine   hunched, leaning into a chase, crouched low and craning when it stalks, twitching
--   head    snaps to new angles and drifts back; turns further than a neck should when it stands still
--   arms    a bunch of simulated ball chains from each shoulder, with "muscles": they hang and curl like
--           tentacles, each its own way; the long ones rise into hooks when it stalks while the short ones writhe;
--           they stream back and lash in a chase, whip to a closet handle, and coil round whoever it catches
--   bulb    a warmer light than Level 0's tubes: bright in a chase, dim and stuttering when it stalks
-- Model space is the model's own: y up, it faces -z, its left is -x. Bones keep their rest offsets (Bone.CFrame);
-- every frame sets Bone.Transform, and moves the anchored parts with one BulkMoveTo.

local PacerRig = {}

local Data = require(script.Parent:WaitForChild("PacerModelData"))

local BRASS = Color3.fromRGB(184, 148, 84)
local CHAIN = Color3.fromRGB(200, 194, 178)
local FILAMENT = Color3.fromRGB(255, 200, 135)
-- each arm is a bunch of pull-chain strings, not one: PER_SIDE of them from each shoulder, of ragged lengths (the
-- two longest do the reaching), NPTS points each
local PER_SIDE, NPTS = 5, 16
local LENGTHS = { 5.6, 4.8, 4.1, 3.5, 2.9 }
local BEAD = 0.11

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

local function smooth(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- the smallest rotation that turns unit vector a onto unit vector b
local function rotBetween(a: Vector3, b: Vector3): CFrame
	local axis = a:Cross(b)
	local s = axis.Magnitude
	local c = math.clamp(a:Dot(b), -1, 1)
	if s < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, c))
end

-- a frame at the middle of a..b whose x axis runs along it (for the chain's rods: cylinders lie along x)
local function along(a: Vector3, b: Vector3): CFrame
	local d = b - a
	local len = d.Magnitude
	local x = if len > 1e-5 then d / len else Vector3.yAxis
	local ref = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local y = (ref - x * ref:Dot(x)).Unit
	return CFrame.fromMatrix((a + b) / 2, x, y)
end

local function newPart(parent: Instance, name: string, shape: Enum.PartType, size: Vector3, color: Color3,
	mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function PacerRig.build(template: Model): any
	local m = template:Clone()
	m.Name = "ThePacer"
	local P: { [string]: BasePart } = {}
	local bones: { [string]: Bone } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			P[d.Name] = d
		elseif d:IsA("Bone") then
			bones[d.Name] = d
		elseif d:IsA("AnimationController") then
			d:Destroy()
		end
	end
	m.Parent = workspace
	local rootBone = bones.Root
	local rootPart = rootBone.Parent :: BasePart
	rootPart.Transparency = 1

	-- what the model's own parts are made of
	local body = P.Body
	body.Material = Enum.Material.Fabric
	body.CastShadow = true
	for _, n in { "Socket", "Key", "Screw", "LCap", "RCap", "Knob" } do
		if P[n] then
			P[n].Material = Enum.Material.Metal
			P[n].Color = if n == "Key" then Color3.fromRGB(150, 118, 66) else BRASS
			P[n].Reflectance = 0.12
		end
	end
	P.Glass.Material = Enum.Material.Glass
	P.Glass.Color = Color3.fromRGB(255, 250, 236)
	P.Glass.Transparency = 0.5
	P.Glass.CastShadow = false
	P.Stem.Material = Enum.Material.Glass
	P.Stem.Transparency = 0.55
	P.Stem.CastShadow = false
	P.Wires.Material = Enum.Material.Metal
	P.Wires.Color = Color3.fromRGB(70, 66, 60)
	P.Filament.Material = Enum.Material.Neon
	P.Filament.Color = FILAMENT
	P.Filament.CastShadow = false

	-- rest pose: where every part sits relative to the bone that carries it
	local rest: { [string]: CFrame } = {}
	for n, b in bones do
		rest[n] = b.CFrame
	end
	local rp0 = rootPart.CFrame
	local headFromNeck = CFrame.new(Data.HeadFromNeck)
	local headW0 = bones.Neck.WorldCFrame * headFromNeck
	local chestW0 = bones.Chest.WorldCFrame
	local carried = {} -- { part, "root" | "head" | "chest", rel }
	table.insert(carried, { body, "root", rp0:ToObjectSpace(body.CFrame) })
	for _, n in { "Socket", "Key", "Screw", "Glass", "Stem", "Wires", "Filament" } do
		table.insert(carried, { P[n], "head", headW0:ToObjectSpace(P[n].CFrame) })
	end
	for _, n in { "LCap", "RCap" } do
		table.insert(carried, { P[n], "chest", chestW0:ToObjectSpace(P[n].CFrame) })
	end
	-- a small glow inside the glass, and the light: warm, the wrong colour for Level 0
	local glow = newPart(m, "Glow", Enum.PartType.Ball, Vector3.new(0.12, 0.12, 0.12), FILAMENT, Enum.Material.Neon)
	glow.Transparency = 0.3
	table.insert(carried, { glow, "head", headW0:ToObjectSpace(P.Glass.CFrame) })
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 168, 92)
	light.Range = 20
	light.Brightness = 2.2
	light.Shadows = true
	light.Parent = glow

	-- the arm-strings: from each shoulder a bunch of ball chains (a bead at each point, thin rods between to read as
	-- one string), spread round the shoulder cap, each with a brass pull knob on the end
	local knobTemplate = P.Knob
	local chains = {}
	for _, side in { "L", "R" } do
		for j = 1, PER_SIDE do
			local len = LENGTHS[j] * (0.94 + math.random() * 0.12)
			local a = (j - 1) / PER_SIDE * math.pi * 2 + (if side == "L" then 0.3 else 0)
			local ch = { side = side, j = j, n = NPTS, seg = len / NPTS, pts = {}, old = {}, beads = {}, rods = {}, curl = 0,
				curlWant = 0, curlAt = math.random() * 3, sway = math.random() * 10, phase = math.random() * math.pi * 2,
				plane = a, off = Vector3.new(0, math.cos(a) * 0.13 - 0.04, math.sin(a) * 0.13) }
			for _ = 1, NPTS do
				local b = newPart(m, side .. "Bead", Enum.PartType.Ball, Vector3.new(BEAD, BEAD, BEAD), CHAIN, Enum.Material.Metal)
				b.Reflectance = 0.15
				table.insert(ch.beads, b)
				table.insert(ch.rods, newPart(m, side .. "Rod", Enum.PartType.Cylinder, Vector3.new(ch.seg, 0.035, 0.035), CHAIN,
					Enum.Material.Metal))
			end
			local knob = knobTemplate:Clone()
			knob.Name = side .. "Knob"
			knob.Size *= 0.8
			knob.Parent = m
			ch.knob = knob
			table.insert(chains, ch)
		end
	end
	knobTemplate:Destroy()
	P.Knob = nil

	local list = { rootPart }
	for _, c in carried do
		table.insert(list, c[1])
	end
	for _, ch in chains do
		for _, b in ch.beads do
			table.insert(list, b)
		end
		for _, r in ch.rods do
			table.insert(list, r)
		end
		table.insert(list, ch.knob)
	end
	P.Bulb = P.Glass -- sounds play from the bulb
	P.LHand, P.RHand = P.LCap, P.RCap
	local feet = {}
	for _, side in { "L", "R" } do
		feet[side] = { cur = Vector3.zero, air = false, pitch = 0 }
	end
	-- leg measurements, in the model's frame (the Root bone sits on the ground between its feet)
	local rootW0 = rootBone.WorldCFrame
	local hipH = rootW0:PointToObjectSpace(bones.LHip.WorldPosition).Y
	local ankleH = rootW0:PointToObjectSpace(bones.LAnkle.WorldPosition).Y
	local legLen = bones.LKnee.CFrame.Position.Magnitude + bones.LAnkle.CFrame.Position.Magnitude
	return {
		model = m, P = P, bones = bones, rest = rest, rootPart = rootPart, rootRel = rootBone.CFrame,
		headFromNeck = headFromNeck, carried = carried, list = list, cfs = {}, light = light, glow = glow,
		chains = chains, feet = feet, footAt = {}, hipH = hipH, ankleH = ankleH, legLen = legLen,
		gait = 0, phase = 0, dir = Vector3.new(0, 0, -1),
		t = 0, lean = 0, crouch = 0, speed = 0, vel = Vector3.zero, lastPos = nil :: Vector3?, bob = 0,
		headPitch = 0, headRoll = 0, headYaw = 0, twitchAt = 0, twitchRoll = 0, twitchYaw = 0, twitchPitch = 0,
		glitch = 0, bright = 1, flick = 0, coil = 0, slam = 0, owl = 0, settled = false, pos = Vector3.zero,
	}
end

local LEG_X = 0.29 * Data.Scale

-- st = { pos: Vector3 (ground), look, head, speed, state, stage, silent, kill: Vector3?, check: Vector3?, slam }
function PacerRig.step(rig: any, dt: number, st: any): string?
	rig.t += dt
	local t = rig.t
	local state = st.state or "wander"
	local speed = st.speed or 0
	rig.speed += (speed - rig.speed) * smooth(8, dt)
	local v = rig.speed
	local chase = state == "chase" or state == "hunt"
	local stalk = state == "stalk" or state == "ambush" or state == "check"
	local killing = st.kill ~= nil
	local stage = st.stage or 0
	local run = math.clamp((v - 12) / 30, 0, 1)
	-- how it's actually moving over the ground (for placing its feet ahead of it)
	local pos: Vector3 = st.pos
	if rig.lastPos and dt > 0 then
		local d = pos - rig.lastPos
		if d.Magnitude < 20 then
			rig.vel = rig.vel:Lerp(Vector3.new(d.X, 0, d.Z) / dt, smooth(10, dt))
		else
			rig.vel = Vector3.zero -- teleported
		end
	end
	rig.lastPos = pos

	-- posture
	local lean = if killing then -0.3 elseif chase then -(0.3 + 0.55 * run) elseif stalk then -0.6 else -0.16
	local crouch = if stalk then 1 elseif chase then 0.35 * run elseif killing then -0.1 else 0
	rig.lean += (lean - rig.lean) * smooth(5, dt)
	rig.crouch += (crouch - rig.crouch) * smooth(4, dt)
	rig.slam = math.max(0, rig.slam - dt * 3)
	if st.slam then
		rig.slam = 1
	end

	-- twitches: the head snaps to a new angle and slowly drifts back
	if t >= rig.twitchAt then
		local calm = state == "wander" or state == "search" or stalk
		rig.twitchAt = t + (if calm then 0.7 + math.random() * 2.4 else 1.8 + math.random() * 3)
		if calm or math.random() < 0.3 then
			rig.twitchRoll = (math.random() * 2 - 1) * (if stalk then 0.8 else 0.55)
			rig.twitchYaw = (math.random() * 2 - 1) * 0.6
			rig.twitchPitch = (math.random() * 2 - 1) * 0.4
			if math.random() < 0.25 then
				rig.glitch = 0.18
			end
		end
	end
	rig.glitch = math.max(0, rig.glitch - dt)
	local decay = smooth(if chase then 3 else 0.9, dt)
	rig.twitchRoll -= rig.twitchRoll * decay
	rig.twitchYaw -= rig.twitchYaw * decay
	rig.twitchPitch -= rig.twitchPitch * decay
	local owl = if (state == "wander" or state == "ambush") and v < 0.5 then math.sin(t * 0.55) * 2.4 else 0
	rig.owl += (owl - rig.owl) * smooth(1.5, dt)
	local headYaw = math.clamp(st.head or 0, -1.2, 1.2) + rig.twitchYaw + rig.owl
	rig.headYaw += (headYaw - rig.headYaw) * smooth(if chase then 10 else 6, dt)
	local headRoll = rig.twitchRoll + (if stalk then 0.45 else 0)
	local headPitch = rig.twitchPitch + (if killing then -0.5 else 0) - rig.lean * 0.9 + (if stalk then 0.2 else 0)

	-- the bulb: bright in a chase, dim and stuttering while it stalks, blinding when it kills
	local bright = if killing then 3.5 elseif chase then 1.4 + 0.35 * stage elseif stalk then 0.22 else 0.9
	if math.random() < (if stalk then 0.12 else 0.02) then
		rig.flick = 0.06 + math.random() * 0.1
	end
	rig.flick = math.max(0, rig.flick - dt)
	local b = bright * (if rig.flick > 0 then 0.08 else 1)
	rig.bright += (b - rig.bright) * smooth(if rig.flick > 0 then 60 else 10, dt)

	-- ---------------------------------------------------------------------------------------- the feet
	-- A gait cycle, not foot-planting: its legs are 3 studs long and it runs at 54 studs a second, so it can't
	-- keep a foot on the ground for long. Steps per second rise with speed; each foot is down for as much of the
	-- cycle as its legs can reach (most of it at a walk, a fraction at a run: it bounds), and while it's down it
	-- moves back at exactly the ground's speed, so it stays put where it landed.
	local jitter = if rig.glitch > 0 then Vector3.new((math.random() - 0.5) * 0.3, 0, (math.random() - 0.5) * 0.3)
		else Vector3.zero
	local rootW = CFrame.new(pos + jitter) * A(0, st.look or 0, 0)
	local fwd = rootW.LookVector
	local vel = rig.vel
	local vmag = vel.Magnitude
	local gait = math.clamp((vmag - 0.4) / 2, 0, 1)
	rig.gait += (gait - rig.gait) * smooth(if gait > rig.gait then 8 else 4, dt)
	gait = rig.gait
	local dir = if vmag > 0.3 then vel / vmag else fwd
	rig.dir = rig.dir:Lerp(dir, smooth(12, dt))
	dir = if rig.dir.Magnitude > 0.1 then rig.dir.Unit else fwd
	local sps = math.clamp(1.6 + 0.14 * vmag, 1.6, 5.2) * (if stalk then 0.8 else 1) -- steps a second
	local stride = 2 * math.max(vmag, 0.5) / sps -- how far it travels in one cycle (two steps)
	local hipDrop = 0.12 + 0.16 * gait + rig.crouch * 1.0 + 0.3 * run + (if killing then -0.08 else 0)
	local vert = rig.hipH - hipDrop - rig.ankleH
	local reach = math.sqrt(math.max(rig.legLen ^ 2 - vert * vert, 0.04)) * 0.92
	local duty = math.clamp(2 * reach / stride, 0.12, 0.62) -- the share of the cycle each foot is down
	local contact = duty * stride
	rig.phase = (rig.phase + dt * sps / 2 * gait) % 1
	local lift = (if stalk then 1.25 elseif chase then 0.5 + 0.6 * run else 0.42)
	local planted: string? = nil
	local bobAmt = 0
	for i, side in { "L", "R" } do
		local f = rig.feet[side]
		local sx = if side == "L" then -LEG_X else LEG_X
		local home = (rootW * CFrame.new(sx * 1.08, 0, 0)).Position
		local p = (rig.phase + (if i == 2 then 0.5 else 0)) % 1
		local off, up, pitch
		if p < duty then
			off = (0.5 - p / duty) * contact
			up, pitch = 0, 0
			if f.air and gait > 0.3 then
				planted = side
				rig.footAt[side] = Vector3.new(home.X, 0, home.Z) + dir * off
			end
			f.air = false
		else
			local u = (p - duty) / (1 - duty)
			local e = u * u * (3 - 2 * u)
			off = (-0.5 + e) * contact
			up = lift * math.sin(math.pi * u) * (0.6 + 0.4 * math.min(stride / 4, 1))
			pitch = -0.8 * math.sin(math.pi * u) + 0.35 * math.max(0, u - 0.7) / 0.3
			f.air = true
			bobAmt = math.max(bobAmt, math.sin(math.pi * u))
		end
		local want = Vector3.new(home.X, rig.ankleH, home.Z) + (dir * off + Vector3.new(0, up, 0)) * gait
		f.cur = want
		f.pitch = pitch * gait
	end
	local L, R = rig.feet.L, rig.feet.R
	local airL = if L.air then 1 else 0
	local airR = if R.air then 1 else 0

	-- ---------------------------------------------------------------------------------------- the skeleton
	local rest = rig.rest
	local bones = rig.bones
	local bob = bobAmt * (0.06 + 0.2 * run) * gait
	hipDrop -= bob
	local sway = (airL - airR) * 0.07 * gait
	local Tpelvis = CFrame.new(0, -hipDrop, 0) * A(rig.lean * 0.25 - rig.slam * 0.4, sway * 1.5, sway)
	local rootBoneW = rootW
	local pelvisW = rootBoneW * rest.Pelvis * Tpelvis
	local Tspine = A(rig.lean * 0.35 - rig.slam * 0.35 - 0.1, -sway * 1.2, -sway * 0.6)
	local spineW = pelvisW * rest.Spine * Tspine
	local Tchest = A(rig.lean * 0.4 - 0.26 - rig.slam * 0.3 + (if stalk then -0.25 else 0), -sway, math.sin(t * 9) * 0.03 * rig.slam)
	local chestW = spineW * rest.Chest * Tchest
	local Tneck = A(headPitch * 0.15 + (if stalk then 0.1 else -0.05), rig.headYaw * 0.35, headRoll * 0.4)
	local neckW = chestW * rest.Neck * Tneck
	local headW = neckW * rig.headFromNeck * A(headPitch * 0.85 + 0.42, rig.headYaw * 0.65, headRoll * 0.6)
	bones.Pelvis.Transform = Tpelvis
	bones.Spine.Transform = Tspine
	bones.Chest.Transform = Tchest
	bones.Neck.Transform = Tneck

	-- legs: two-bone IK onto the feet
	for _, side in { "L", "R" } do
		local f = rig.feet[side]
		local hipBase = pelvisW * rest[side .. "Hip"]
		local kneeRest, ankRest = rest[side .. "Knee"], rest[side .. "Ankle"]
		local L1, L2 = kneeRest.Position.Magnitude, ankRest.Position.Magnitude
		local H = hipBase.Position
		local toT = f.cur - H
		local d = math.clamp(toT.Magnitude, math.abs(L1 - L2) + 0.05, (L1 + L2) * 0.999)
		local u = if toT.Magnitude > 1e-4 then toT.Unit else -Vector3.yAxis
		local bend = fwd - u * fwd:Dot(u)
		bend = if bend.Magnitude > 1e-3 then bend.Unit else rootW.RightVector:Cross(u).Unit
		local cosA = math.clamp((L1 * L1 + d * d - L2 * L2) / (2 * L1 * d), -1, 1)
		local K = H + (u * cosA + bend * math.sqrt(1 - cosA * cosA)) * L1
		local Apos = H + u * d
		local Thip = rotBetween(kneeRest.Position.Unit, hipBase:VectorToObjectSpace((K - H).Unit))
		local hipW = hipBase * Thip
		local kneeBase = hipW * kneeRest
		local Tknee = rotBetween(ankRest.Position.Unit, kneeBase:VectorToObjectSpace((Apos - K).Unit))
		local kneeW = kneeBase * Tknee
		local ankBase = kneeW * ankRest
		local Tank = ankBase.Rotation:Inverse() * rootW.Rotation * A(f.pitch, 0, 0)
		bones[side .. "Hip"].Transform = Thip
		bones[side .. "Knee"].Transform = Tknee
		bones[side .. "Ankle"].Transform = Tank
	end

	-- ---------------------------------------------------------------------------------------- the parts
	local cfs = {}
	local rootPart = rig.rootPart
	local rpCF = rootW * rig.rootRel:Inverse()
	cfs[rootPart] = rpCF
	for _, c in rig.carried do
		local frame = if c[2] == "head" then headW elseif c[2] == "chest" then chestW else rpCF
		cfs[c[1]] = frame * c[3]
	end

	-- ---------------------------------------------------------------------------------------- the arm-strings
	local g = Vector3.new(0, -60, 0)
	local coilT = st.kill or st.check
	rig.coil += ((if coilT then 1 else 0) - rig.coil) * smooth(if coilT then 8 else 3, dt)
	local steps = if dt > 1 / 45 then 2 else 1
	local sdt = dt / steps
	local right = rootW.RightVector
	for ci, ch in rig.chains do
		local sgn = if ch.side == "L" then -1 else 1
		local N, SEG, j = ch.n, ch.seg, ch.j
		local long = j <= 2 -- the two longest of the bunch do the reaching
		local anchor = (chestW * CFrame.new(Data[ch.side .. "StringFromChest"] + ch.off)).Position
		local pts, old = ch.pts, ch.old
		if not rig.settled then
			for k = 0, N do
				pts[k] = anchor + Vector3.new(0, -k * SEG, 0)
				old[k] = pts[k]
			end
		end
		-- the muscles: a shape each string is drawn towards, and how hard. Every string has a mind of its own.
		if t >= ch.curlAt then
			ch.curlAt = t + 1.5 + math.random() * 4.5
			ch.curlWant = if math.random() < 0.6 then 0.3 + math.random() * 0.7 else 0
		end
		ch.curl += (ch.curlWant - ch.curl) * smooth(1.6, dt)
		local out = right * sgn
		local fan = (j - (PER_SIDE + 1) / 2) / PER_SIDE -- -0.4 .. 0.4 across the bunch
		local shape: { Vector3 }? = nil
		local stiff = 0
		local function curlShape(amount: number, swayRate: number)
			shape = {}
			local p = anchor
			local swayA = math.sin(t * swayRate + ch.sway) * 0.35 + ch.plane
			local plane = (out * math.cos(swayA) + fwd * math.sin(swayA) * 0.8).Unit
			for k = 1, N do
				local f = k / N
				local th = amount * 3.6 * math.pi * f ^ 1.6
				local sdir = (-Vector3.yAxis * math.cos(th) + plane * math.sin(th)).Unit
				p += sdir * SEG
				shape[k] = p
			end
		end
		if killing then
			shape = nil
		elseif stalk and long then
			-- raised into hooks, reaching forward and fanned apart: held still, trembling
			shape = {}
			local p = anchor
			local spread = out * (0.35 + fan * 0.6) + Vector3.yAxis * fan * 0.4
			for k = 1, N do
				local f = k / N
				local e = math.clamp(f / 0.7, 0, 1)
				-- out and forward, rising to head height, then the last stretch hooks down like a claw
				local th = 0.7 + 1.45 * e * e * (3 - 2 * e) - 2.1 * math.max(0, (f - 0.72) / 0.28) ^ 2
				local sdir = (-Vector3.yAxis * math.cos(th) + fwd * math.sin(th) + spread * (1 - f)).Unit
				p += sdir * SEG
				shape[k] = p + Vector3.new(0, math.sin(t * 23 + k + ch.phase) * 0.012, 0)
			end
			stiff = 0.22
		elseif stalk then
			-- the short ones writhe, tight, round the shoulder
			curlShape(0.75 + 0.2 * math.sin(t * 2.3 + ch.phase), 2.1)
			stiff = 0.1
		elseif chase then
			-- streaming back, lashing, each out of step with the next
			shape = {}
			local p = anchor
			local ph = ch.phase
			for k = 1, N do
				local f = k / N
				local sdir = (-fwd * (0.55 + 0.4 * run) - Vector3.yAxis * (0.75 - 0.35 * run) + out * (0.3 + fan * 0.5)
					+ right * math.sin(t * 13 - f * 7 + ph) * (0.6 * f + 0.1)
					+ Vector3.yAxis * (math.sin(t * 9 - f * 6 + ph * 2) * (0.7 * f) + fan * 0.5)).Unit
				p += sdir * SEG
				shape[k] = p
			end
			stiff = 0.08
		elseif ch.curl > 0.05 then
			-- alive even when it's calm: slow tentacle curls from the tips, each string its own way
			curlShape(ch.curl, 0.7)
			stiff = 0.06 * ch.curl
		end
		-- whipped out to the closet handle (the long ones), or wound round whoever it caught (all of them)
		local coilHere = coilT and rig.coil > 0.05 and (st.kill or long)
		for _ = 1, steps do
			pts[0] = anchor
			for k = 1, N do
				local p = pts[k]
				local vk = (p - old[k]) * 0.982
				old[k] = p
				local np = p + vk + g * sdt * sdt
				if shape then
					np = np:Lerp(shape[k], stiff)
				end
				if coilHere then
					local f = k / N
					local target
					if st.kill then
						-- wound round the victim at different heights, tighter towards the tips
						local ang = t * 6 + ch.phase + f * 11 * (if j % 2 == 0 then -1 else 1)
						local r = 1.05 - f * 0.45 + (j % 2) * 0.12
						target = coilT + Vector3.new(math.cos(ang) * r, 1.3 - f * 2.4 + fan * 1.6, math.sin(ang) * r)
						target = anchor:Lerp(target, math.clamp(f * 1.6, 0, 1))
					else
						local bow = math.sin(math.pi * f) * (0.5 + fan)
						target = anchor:Lerp(coilT, f) + Vector3.new(0, bow, 0)
					end
					np = np:Lerp(target, rig.coil * 0.45)
				end
				if np.Y < 0.06 then
					np = Vector3.new(np.X, 0.06, np.Z)
					old[k] = old[k]:Lerp(np, 0.12) -- floor friction: dragged chain
				end
				pts[k] = np
			end
			for _ = 1, 5 do
				for k = 1, N do
					local a, bb = pts[k - 1], pts[k]
					local d = bb - a
					local len = d.Magnitude
					if len > 1e-5 then
						local diff = (len - SEG) / len
						if k == 1 then
							pts[k] = bb - d * diff
						else
							pts[k - 1] = a + d * (diff * 0.5)
							pts[k] = bb - d * (diff * 0.5)
						end
					end
				end
				pts[0] = anchor
			end
		end
		local beads, rods = ch.beads, ch.rods
		for k = 1, N do
			local a, bb = pts[k - 1], pts[k]
			cfs[beads[k]] = CFrame.new(bb)
			cfs[rods[k]] = along(a, bb)
		end
		local tip, prev = pts[N], pts[N - 1]
		local dirTip = tip - prev
		local down = if dirTip.Magnitude > 1e-4 then dirTip.Unit else -Vector3.yAxis
		local kcf = along(tip, tip + down) -- x along the chain
		cfs[ch.knob] = CFrame.fromMatrix(tip + down * (ch.knob.Size.Y / 2), kcf.YVector, down)
	end
	rig.settled = true

	-- write it all out
	local list, outCF = rig.list, rig.cfs
	table.clear(outCF)
	for i, p in list do
		outCF[i] = cfs[p] or p.CFrame
	end
	workspace:BulkMoveTo(list, outCF, Enum.BulkMoveMode.FireCFrameChanged)

	rig.light.Brightness = 2.2 * rig.bright
	rig.light.Range = 16 + 8 * math.min(rig.bright, 2)
	rig.glow.Transparency = math.clamp(0.75 - 0.3 * rig.bright, 0.05, 0.95)
	rig.P.Filament.Transparency = math.clamp(0.85 - 0.75 * rig.bright, 0, 0.85)
	rig.pos = pos
	if planted then
		return planted
	end
	return nil
end

function PacerRig.bulbPosition(rig: any): Vector3
	return rig.glow.Position
end

return PacerRig
