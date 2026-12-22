--!strict
-- Active ragdoll for an R15 model.
--   Ragdoll.weigh(model, stuff)             -- once per kind of body: what each part weighs, how it grips and bounces
--   local rig = Ragdoll.setup(model, stuff) -- once: builds the joints (disabled) next to the Motor6Ds
--   Ragdoll.fall(rig)                       -- motors off, joints on: the body is all physics
--   Ragdoll.pose(rig, "brace", strength, t) -- "muscles": each joint pulls toward a pose (0 = limp)
--   local blend = Ragdoll.stand(rig, cf)    -- back on its feet at cf; returns the lying pose as Motor6D
--                                              transforms, so clients can blend it into a get-up animation
-- Joints have the limits of a real body: elbows and knees are hinges that only bend one way; shoulders, hips,
-- neck, wrists and ankles are ball joints with cones (the hip and shoulder cones lean forward, the way they move).
-- Muscles are AlignOrientations between each limb and its parent with reaction torque on, so they're internal
-- forces: a dummy can brace for a fall, curl up when it hurts or crawl, but it can't lift itself by its bootstraps.
-- Rotations use the Motor6D.Transform convention in each joint's frame (part axes: +X right, +Y up, -Z forward):
-- Angles(+a, 0, 0) swings an arm or thigh forward, bends an elbow, or tips the head/torso back; knees bend with -a.

local Ragdoll = {}
Ragdoll.FLIP = false

local rad = math.rad

-- joint: kind, primary axis (in the joint frame), cone or hinge range, twist, cone lean, muscle torque
type Spec = {
	kind: string, -- "ball" | "hinge"
	axis: Vector3, -- the limb's direction from the joint
	cone: number?,
	twist: number?,
	lo: number?,
	hi: number?,
	lean: Vector3?, -- where the cone's centre leans (added to axis)
	torque: number,
}
local DOWN, UP, FWD = Vector3.new(0, -1, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, -1)
local SPECS: { [string]: Spec } = {
	Neck = { kind = "ball", axis = UP, cone = 42, twist = 60, lean = FWD * 0.15, torque = 140 },
	Waist = { kind = "ball", axis = UP, cone = 24, twist = 25, lean = FWD * 0.18, torque = 520 },
	LeftShoulder = { kind = "ball", axis = DOWN, cone = 100, twist = 70, lean = FWD * 0.45 + Vector3.new(-0.3, 0, 0), torque = 190 },
	RightShoulder = { kind = "ball", axis = DOWN, cone = 100, twist = 70, lean = FWD * 0.45 + Vector3.new(0.3, 0, 0), torque = 190 },
	LeftElbow = { kind = "hinge", axis = DOWN, lo = -3, hi = 145, torque = 95 },
	RightElbow = { kind = "hinge", axis = DOWN, lo = -3, hi = 145, torque = 95 },
	LeftWrist = { kind = "ball", axis = DOWN, cone = 45, twist = 45, torque = 22 },
	RightWrist = { kind = "ball", axis = DOWN, cone = 45, twist = 45, torque = 22 },
	LeftHip = { kind = "ball", axis = DOWN, cone = 62, twist = 32, lean = FWD * 0.55 + Vector3.new(-0.12, 0, 0), torque = 480 },
	RightHip = { kind = "ball", axis = DOWN, cone = 62, twist = 32, lean = FWD * 0.55 + Vector3.new(0.12, 0, 0), torque = 480 },
	LeftKnee = { kind = "hinge", axis = DOWN, lo = -148, hi = 3, torque = 230 },
	RightKnee = { kind = "hinge", axis = DOWN, lo = -148, hi = 3, torque = 230 },
	LeftAnkle = { kind = "ball", axis = DOWN, cone = 28, twist = 14, torque = 45 },
	RightAnkle = { kind = "ball", axis = DOWN, cone = 28, twist = 14, torque = 45 },
}
Ragdoll.SPECS = SPECS
-- the bone (R15 part) each joint moves, for limp broken limbs
local CHILD = {
	Neck = "Head", Waist = "UpperTorso", LeftShoulder = "LeftUpperArm", RightShoulder = "RightUpperArm",
	LeftElbow = "LeftLowerArm", RightElbow = "RightLowerArm", LeftWrist = "LeftHand", RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg", RightHip = "RightUpperLeg", LeftKnee = "LeftLowerLeg", RightKnee = "RightLowerLeg",
	LeftAnkle = "LeftFoot", RightAnkle = "RightFoot",
}
Ragdoll.CHILD = CHILD

