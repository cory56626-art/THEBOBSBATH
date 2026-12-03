-- LarryRig: Larry the black cat, built from parts and posed procedurally (a client-side visual).
--   local rig = Rig.build(parent)
--   Rig.pose(rig, rootCFrame, state)   -- state: see Rig.defaultState(); every field is a smooth 0..1 blend or an angle
-- Root CFrame: on the ground under Larry's middle, facing -Z (LookVector). He is about 4.5 studs long, 4 tall.

local Rig = {}

local FUR = Color3.fromRGB(24, 24, 28)
local FUR_LIGHT = Color3.fromRGB(38, 38, 44)
local PINK = Color3.fromRGB(232, 140, 158)
local EYE = Color3.fromRGB(255, 212, 36)
local EYE_GLOW = Color3.fromRGB(255, 36, 30)
local PUPIL = Color3.fromRGB(12, 12, 14)
local WHITE = Color3.fromRGB(250, 250, 250)
local RED = Color3.fromRGB(200, 30, 40)
local GOLD = Color3.fromRGB(255, 200, 60)

export type Rig = {
	model: Model,
	p: { [string]: BasePart },
	list: { BasePart },
	base: { [BasePart]: Vector3 },
	look: any,
}

-- colours: Larry by default; other cats pass their own (e.g. Gerald the hairless rival in his sweater)
Rig.LARRY = { fur = FUR, furLight = FUR_LIGHT, eyes = EYE, inner = PINK, material = Enum.Material.Fabric, name = "Larry" }
Rig.GERALD = { fur = Color3.fromRGB(222, 176, 168), furLight = Color3.fromRGB(235, 192, 184), eyes = Color3.fromRGB(150, 220, 255),
	inner = Color3.fromRGB(240, 150, 150), material = Enum.Material.SmoothPlastic, sweater = Color3.fromRGB(150, 40, 60),
	name = "Gerald" }

local N_TAIL = 9

local function mk(rig: Rig, name: string, kind: string, size: Vector3, color: Color3, material: Enum.Material?): BasePart
	local part: BasePart
	if kind == "wedge" then
		part = Instance.new("WedgePart")
	else
		part = Instance.new("Part")
	end
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = true
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if kind == "ell" or kind == "ecyl" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = if kind == "ell" then Enum.MeshType.Sphere else Enum.MeshType.Cylinder
		mesh.Parent = part
	elseif kind == "ball" then
		(part :: Part).Shape = Enum.PartType.Ball
	end
	part:SetAttribute("Kind", kind)
	part.Parent = rig.model
	rig.p[name] = part
	table.insert(rig.list, part)
	rig.base[part] = size
	return part
end