export type Joint = {
	name: string,
	motor: Motor6D,
	spec: Spec,
	con: Constraint,
	musc: AlignOrientation,
	target: Attachment,
	base: CFrame, -- target attachment frame at rest (C0 * R)
	r: CFrame, -- rotation from the joint frame to the constraint axes
}
export type Rig = {
	model: Model,
	hum: Humanoid,
	hrp: BasePart,
	parts: { [string]: BasePart },
	joints: { [string]: Joint },
	root: Motor6D?,
	collide: { [BasePart]: boolean },
	ragdolled: boolean,
	limp: { [string]: boolean }, -- joints whose bone is broken: no muscle
	stiff: number, -- how strong its joints are (Characters.STUFF)
}

-- a frame whose X (primary) axis is `axis`, with Y as close to `up` as possible
local function frame(axis: Vector3, up: Vector3): CFrame
	local x = axis.Unit
	local z = x:Cross(up)
	if z.Magnitude < 1e-3 then
		z = x:Cross(Vector3.new(0, 0, 1))
	end
	z = z.Unit
	local y = z:Cross(x)
	return CFrame.fromMatrix(Vector3.zero, x, y, z)
end

local function attach(parent: BasePart, name: string, cf: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = cf
	a.Parent = parent
	return a
end

-- how a person's weight is shared out, and what a whole rubber body weighs (Roblox mass units)
local WEIGHT = 14
local SHARE = { Head = 0.075, UpperTorso = 0.27, LowerTorso = 0.15, UpperArm = 0.032, LowerArm = 0.022, Hand = 0.012,
	UpperLeg = 0.115, LowerLeg = 0.05, Foot = 0.02 }
-- what touches the world while it stands: arms and legs swing freely until it goes down
local STANDING = { Head = true, UpperTorso = true, LowerTorso = true }

-- Every character is made of parts of its own size, so each part's density is set to give it a person's share of the
-- weight: heavy trunk and thighs, light forearms and hands. That is most of what makes a fall look right.
function Ragdoll.weigh(model: Model, stuff: any)
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		p.CollisionGroup = "Dummies"
		if p.Name == "HumanoidRootPart" then
			p.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0.3, 0)
			continue
		end
		local share = SHARE[(p.Name:gsub("^Left", ""):gsub("^Right", ""))] or 0.02
		p.CustomPhysicalProperties = PhysicalProperties.new(1, stuff.friction, stuff.bounce, 1, 1)
		local density = math.clamp(WEIGHT * stuff.mass * share / math.max(p:GetMass(), 1e-3), 0.02, 60)
		-- weights of 1: a body slides and bounces by what it's made of, not by an average with the floor
		p.CustomPhysicalProperties = PhysicalProperties.new(density, stuff.friction, stuff.bounce, 1, if stuff.bounce > 0.3 then 4 else 1)
		p.CanCollide = STANDING[p.Name] == true
	end
end