function Rig.build(parent: Instance, look: any?): Rig
	look = look or Rig.LARRY
	local model = Instance.new("Model")
	model.Name = look.name
	local rig: Rig = { model = model, p = {}, list = {}, base = {}, look = look }
	local fur = look.material
	local FUR, FUR_LIGHT, PINK, EYE = look.fur, look.furLight, look.inner, look.eyes
	mk(rig, "Body", "ell", Vector3.new(2.7, 2.4, 3.7), FUR, fur)
	mk(rig, "Chest", "ell", Vector3.new(2.3, 2.1, 1.7), FUR, fur)
	for _, s in { "L", "R" } do
		mk(rig, "Haunch" .. s, "ell", Vector3.new(1.15, 1.55, 1.8), FUR, fur)
	end
	mk(rig, "Head", "ell", Vector3.new(2.35, 2.0, 2.05), FUR, fur)
	for _, s in { "L", "R" } do
		mk(rig, "Cheek" .. s, "ell", Vector3.new(0.95, 0.8, 0.85), FUR, fur)
		mk(rig, "EarA" .. s, "wedge", Vector3.new(0.28, 1.05, 0.48), FUR, fur)
		mk(rig, "EarB" .. s, "wedge", Vector3.new(0.28, 1.05, 0.48), FUR, fur)
		mk(rig, "EarInA" .. s, "wedge", Vector3.new(0.1, 0.68, 0.28), PINK)
		mk(rig, "EarInB" .. s, "wedge", Vector3.new(0.1, 0.68, 0.28), PINK)
		mk(rig, "Eye" .. s, "ecyl", Vector3.new(0.1, 0.8, 0.74), EYE, Enum.Material.Neon)
		mk(rig, "Pupil" .. s, "ecyl", Vector3.new(0.1, 0.44, 0.38), PUPIL)
		mk(rig, "Shine" .. s, "ball", Vector3.new(0.17, 0.17, 0.17), WHITE, Enum.Material.Neon)
		for k = 1, 3 do
			mk(rig, ("Whisker%s%d"):format(s, k), "block", Vector3.new(1.25, 0.04, 0.04), Color3.fromRGB(220, 220, 225))
		end
	end
	mk(rig, "Muzzle", "ell", Vector3.new(1.0, 0.62, 0.55), FUR_LIGHT, fur)
	mk(rig, "Nose", "ell", Vector3.new(0.3, 0.19, 0.16), PINK)
	mk(rig, "Mouth", "block", Vector3.new(0.34, 0.05, 0.05), Color3.fromRGB(10, 10, 12))
	mk(rig, "MouthOpen", "ell", Vector3.new(0.46, 0.38, 0.22), Color3.fromRGB(200, 70, 90))
	for _, leg in { "FL", "FR", "BL", "BR" } do
		mk(rig, "Leg" .. leg, "ell", Vector3.new(0.62, 1, 0.62), FUR, fur)
		mk(rig, "Paw" .. leg, "ell", Vector3.new(0.74, 0.38, 0.88), FUR, fur)
	end
	for i = 1, N_TAIL - 1 do
		local d = 0.56 - (i - 1) * 0.025
		mk(rig, "Tail" .. i, "ell", Vector3.new(d, 0.6, d), FUR, fur)
	end
	mk(rig, "TailTip", "ball", Vector3.new(0.38, 0.38, 0.38), FUR, fur)
	if look.sweater then
		mk(rig, "Sweater", "ell", Vector3.new(2.85, 2.5, 3.2), look.sweater, Enum.Material.Fabric)
	end
	mk(rig, "Collar", "ecyl", Vector3.new(0.26, 2.05, 2.05), RED)
	mk(rig, "Bell", "ball", Vector3.new(0.34, 0.34, 0.34), GOLD, Enum.Material.Metal)
	model.PrimaryPart = rig.p.Body
	model.Parent = parent
	return rig
end

function Rig.defaultState()
	return {
		t = 0, -- seconds (breathing, tail sway)
		walk = 0, -- walking amount 0..1
		phase = 0, -- walk cycle (radians)
		sit = 0,
		loaf = 0,
		arch = 0, -- hissing: arched back, stiff legs
		earsBack = 0,
		eyesOpen = 1,
		mouth = 0,
		headYaw = 0,
		headPitch = 0,
		headRoll = 0,
		headDown = 0, -- eating / sniffing
		paw = 0, -- front right paw raised
		tailUp = 1, -- 1: question-mark tail up, 0: wrapped on the ground
		tailPuff = 0,
		squish = 0,
		glow = 0, -- creepy red eyes
		slit = 0, -- slit pupils
		collar = 0, -- 0 none, 1 red, 2 gold
		scale = 1, -- overall size
	}
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- the CFrame of a limb ellipsoid stretched from a to b
local function bone(a: Vector3, b: Vector3): (CFrame, number)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	if len < 0.01 then
		return CFrame.new(mid), 0.01
	end
	return CFrame.lookAt(mid, b) * CFrame.Angles(math.pi / 2, 0, 0), len
end

local HALF_PI = math.pi / 2