function Ragdoll.setup(model: Model, stuff: any?): Rig
	local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local rig: Rig = {
		model = model,
		hum = hum,
		hrp = hrp,
		parts = {},
		joints = {},
		root = nil,
		collide = {},
		ragdolled = false,
		limp = {},
		stiff = if stuff then stuff.stiff else 1,
	}
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	hrp.Massless = true
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= hrp and p.Parent == model then
			rig.parts[p.Name] = p
			rig.collide[p] = p.CanCollide
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "RagdollJoints"
	folder.Parent = model
	for _, m in model:GetDescendants() do
		if not m:IsA("Motor6D") then
			continue
		end
		local motor = m :: Motor6D
		if motor.Name == "Root" then
			rig.root = motor
			continue
		end
		local spec = SPECS[motor.Name]
		local p0, p1 = motor.Part0, motor.Part1
		if not spec or not p0 or not p1 then
			continue
		end
		-- the constraint axes: X along the limb, Y forward (for a hinge, X is the hinge axis, Y along the limb)
		local r0, r1: CFrame
		if spec.kind == "hinge" then
			r0 = CFrame.fromMatrix(Vector3.zero, Vector3.new(1, 0, 0), spec.axis)
			r1 = r0
		else
			r1 = frame(spec.axis, FWD)
			r0 = frame(spec.axis + (spec.lean or Vector3.zero), FWD)
			if spec.axis.Y > 0 then
				r1 = frame(spec.axis, Vector3.new(0, 0, 1))
				r0 = frame(spec.axis + (spec.lean or Vector3.zero), Vector3.new(0, 0, 1))
			end
		end
		local a0 = attach(p0, motor.Name .. "RagA0", motor.C0 * r0)
		local a1 = attach(p1, motor.Name .. "RagA1", motor.C1 * r1)
		local con: Constraint
		if spec.kind == "hinge" then
			local h = Instance.new("HingeConstraint")
			h.LimitsEnabled = true
			-- FLIP: set by SelfTest if a live server finds the hinges bending the wrong way
			h.LowerAngle = if Ragdoll.FLIP then -(spec.hi :: number) else spec.lo :: number
			h.UpperAngle = if Ragdoll.FLIP then -(spec.lo :: number) else spec.hi :: number
			h.Restitution = 0
			con = h
		else
			local b = Instance.new("BallSocketConstraint")
			b.LimitsEnabled = true
			b.UpperAngle = spec.cone :: number
			b.TwistLimitsEnabled = true
			b.TwistLowerAngle = -(spec.twist :: number)
			b.TwistUpperAngle = spec.twist :: number
			b.Restitution = 0
			b.MaxFrictionTorque = 4 -- joints aren't frictionless: limbs settle instead of swinging forever
			con = b
		end
		con.Name = motor.Name
		con.Attachment0 = a0
		con.Attachment1 = a1
		con.Enabled = false
		con.Parent = folder
		-- muscle: the child's attachment (aligned with the joint frame, unleaned) follows a target on the parent
		local childA = attach(p1, motor.Name .. "MuscleA", motor.C1)
		local target = attach(p0, motor.Name .. "MuscleT", motor.C0)
		local al = Instance.new("AlignOrientation")
		al.Name = motor.Name .. "Muscle"
		al.Mode = Enum.OrientationAlignmentMode.TwoAttachment
		al.Attachment0 = childA
		al.Attachment1 = target
		al.RigidityEnabled = false
		al.ReactionTorqueEnabled = true
		al.Responsiveness = 25
		al.MaxAngularVelocity = 8
		al.MaxTorque = 0
		al.Enabled = false
		al.Parent = folder
		local nc = Instance.new("NoCollisionConstraint")
		nc.Part0, nc.Part1 = p0, p1
		nc.Parent = folder
		rig.joints[motor.Name] = {
			name = motor.Name,
			motor = motor,
			spec = spec,
			con = con,
			musc = al,
			target = target,
			base = motor.C0,
			r = r1,
		}
	end
	-- parts that touch at rest without being joined
	local function nc(a: string, b: string)
		local pa, pb = rig.parts[a], rig.parts[b]
		if pa and pb then
			local c = Instance.new("NoCollisionConstraint")
			c.Part0, c.Part1 = pa, pb
			c.Parent = folder
		end
	end
	nc("UpperTorso", "LeftUpperLeg")
	nc("UpperTorso", "RightUpperLeg")
	nc("LowerTorso", "LeftUpperArm")
	nc("LowerTorso", "RightUpperArm")
	nc("Head", "LeftUpperArm")
	nc("Head", "RightUpperArm")
	return rig