function Rig.pose(rig: Rig, root: CFrame, s): { [BasePart]: CFrame }
	local p = rig.p
	local out: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	local walk, phase = s.walk, s.phase
	local rootRot = root.Rotation

	-- body: lowered for a loaf, raised for a hiss, pitched up (from the hips) when sitting
	local lower = s.loaf * 0.78
	local bob = math.abs(math.sin(phase)) * 0.09 * walk
	local breathe = math.sin(s.t * 2.2) * 0.025
	local bodyY = 1.78 - lower + s.arch * 0.55 + bob + breathe
	local pivY = 0.62 - lower
	local sitAngle = s.sit * 0.47
	local bodyCF = root * CFrame.new(0, pivY, 1.5) * CFrame.Angles(sitAngle, 0, 0) * CFrame.new(0, bodyY - pivY, -1.5)
		* CFrame.Angles(0, 0, math.sin(phase) * 0.04 * walk)
	out[p.Body] = bodyCF * CFrame.new(0, s.arch * 0.25, 0)
	sizes[p.Body] = Vector3.new(2.7, 2.4 + s.arch * 0.4 + breathe * 2, 3.7)
	out[p.Chest] = bodyCF * CFrame.new(0, 0.12, -1.38)
	if p.Sweater then
		out[p.Sweater] = bodyCF * CFrame.new(0, 0.05, -0.35)
	end
	-- haunches: on the body when standing, on the ground when sitting
	for i, side in { -1, 1 } do
		local onBody = bodyCF * CFrame.new(side * 0.92, -0.28, 1.05)
		local onGround = root * CFrame.new(side * 1.0, 0.78, 0.95) * CFrame.Angles(0.35, 0, 0)
		out[p["Haunch" .. (if i == 1 then "L" else "R")]] = onBody:Lerp(onGround, s.sit)
	end

	-- head: stays level (it doesn't pitch with the body)
	local neck = (bodyCF * CFrame.new(0, 0.95, -2.0)).Position + Vector3.new(0, s.sit * 0.35 - s.headDown * 1.25, 0)
	local headPos = neck + rootRot:VectorToWorldSpace(Vector3.new(0, 0, -0.1 - s.headDown * 1.0))
	local headCF = CFrame.new(headPos) * rootRot * CFrame.Angles(0, s.headYaw, 0)
		* CFrame.Angles(s.headPitch - s.headDown * 0.75, 0, s.headRoll)
	out[p.Head] = headCF
	for i, side in { -1, 1 } do
		local tag = if i == 1 then "L" else "R"
		out[p["Cheek" .. tag]] = headCF * CFrame.new(side * 0.72, -0.4, -0.55)
		-- ears: two wedge halves make each triangle; tilted out, and back when annoyed
		local earCF = headCF * CFrame.new(side * 0.62, 0.72, 0.08)
			* CFrame.Angles(s.earsBack * 0.95, 0, -side * (0.28 + s.earsBack * 0.55))
		out[p["EarA" .. tag]] = earCF * CFrame.new(-0.24, 0.52, 0) * CFrame.Angles(0, HALF_PI, 0)
		out[p["EarB" .. tag]] = earCF * CFrame.new(0.24, 0.52, 0) * CFrame.Angles(0, -HALF_PI, 0)
		out[p["EarInA" .. tag]] = earCF * CFrame.new(-0.14, 0.4, -0.16) * CFrame.Angles(0, HALF_PI, 0)
		out[p["EarInB" .. tag]] = earCF * CFrame.new(0.14, 0.4, -0.16) * CFrame.Angles(0, -HALF_PI, 0)
		-- eyes: big round discs, slightly turned outward
		local eyeCF = headCF * CFrame.new(side * 0.5, 0.12, -0.9) * CFrame.Angles(0, -side * 0.2, 0)
			* CFrame.Angles(0, HALF_PI, 0)
		local open = math.max(0.07, s.eyesOpen)
		out[p["Eye" .. tag]] = eyeCF
		sizes[p["Eye" .. tag]] = Vector3.new(0.1, 0.8 * open, 0.74)
		local pupilW = lerp(0.38, 0.1, s.slit)
		out[p["Pupil" .. tag]] = eyeCF * CFrame.new(0.035, -0.02 * open, side * 0.03)
		sizes[p["Pupil" .. tag]] = Vector3.new(0.1, math.max(0.04, lerp(0.44, 0.6, s.slit) * open), pupilW)
		out[p["Shine" .. tag]] = eyeCF * CFrame.new(0.07, 0.16 * open, -0.12)
		sizes[p["Shine" .. tag]] = Vector3.one * (if open > 0.4 then 0.17 else 0.01)
		for k = 1, 3 do
			out[p[("Whisker%s%d"):format(tag, k)]] = headCF * CFrame.new(side * 0.85, -0.38 - (k - 2) * 0.1, -0.86)
				* CFrame.Angles(0, side * (0.18 + (k - 2) * 0.06), side * (k - 2) * 0.14) * CFrame.new(side * 0.55, 0, 0)
		end
	end
	out[p.Muzzle] = headCF * CFrame.new(0, -0.42, -0.83)
	out[p.Nose] = headCF * CFrame.new(0, -0.16, -1.05)
	out[p.Mouth] = headCF * CFrame.new(0, -0.62, -1.02)
	out[p.MouthOpen] = headCF * CFrame.new(0, -0.66, -0.99)
	sizes[p.MouthOpen] = Vector3.new(0.46, 0.38 * math.max(0.02, s.mouth), 0.22)

	-- legs: from shoulder/hip to a foot on the ground (diagonal pairs move together when walking)
	local legs = {
		FL = { body = Vector3.new(-0.75, -0.55, -1.25), foot = Vector3.new(-0.75, 0.19, -1.32), off = 0 },
		FR = { body = Vector3.new(0.75, -0.55, -1.25), foot = Vector3.new(0.75, 0.19, -1.32), off = math.pi },
		BL = { body = Vector3.new(-0.8, -0.5, 1.15), foot = Vector3.new(-0.8, 0.19, 1.2), off = math.pi },
		BR = { body = Vector3.new(0.8, -0.5, 1.15), foot = Vector3.new(0.8, 0.19, 1.2), off = 0 },
	}
	for name, L in legs do
		local shoulder = (bodyCF * CFrame.new(L.body)).Position
		local f = L.foot
		local stride = math.sin(phase + L.off) * 0.6 * walk
		local lift = math.max(0, math.cos(phase + L.off)) * 0.4 * walk
		f = Vector3.new(f.X, f.Y + lift, f.Z + stride)
		if name == "FL" or name == "FR" then
			f = f + Vector3.new(0, 0, 0.35 * s.sit)
		else
			f = f:Lerp(Vector3.new(f.X * 1.15, 0.19, 0.15), s.sit)
		end
		local foot = (root * CFrame.new(f)).Position
		-- tucked in for a loaf
		local tucked = shoulder + Vector3.new(0, -0.15, 0)
		foot = foot:Lerp(tucked, math.clamp(s.loaf * 1.1, 0, 1))
		if name == "FR" and s.paw > 0 then
			local raised = shoulder + rootRot:VectorToWorldSpace(Vector3.new(0.1, 0.55, -1.05))
			foot = foot:Lerp(raised, s.paw)
		end
		local cf, len = bone(shoulder, foot)
		out[p["Leg" .. name]] = cf
		local thick = if name == "FL" or name == "FR" then 0.62 + s.sit * 0.12 else 0.62
		sizes[p["Leg" .. name]] = Vector3.new(thick, len + 0.35, thick)
		out[p["Paw" .. name]] = CFrame.new(foot) * rootRot * CFrame.new(0, 0, -0.08)
	end

	-- tail: a question mark held up, or wrapped around on the ground; swishing
	local base = (bodyCF * CFrame.new(0, 0.5, 1.78)).Position
	local up = {}
	local pos = base
	local sway = math.sin(s.t * 1.6) * 0.45 + math.sin(s.t * 3.7) * 0.08
	for i = 1, N_TAIL do
		local f = (i - 1) / (N_TAIL - 1)
		local th = 0.95 - 1.75 * f ^ 1.25
		local yaw = sway * f
		local dir = Vector3.new(math.sin(th) * math.sin(yaw), math.cos(th), math.sin(th) * math.cos(yaw))
		up[i] = pos
		pos = pos + rootRot:VectorToWorldSpace(dir) * 0.36
	end
	local ground = {}
	local c = (root * CFrame.new(0, 0.28, 0.55)).Position
	for i = 1, N_TAIL do
		local f = (i - 1) / (N_TAIL - 1)
		local a = 0.25 + 1.95 * f + sway * 0.15 * f
		local local_ = Vector3.new(-math.sin(a) * 1.75, 0, math.cos(a) * 1.75)
		ground[i] = if i == 1 then base:Lerp(c + rootRot:VectorToWorldSpace(local_), 0.4)
			else c + rootRot:VectorToWorldSpace(local_)
	end
	local puff = 1 + s.tailPuff * 0.7
	local pts = {}
	for i = 1, N_TAIL do
		pts[i] = ground[i]:Lerp(up[i], s.tailUp)
	end
	for i = 1, N_TAIL - 1 do
		local part = p["Tail" .. i]
		local cf, len = bone(pts[i], pts[i + 1])
		out[part] = cf
		local d = rig.base[part].X * puff
		sizes[part] = Vector3.new(d, len + d * 0.9, d)
	end
	out[p.TailTip] = CFrame.new(pts[N_TAIL])
	sizes[p.TailTip] = rig.base[p.TailTip] * puff

	-- collar and bell
	local neckBase = (bodyCF * CFrame.new(0, 0.72, -1.62)).Position
	local collarCF = CFrame.lookAt(neckBase, headPos) * CFrame.Angles(0, HALF_PI, 0)
	out[p.Collar] = collarCF
	out[p.Bell] = CFrame.lookAt(neckBase, headPos) * CFrame.new(0, -1.0, -0.2)

	-- squash and stretch (when clicked): scale everything about the ground point
	if math.abs(s.squish) > 0.001 then
		local sq = s.squish
		local sx, sy = 1 + sq * 0.45, 1 - sq
		for part, cf in out do
			local l = root:ToObjectSpace(cf)
			out[part] = root * CFrame.new(l.X * sx, l.Y * sy, l.Z * sx) * l.Rotation
			local sz = sizes[part] or rig.base[part]
			sizes[part] = Vector3.new(sz.X * (1 + sq * 0.3), sz.Y * (1 - sq * 0.4), sz.Z * (1 + sq * 0.3))
		end
	end

	-- grow (Larry gets bigger as he levels up)
	local scale = s.scale or 1
	if math.abs(scale - 1) > 0.001 then
		for part, cf in out do
			local l = root:ToObjectSpace(cf)
			out[part] = root * CFrame.new(l.Position * scale) * l.Rotation
			sizes[part] = (sizes[part] or rig.base[part]) * scale
		end
	end

	-- apply sizes, colours and visibility
	for part, sz in sizes do
		if part.Size ~= sz then
			part.Size = sz
		end
	end
	for part in out do
		if not sizes[part] and part.Size ~= rig.base[part] then
			part.Size = rig.base[part]
		end
	end
	local eyeColor = rig.look.eyes:Lerp(EYE_GLOW, s.glow)
	for _, tag in { "L", "R" } do
		p["Eye" .. tag].Color = eyeColor
	end
	p.MouthOpen.Transparency = if s.mouth > 0.05 then 0 else 1
	p.Collar.Transparency = if s.collar > 0 then 0 else 1
	p.Bell.Transparency = if s.collar > 0 then 0 else 1
	p.Collar.Color = if s.collar >= 2 then GOLD else RED
	return out
end

-- move the parts (BulkMoveTo when available)
function Rig.apply(rig: Rig, out: { [BasePart]: CFrame })
	local parts, cfs = {}, {}
	for part, cf in out do
		table.insert(parts, part)
		table.insert(cfs, cf)
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

function Rig.owns(rig: Rig, part: Instance?): boolean
	return part ~= nil and part:IsDescendantOf(rig.model)
end

return Rig