end

local function serverOwn(rig: Rig)
	for _, p in rig.parts do
		pcall(function()
			p:SetNetworkOwner(nil)
		end)
	end
	pcall(function()
		rig.hrp:SetNetworkOwner(nil)
	end)
end
Ragdoll.serverOwn = serverOwn

-- motors off, joints on
function Ragdoll.fall(rig: Rig)
	if rig.ragdolled then
		return
	end
	rig.ragdolled = true
	local hum = rig.hum
	hum.AutoRotate = false
	hum:ChangeState(Enum.HumanoidStateType.Physics)
	hum.EvaluateStateMachine = false
	-- keep the motion it had: motors going off can't add or lose momentum
	for _, j in rig.joints do
		j.con.Enabled = true
		j.motor.Enabled = false
	end
	for _, p in rig.parts do
		p.CanCollide = true
	end
	rig.hrp.CanCollide = false
	serverOwn(rig)
end

-- Muscles toward a pose: `pose` maps joint names to rotations (Transform convention); joints not in it aim at
-- rest. `strength` scales every joint's torque (0 = limp). Broken limbs (rig.limp) stay limp.
function Ragdoll.pose(rig: Rig, pose: { [string]: CFrame }?, strength: number)
	for name, j in rig.joints do
		local s = strength
		if rig.limp[name] then
			s = 0
		end
		if s <= 0 or not rig.ragdolled then
			j.musc.Enabled = false
			continue
		end
		j.musc.Enabled = true
		j.musc.MaxTorque = j.spec.torque * s * rig.stiff
		local q = pose and pose[name] or CFrame.identity
		j.target.CFrame = j.base * q
	end
end

-- Back on its feet: the root goes to `cf` (upright, at standing height), motors on, joints off.
-- Returns, for each joint, the Motor6D.Transform that would hold the body in the pose it was lying in, so a client
-- can start the get-up animation from exactly what you saw.
function Ragdoll.stand(rig: Rig, cf: CFrame): { [string]: CFrame }
	local was: { [string]: CFrame } = {}
	for name, p in rig.parts do
		was[name] = p.CFrame
	end
	local blend: { [string]: CFrame } = {}
	for name, j in rig.joints do
		local p0, p1 = j.motor.Part0, j.motor.Part1
		if p0 and p1 and was[p0.Name] and was[p1.Name] then
			blend[name] = j.motor.C0:Inverse() * was[p0.Name]:Inverse() * was[p1.Name] * j.motor.C1
		end
	end
	local root = rig.root
	if root and root.Part1 and was[root.Part1.Name] then
		blend.Root = root.C0:Inverse() * cf:Inverse() * was[root.Part1.Name] * root.C1
	end
	rig.ragdolled = false
	for _, j in rig.joints do
		j.musc.Enabled = false
		j.con.Enabled = false
	end
	rig.hrp.CFrame = cf
	for _, j in rig.joints do
		j.motor.Enabled = true
	end
	for p, c in rig.collide do
		p.CanCollide = c
	end
	rig.hrp.AssemblyLinearVelocity = Vector3.zero
	rig.hrp.AssemblyAngularVelocity = Vector3.zero
	local hum = rig.hum
	hum.EvaluateStateMachine = true
	hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	hum.AutoRotate = true
	serverOwn(rig)
	return blend
end

-- ------------------------------------------------------------------------------------------------ poses
-- Each returns joint rotations. `t` is time (for cycles), `side` picks a side where it matters.
local A = CFrame.Angles
Ragdoll.POSES = {}

-- falling while awake: arms out in front to break the fall, chin tucked, knees a little bent
function Ragdoll.POSES.brace(t: number): { [string]: CFrame }
	return {
		LeftShoulder = A(rad(75), 0, rad(-18)),
		RightShoulder = A(rad(75), 0, rad(18)),
		LeftElbow = A(rad(25), 0, 0),
		RightElbow = A(rad(25), 0, 0),
		Neck = A(rad(-25), 0, 0),
		Waist = A(rad(-15), 0, 0),
		LeftHip = A(rad(25), 0, 0),
		RightHip = A(rad(25), 0, 0),
		LeftKnee = A(rad(-35), 0, 0),
		RightKnee = A(rad(-35), 0, 0),
	}
end

-- lying hurt: curled up, holding itself, rocking a little
function Ragdoll.POSES.curl(t: number): { [string]: CFrame }
	local w = math.sin(t * 1.7) * rad(12)
	local w2 = math.sin(t * 1.1 + 1.3) * rad(9)
	return {
		LeftShoulder = A(rad(55) + w2, 0, rad(10)),
		RightShoulder = A(rad(55) - w2, 0, rad(-10)),
		LeftElbow = A(rad(110), 0, 0),
		RightElbow = A(rad(110), 0, 0),
		Neck = A(rad(-30) + w * 0.5, 0, 0),
		Waist = A(rad(-28), 0, 0),
		LeftHip = A(rad(65) + w, 0, 0),
		RightHip = A(rad(60) - w, 0, 0),
		LeftKnee = A(rad(-95), 0, 0),
		RightKnee = A(rad(-90), 0, 0),
	}
end

-- dragging itself along on its front: the arms take turns to reach and pull, the legs trail
function Ragdoll.POSES.crawl(t: number): { [string]: CFrame }
	local ph = t * 2.6
	local l = (math.sin(ph) + 1) * 0.5 -- 1 = reaching
	local r = (math.sin(ph + math.pi) + 1) * 0.5
	return {
		LeftShoulder = A(rad(40 + 110 * l), 0, rad(-12)),
		RightShoulder = A(rad(40 + 110 * r), 0, rad(12)),
		LeftElbow = A(rad(95 - 75 * l), 0, 0),
		RightElbow = A(rad(95 - 75 * r), 0, 0),
		Neck = A(rad(30), 0, 0),
		Waist = A(rad(6), 0, 0),
		LeftHip = A(rad(5), 0, 0),
		RightHip = A(rad(5), 0, 0),
		LeftKnee = A(rad(-15), 0, 0),
		RightKnee = A(rad(-15), 0, 0),
	}
end

-- one good arm: it reaches and pulls; the broken one hangs (limp anyway), the legs trail
function Ragdoll.POSES.crawlOne(t: number, side: string): { [string]: CFrame }
	local ph = t * 2.2
	local l = (math.sin(ph) + 1) * 0.5
	local out = if side == "Left" then -1 else 1
	local p = {
		Neck = A(rad(35), rad(8) * out, 0),
		Waist = A(rad(8), rad(10) * out * math.sin(ph), 0),
		LeftHip = A(rad(4), 0, 0),
		RightHip = A(rad(4), 0, 0),
		LeftKnee = A(rad(-12), 0, 0),
		RightKnee = A(rad(-12), 0, 0),
	}
	p[side .. "Shoulder"] = A(rad(45 + 115 * l), 0, rad(14) * out)
	p[side .. "Elbow"] = A(rad(100 - 80 * l), 0, 0)
	return p
end

-- out of breath: lies on its front, head down on its arms, the back rising and falling
function Ragdoll.POSES.crawlRest(t: number): { [string]: CFrame }
	local b = math.sin(t * 3.4) * rad(4)
	return {
		LeftShoulder = A(rad(145), 0, rad(-20)),
		RightShoulder = A(rad(145), 0, rad(20)),
		LeftElbow = A(rad(110), 0, 0),
		RightElbow = A(rad(110), 0, 0),
		Neck = A(rad(-5) + b, rad(25), 0),
		Waist = A(rad(4) + b, 0, 0),
		LeftHip = A(rad(3), 0, 0),
		RightHip = A(rad(3), 0, 0),
		LeftKnee = A(rad(-10), 0, 0),
		RightKnee = A(rad(-18), 0, 0),
	}
end

-- reaching out to someone: head up, one arm stretched toward them, the other pushing the chest off the floor
function Ragdoll.POSES.plead(t: number, side: string): { [string]: CFrame }
	local other = if side == "Left" then "Right" else "Left"
	local out = if side == "Left" then -1 else 1
	local shake = math.sin(t * 9) * rad(4)
	local p = {
		Neck = A(rad(55), 0, 0),
		Waist = A(rad(22), 0, 0),
		LeftHip = A(rad(3), 0, 0),
		RightHip = A(rad(3), 0, 0),
		LeftKnee = A(rad(-15), 0, 0),
		RightKnee = A(rad(-15), 0, 0),
	}
	p[side .. "Shoulder"] = A(rad(150) + shake, 0, rad(6) * out)
	p[side .. "Elbow"] = A(rad(12), 0, 0)
	p[side .. "Wrist"] = A(rad(-25), 0, 0)
	p[other .. "Shoulder"] = A(rad(70), 0, rad(-10) * out)
	p[other .. "Elbow"] = A(rad(70), 0, 0)
	return p
end

-- on its back and it can't roll over: pushes with its elbows and heels, dragging itself head first
function Ragdoll.POSES.scoot(t: number): { [string]: CFrame }
	local ph = t * 2.4
	local k = (math.sin(ph) + 1) * 0.5
	return {
		LeftShoulder = A(rad(-35 - 30 * k), 0, rad(-25)),
		RightShoulder = A(rad(-35 - 30 * k), 0, rad(25)),
		LeftElbow = A(rad(95 - 40 * k), 0, 0),
		RightElbow = A(rad(95 - 40 * k), 0, 0),
		Neck = A(rad(-35), 0, 0),
		Waist = A(rad(-18), 0, 0),
		LeftHip = A(rad(20 + 25 * (1 - k)), 0, 0),
		RightHip = A(rad(20 + 25 * (1 - k)), 0, 0),
		LeftKnee = A(rad(-40 - 40 * (1 - k)), 0, 0),
		RightKnee = A(rad(-40 - 40 * (1 - k)), 0, 0),
	}
end

-- rolling over onto its front: one arm across the body, the knees pulled the same way
function Ragdoll.POSES.roll(t: number, side: string): { [string]: CFrame }
	local out = if side == "Left" then -1 else 1
	local other = if side == "Left" then "Right" else "Left"
	local p = {
		Neck = A(rad(-20), rad(30) * out, 0),
		Waist = A(rad(-20), rad(20) * out, 0),
		LeftHip = A(rad(55), 0, rad(15) * out),
		RightHip = A(rad(55), 0, rad(15) * out),
		LeftKnee = A(rad(-80), 0, 0),
		RightKnee = A(rad(-80), 0, 0),
	}
	-- the arm on the far side reaches over the chest; the near one tucks in
	p[other .. "Shoulder"] = A(rad(95), 0, rad(70) * out)
	p[other .. "Elbow"] = A(rad(30), 0, 0)
	p[side .. "Shoulder"] = A(rad(20), 0, rad(-20) * out)
	p[side .. "Elbow"] = A(rad(60), 0, 0)
	return p
end

-- held up by one limb (the Grabber): flails
function Ragdoll.POSES.flail(t: number): { [string]: CFrame }
	local a, b, c = math.sin(t * 7.1), math.sin(t * 6.3 + 1), math.sin(t * 5.2 + 2)
	return {
		LeftShoulder = A(rad(60 + 50 * a), 0, rad(-40 - 20 * b)),
		RightShoulder = A(rad(60 + 50 * b), 0, rad(40 + 20 * a)),
		LeftElbow = A(rad(40 + 30 * c), 0, 0),
		RightElbow = A(rad(40 - 30 * c), 0, 0),
		LeftHip = A(rad(30 + 35 * b), 0, 0),
		RightHip = A(rad(30 - 35 * a), 0, 0),
		LeftKnee = A(rad(-50 - 30 * a), 0, 0),
		RightKnee = A(rad(-50 + 30 * c), 0, 0),
		Neck = A(rad(-10 * c), 0, 0),
	}
end

return Ragdoll
