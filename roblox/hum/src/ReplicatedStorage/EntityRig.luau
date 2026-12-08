-- The three entities' bodies, built from parts, with procedural animation (walk, run, attack, idle and each one's
-- own moves). Used on every client for bot-run entities, and welded onto a player's character when a player
-- becomes one (the server builds that copy; each client animates it locally).
--   rig = EntityRig.build("Pose" | "Listener" | "Pacer", forPlayer)
--   foot = EntityRig.step(rig, dt, state)   -- state: speed, sprint, frozen, exhausted, hush, lunge, attack, click
-- Joint frames are aligned with the model (x right, y up, front is -z):
--   +X swings a hanging limb forward (and tips an upright one back), +Z swings a hanging limb to the right,
--   +Y turns to the left.

local EntityRig = {}

type Spec = {
	legLen: number, thigh: number, pelvis: number, chest: number, neck: number, chestW: number, chestD: number,
	shoulderW: number, hipW: number, arm: number, upper: number, limb: number, head: Vector3,
	skin: Color3, body: Color3, legs: Color3, shins: Color3, joint: Color3, feet: Color3,
	material: Enum.Material, reflect: number, stride: number,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local SPECS: { [string]: Spec } = {
	-- a faceless display mannequin
	Pose = {
		legLen = 3.7, thigh = 0.5, pelvis = 0.75, chest = 2.0, neck = 0.35, chestW = 1.45, chestD = 0.75,
		shoulderW = 1.75, hipW = 0.9, arm = 3.15, upper = 0.48, limb = 0.48, head = Vector3.new(0.95, 1.25, 1.0),
		skin = rgb(228, 216, 198), body = rgb(228, 216, 198), legs = rgb(228, 216, 198), shins = rgb(228, 216, 198),
		joint = rgb(196, 184, 166), feet = rgb(228, 216, 198), material = Enum.Material.SmoothPlastic,
		reflect = 0.1, stride = 10,
	},
	-- tall, thin, blind, all ears
	Listener = {
		legLen = 4.0, thigh = 0.5, pelvis = 0.7, chest = 2.4, neck = 0.75, chestW = 1.25, chestD = 0.7,
		shoulderW = 1.6, hipW = 0.8, arm = 4.7, upper = 0.47, limb = 0.38, head = Vector3.new(1.0, 1.35, 1.1),
		skin = rgb(170, 160, 136), body = rgb(160, 150, 126), legs = rgb(160, 150, 126), shins = rgb(150, 140, 118),
		joint = rgb(140, 130, 108), feet = rgb(120, 110, 92), material = Enum.Material.SmoothPlastic,
		reflect = 0.14, stride = 9,
	},
	-- a marathon runner that never stopped
	Pacer = {
		legLen = 4.3, thigh = 0.48, pelvis = 0.6, chest = 2.0, neck = 0.4, chestW = 1.35, chestD = 0.75,
		shoulderW = 1.65, hipW = 0.85, arm = 3.4, upper = 0.48, limb = 0.44, head = Vector3.new(0.85, 1.2, 0.95),
		skin = rgb(132, 120, 102), body = rgb(158, 150, 92), legs = rgb(150, 142, 88), shins = rgb(132, 120, 102),
		joint = rgb(120, 108, 92), feet = rgb(196, 190, 172), material = Enum.Material.SmoothPlastic,
		reflect = 0.02, stride = 12,
	},
}
EntityRig.SPECS = SPECS

export type Rig = {
	kind: string, model: Model, root: BasePart, joints: { [string]: Motor6D }, base: { [string]: CFrame },
	cur: { [string]: CFrame }, spec: Spec, phase: number, t: number, speed: number, freezeCount: number,
	wasFrozen: boolean, held: { [string]: CFrame }?, lastStep: number, cock: number, cockT: number,
	head: BasePart, light: Light?,
}

local UP_TO_X = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis (x) along the limb (y)

local function newPart(model: Model, name: string, size: Vector3, color: Color3, spec: Spec, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = spec.material
	p.Reflectance = spec.reflect
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = model
	return p
end

type Limb = { part: BasePart, toPart: CFrame }

-- a part hung from a joint: pivot (in the parent's joint frame), its centre offset from the pivot, its shape
local function limb(rig: any, parent: Limb, jointName: string, pivot: Vector3, part: BasePart, offset: Vector3,
	rot: CFrame?): Limb
	local toPart = CFrame.new(offset) * (rot or CFrame.identity)
	local m = Instance.new("Motor6D")
	m.Name = jointName
	m.Part0 = parent.part
	m.Part1 = part
	m.C0 = parent.toPart:Inverse() * CFrame.new(pivot)
	m.C1 = toPart:Inverse()
	m.Parent = parent.part
	rig.joints[jointName] = m
	rig.base[jointName] = m.C0
	rig.cur[jointName] = CFrame.identity
	part.CFrame = parent.part.CFrame * m.C0 * m.C1:Inverse()
	return { part = part, toPart = toPart }
end

-- a decoration welded to a limb at a point of its joint frame
local function deco(l: Limb, p: BasePart, at: CFrame)
	local w = Instance.new("Weld")
	w.Part0 = l.part
	w.Part1 = p
	w.C0 = l.toPart:Inverse() * at
	w.Parent = p
	p.CFrame = l.part.CFrame * w.C0
end

function EntityRig.build(kind: string, forPlayer: boolean?): Rig
	local s = SPECS[kind]
	local model = Instance.new("Model")
	model.Name = "EntityBody"
	model:SetAttribute("Kind", kind)
	local rig: any = {
		kind = kind, model = model, joints = {}, base = {}, cur = {}, spec = s, phase = 0, t = math.random() * 10,
		speed = 0, freezeCount = 0, wasFrozen = false, held = nil, lastStep = 0, cock = 0, cockT = 0,
	}
	local root = newPart(model, "Root", Vector3.new(1, 0.2, 1), s.skin, s)
	root.Transparency = 1
	root.Anchored = not forPlayer
	root.Massless = forPlayer == true
	root.CFrame = CFrame.new()
	model.PrimaryPart = root
	rig.root = root
	local R: Limb = { part = root, toPart = CFrame.identity }
	local L = s.limb
	local thighLen = s.legLen * s.thigh
	local shinLen = s.legLen - thighLen
	local hipY = s.legLen

	-- body
	local pelvisPart = newPart(model, "Pelvis", Vector3.new(s.chestW * 0.95, s.pelvis, s.chestD * 0.95), s.body, s)
	local pelvis = limb(rig, R, "Waist", Vector3.new(0, hipY, 0), pelvisPart, Vector3.new(0, s.pelvis * 0.5, 0))
	local chestPart = newPart(model, "Chest", Vector3.new(s.chestW, s.chest, s.chestD), s.body, s)
	local chest = limb(rig, pelvis, "Spine", Vector3.new(0, s.pelvis, 0), chestPart, Vector3.new(0, s.chest * 0.5, 0))
	local neckLen = s.neck
	local headPart: BasePart
	if kind == "Pose" then
		headPart = newPart(model, "Head", s.head, s.skin, s) -- an egg: a sphere mesh stretched to the block
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Scale = Vector3.new(1, 1, 1)
		m.Parent = headPart
	else
		headPart = newPart(model, "Head", s.head, s.skin, s)
	end
	local head = limb(rig, chest, "Neck", Vector3.new(0, s.chest, 0), headPart,
		Vector3.new(0, neckLen + s.head.Y * 0.5, if kind == "Listener" then -0.15 else 0))
	local neckPart = newPart(model, "NeckPart", Vector3.new(neckLen + 0.2, L * 0.8, L * 0.8), s.skin, s,
		Enum.PartType.Cylinder)
	deco(head, neckPart, CFrame.new(0, (neckLen + 0.2) * 0.5 - 0.1, 0) * UP_TO_X)
	rig.head = headPart

	-- arms
	local upperLen = s.arm * s.upper
	local foreLen = s.arm - upperLen
	for _, side in { "L", "R" } do
		local sx = (if side == "L" then -1 else 1) * s.shoulderW * 0.5
		local up = newPart(model, side .. "UpperArm", Vector3.new(upperLen, L, L), s.body, s, Enum.PartType.Cylinder)
		local upper = limb(rig, chest, side .. "Shoulder", Vector3.new(sx, s.chest - 0.2, 0), up,
			Vector3.new(0, -upperLen * 0.5, 0), UP_TO_X)
		local fp = newPart(model, side .. "Forearm", Vector3.new(foreLen, L * 0.9, L * 0.9), s.skin, s,
			Enum.PartType.Cylinder)
		local fore = limb(rig, upper, side .. "Elbow", Vector3.new(0, -upperLen, 0), fp, Vector3.new(0, -foreLen * 0.5, 0),
			UP_TO_X)
		-- shoulder and elbow balls
		deco(upper, newPart(model, "Ball", Vector3.one * L * 1.25, s.joint, s, Enum.PartType.Ball), CFrame.new())
		deco(fore, newPart(model, "Ball", Vector3.one * L * 1.1, s.joint, s, Enum.PartType.Ball), CFrame.new())
		-- hands
		if kind == "Listener" then
			for f = -1, 1 do
				local finger = newPart(model, "Finger", Vector3.new(0.9, 0.12, 0.12), s.skin, s, Enum.PartType.Cylinder)
				deco(fore, finger, CFrame.new(f * 0.12, -foreLen - 0.4, 0) * CFrame.Angles(f * 0.15, 0, 0) * UP_TO_X)
			end
		else
			local hand = newPart(model, "Hand", Vector3.new(0.22, 0.7, 0.45), s.skin, s)
			deco(fore, hand, CFrame.new(0, -foreLen - 0.3, 0))
		end
		if kind == "Pose" and side == "R" then -- a price tag on a string
			local tag = newPart(model, "PriceTag", Vector3.new(0.35, 0.5, 0.03), rgb(250, 248, 240), s)
			tag.Reflectance = 0
			deco(fore, tag, CFrame.new(0.3, -foreLen + 0.1, 0) * CFrame.Angles(0, 0.4, 0.3))
		end
	end

	-- legs
	for _, side in { "L", "R" } do
		local sx = (if side == "L" then -1 else 1) * s.hipW * 0.5
		local tp = newPart(model, side .. "Thigh", Vector3.new(thighLen, L * 1.15, L * 1.15), s.legs, s,
			Enum.PartType.Cylinder)
		local thigh = limb(rig, pelvis, side .. "Hip", Vector3.new(sx, 0, 0), tp, Vector3.new(0, -thighLen * 0.5, 0),
			UP_TO_X)
		local sp = newPart(model, side .. "Shin", Vector3.new(shinLen, L, L), s.shins, s, Enum.PartType.Cylinder)
		local shin = limb(rig, thigh, side .. "Knee", Vector3.new(0, -thighLen, 0), sp, Vector3.new(0, -shinLen * 0.5, 0),
			UP_TO_X)
		deco(shin, newPart(model, "Ball", Vector3.one * L * 1.15, s.joint, s, Enum.PartType.Ball), CFrame.new())
		local foot = newPart(model, "Foot", Vector3.new(L * 1.1, 0.25, 1.0), s.feet, s)
		deco(shin, foot, CFrame.new(0, -shinLen + 0.12, -0.25))
	end

	-- faces and details
	if kind == "Listener" then
		for _, sx in { -1, 1 } do -- two big ear dishes
			local ear = newPart(model, "Ear", Vector3.new(0.18, 1.5, 1.5), s.skin, s, Enum.PartType.Cylinder)
			deco(head, ear, CFrame.new(sx * 0.62, 0.1, 0) * CFrame.Angles(0, sx * -0.5, 0))
			local inner = newPart(model, "EarHole", Vector3.new(0.05, 0.9, 0.9), rgb(70, 40, 40), s, Enum.PartType.Cylinder)
			deco(head, inner, CFrame.new(sx * 0.73, 0.1, -0.06) * CFrame.Angles(0, sx * -0.5, 0))
		end
		local mouth = newPart(model, "Mouth", Vector3.new(0.12, 0.85, 0.05), rgb(30, 14, 14), s)
		deco(head, mouth, CFrame.new(0, -0.2, -0.56))
		for k = 0, 3 do -- ribs
			local rib = newPart(model, "Rib", Vector3.new(s.chestW * 0.8, 0.07, 0.05), s.joint, s)
			deco(chest, rib, CFrame.new(0, s.chest * 0.35 + k * 0.32, -s.chestD * 0.5 - 0.01))
		end
	elseif kind == "Pacer" then
		for _, sx in { -0.2, 0.2 } do
			local eye = newPart(model, "Eye", Vector3.new(0.2, 0.15, 0.05), rgb(14, 10, 8), s)
			deco(head, eye, CFrame.new(sx, 0.25, -0.48))
		end
		local mouth = newPart(model, "Mouth", Vector3.new(0.35, 0.55, 0.05), rgb(20, 8, 8), s)
		deco(head, mouth, CFrame.new(0, -0.25, -0.48))
		local bib = newPart(model, "Bib", Vector3.new(0.9, 0.7, 0.03), rgb(236, 232, 218), s)
		bib.Reflectance = 0
		deco(chest, bib, CFrame.new(0, s.chest * 0.55, -s.chestD * 0.5 - 0.02))
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Front
		sg.CanvasSize = Vector2.new(90, 70)
		sg.LightInfluence = 1
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = rgb(30, 30, 30)
		t.Text = "07"
		t.Parent = sg
		sg.Parent = bib
		local stripe = newPart(model, "Stripe", Vector3.new(s.chestW + 0.02, 0.2, s.chestD + 0.02), rgb(196, 60, 40), s)
		deco(chest, stripe, CFrame.new(0, s.chest * 0.25, 0))
	end
	return rig :: Rig
end

-- a rig table for an entity body someone else built (the server's copy on a player's character)
function EntityRig.attach(model: Model): Rig?
	local kind = model:GetAttribute("Kind")
	local root = model:FindFirstChild("Root")
	local head = model:FindFirstChild("Head")
	if type(kind) ~= "string" or not SPECS[kind] or not root or not root:IsA("BasePart") or not head then
		return nil
	end
	local rig: any = {
		kind = kind, model = model, root = root, head = head, joints = {}, base = {}, cur = {}, spec = SPECS[kind],
		phase = 0, t = math.random() * 10, speed = 0, freezeCount = 0, wasFrozen = false, held = nil, lastStep = 0,
		cock = 0, cockT = 0,
	}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			rig.joints[d.Name] = d
			rig.base[d.Name] = d.C0
			rig.cur[d.Name] = CFrame.identity
		end
	end
	return rig
end

-------------------------------------------------------------------------------- animation

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

-- frozen display poses for the Pose (a different one every time you look back)
local POSES: { { [string]: CFrame } } = {
	{ RShoulder = A(1.5, 0, 0.1), RElbow = A(0.1, 0, 0), LShoulder = A(0.2, 0, -0.1), Neck = A(0, 0, 0.35) },
	{ LShoulder = A(2.3, 0, 0.3), RShoulder = A(2.3, 0, -0.3), LElbow = A(2.1, 0, 0), RElbow = A(2.1, 0, 0),
		Neck = A(-0.35, 0, 0) },
	{ RShoulder = A(1.6, -0.3, 0), LShoulder = A(-0.1, 0, -0.15), Spine = A(0, -0.25, 0), Neck = A(0.1, 0.3, -0.2) },
	{ LShoulder = A(0, 0, -0.5), LElbow = A(1.8, 0, 0), RShoulder = A(0.3, 0, 0.1), Spine = A(0, 0, 0.12),
		Neck = A(0, 0.55, 0) },
	{ Spine = A(-0.35, 0, 0), LShoulder = A(1.0, 0, 0), RShoulder = A(1.0, 0, 0), Neck = A(0.25, -0.4, 0) },
	{ Waist = CFrame.new(0, -1.3, 0), LHip = A(1.4, 0, 0), RHip = A(1.2, 0, 0.1), LKnee = A(-2.3, 0, 0),
		RKnee = A(-2.1, 0, 0), Spine = A(-0.45, 0, 0), LShoulder = A(0.7, 0, 0), RShoulder = A(0.5, 0, 0),
		Neck = A(0.5, 0, 0) },
	{ Spine = A(0, 0, 0.25), Neck = A(0, 0, 0.75), LShoulder = A(0, 0, -0.25), RShoulder = A(0, 0, 0.25) },
	{ LHip = A(0.6, 0, 0), RHip = A(-0.5, 0, 0), RKnee = A(-0.4, 0, 0), RShoulder = A(0.6, 0, 0),
		LShoulder = A(-0.5, 0, 0), Neck = A(0, -0.5, 0) },
}
EntityRig.POSES = #POSES

local NAMES = { "Waist", "Spine", "Neck", "LShoulder", "RShoulder", "LElbow", "RElbow", "LHip", "RHip", "LKnee", "RKnee" }

type State = {
	speed: number?, sprint: boolean?, frozen: boolean?, exhausted: boolean?, hush: boolean?, lunge: boolean?,
	attack: number?, click: number?, headYaw: number?,
}

local function smooth(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

-- returns true when a foot lands this frame (for footstep sounds)
function EntityRig.step(rig: Rig, dt: number, st: State): boolean
	local s = rig.spec
	rig.t += dt
	local t = rig.t
	local speed = st.speed or 0
	rig.speed += (speed - rig.speed) * smooth(10, dt)
	local v = rig.speed
	local moving = math.clamp(v / 3, 0, 1)
	local before = rig.phase
	local stride = s.stride * (if st.sprint then 1.35 else 1)
	rig.phase += 2 * math.pi * v / stride * dt
	local ph = rig.phase
	local T: { [string]: CFrame } = {}
	local rate = 12
	local kind = rig.kind
	local attack = math.clamp(1 - (st.attack or 99) / 0.7, 0, 1) -- 1 right after a catch
	local breathe = math.sin(t * 1.4)

	if kind == "Pose" then
		if st.frozen then
			if not rig.wasFrozen then
				rig.freezeCount += 1
				rig.held = POSES[(rig.freezeCount - 1) % #POSES + 1]
			end
			for k, cf in rig.held :: { [string]: CFrame } do
				T[k] = cf
			end
			rate = 60 -- it was already like that when you looked
		else
			-- a stiff, jerky walk: the stride snaps between quarter-steps
			local q = math.floor(ph / (math.pi / 2)) * (math.pi / 2)
			local f = (ph - q) / (math.pi / 2)
			local jerk = q + (math.pi / 2) * (f ^ 6)
			local sw = math.sin(jerk) * 0.75 * moving
			T.LHip = A(sw, 0, 0)
			T.RHip = A(-sw, 0, 0)
			T.LKnee = A(-0.25 * math.max(0, math.cos(jerk)) * moving, 0, 0)
			T.RKnee = A(-0.25 * math.max(0, -math.cos(jerk)) * moving, 0, 0)
			T.LShoulder = A(-sw * 0.25, 0, -0.08)
			T.RShoulder = A(sw * 0.25, 0, 0.08)
			T.Neck = A(0, 0, math.sin(t * 13) * 0.04 * moving) -- a tremor
			rate = 30
		end
		rig.wasFrozen = st.frozen == true
	elseif kind == "Listener" then
		local hush = if st.hush then 1 else 0
		-- hunched, head craned forward, long arms dangling
		local sw = math.sin(ph)
		local legAmp = (0.55 + 0.25 * hush) * moving
		T.Waist = CFrame.new(0, -0.45 - 0.9 * hush, 0) * A(0, math.sin(ph) * 0.08 * moving, 0)
		T.Spine = A(-0.55 - 0.25 * hush + breathe * 0.03, 0, math.sin(ph) * 0.06 * moving)
		T.LHip = A(0.35 + 0.5 * hush + sw * legAmp, 0, 0)
		T.RHip = A(0.35 + 0.5 * hush - sw * legAmp, 0, 0)
		T.LKnee = A(-0.4 - 0.7 * hush - 0.9 * math.max(0, math.cos(ph)) * moving, 0, 0)
		T.RKnee = A(-0.4 - 0.7 * hush - 0.9 * math.max(0, -math.cos(ph)) * moving, 0, 0)
		local lag = math.sin(ph - 0.9) * 0.35 * moving
		T.LShoulder = A(0.45 + 0.3 * hush - lag, 0, -0.1 + math.sin(t * 0.8) * 0.05)
		T.RShoulder = A(0.45 + 0.3 * hush + lag, 0, 0.1 - math.sin(t * 0.9) * 0.05)
		T.LElbow = A(0.25 + 0.3 * hush, 0, 0)
		T.RElbow = A(0.25 + 0.3 * hush, 0, 0)
		-- listening: the head cocks to one side, holds, cocks the other
		if t > rig.cockT then
			rig.cockT = t + 1.2 + math.random() * 2.2
			rig.cock = (math.random() * 2 - 1) * 0.6
		end
		local click = math.clamp(1 - (st.click or 99) / 0.35, 0, 1)
		T.Neck = A(0.45 + 0.35 * click, rig.cock * 0.6, rig.cock)
		if st.lunge then
			T.Spine = A(-0.95, 0, 0)
			T.LShoulder = A(1.7, 0, -0.15)
			T.RShoulder = A(1.7, 0, 0.15)
			T.LElbow = A(0.1, 0, 0)
			T.RElbow = A(0.1, 0, 0)
			T.Neck = A(0.9, 0, 0)
		end
		rate = if st.lunge then 20 else 8
	elseif kind == "Pacer" then
		if st.exhausted then
			-- bent double, hands on knees, heaving
			local heave = math.sin(t * 7) * 0.09
			T.Waist = CFrame.new(0, -0.5, 0)
			T.Spine = A(-0.95 + heave, 0, 0)
			T.LHip = A(0.55, 0, -0.05)
			T.RHip = A(0.55, 0, 0.05)
			T.LKnee = A(-0.55, 0, 0)
			T.RKnee = A(-0.55, 0, 0)
			T.LShoulder = A(0.75, 0, 0.1)
			T.RShoulder = A(0.75, 0, -0.1)
			T.LElbow = A(0.35, 0, 0)
			T.RElbow = A(0.35, 0, 0)
			T.Neck = A(0.6 + heave * 3, 0, 0)
			rate = 7
		else
			local run = math.clamp((v - 14) / 12, 0, 1)
			local sw = math.sin(ph)
			local legAmp = (0.55 + 0.6 * run) * moving
			local knee = 0.3 + 1.6 * run
			T.Waist = CFrame.new(0, -math.abs(math.cos(ph)) * 0.25 * moving * (1 + run), 0)
			T.Spine = A(-0.12 - 0.5 * run + breathe * 0.02, math.sin(ph) * 0.1 * moving, 0)
			T.LHip = A(sw * legAmp + 0.35 * run, 0, 0)
			T.RHip = A(-sw * legAmp + 0.35 * run, 0, 0)
			T.LKnee = A(-0.1 - knee * math.max(0, -math.cos(ph)) * moving, 0, 0)
			T.RKnee = A(-0.1 - knee * math.max(0, math.cos(ph)) * moving, 0, 0)
			local armAmp = (0.45 + 0.8 * run) * moving
			T.LShoulder = A(-sw * armAmp, 0, -0.08)
			T.RShoulder = A(sw * armAmp, 0, 0.08)
			T.LElbow = A(0.25 + 1.3 * run, 0, 0)
			T.RElbow = A(0.25 + 1.3 * run, 0, 0)
			T.Neck = A(0.15 + 0.45 * run + math.sin(ph * 2) * 0.12 * moving, 0, math.sin(ph) * 0.08 * moving)
			rate = 14
		end
	end
	-- a catch: arms snap forward
	if attack > 0 and not st.frozen then
		local a = attack
		T.LShoulder = (T.LShoulder or CFrame.identity):Lerp(A(1.75, 0, 0.15), a)
		T.RShoulder = (T.RShoulder or CFrame.identity):Lerp(A(1.75, 0, -0.15), a)
		T.LElbow = (T.LElbow or CFrame.identity):Lerp(A(0.1, 0, 0), a)
		T.RElbow = (T.RElbow or CFrame.identity):Lerp(A(0.1, 0, 0), a)
		rate = math.max(rate, 25)
	end
	if st.headYaw and not st.frozen then
		T.Neck = (T.Neck or CFrame.identity) * A(0, math.clamp(st.headYaw, -0.9, 0.9), 0)
	end

	local alpha = smooth(rate, dt)
	for _, name in NAMES do
		local m = rig.joints[name]
		if m then
			local target = T[name] or CFrame.identity
			local cur = rig.cur[name]:Lerp(target, alpha)
			rig.cur[name] = cur
			m.C0 = rig.base[name] * cur
		end
	end

	-- a foot lands twice per stride
	local landed = moving > 0.4 and math.floor(ph / math.pi) ~= math.floor(before / math.pi) and not st.frozen
	if landed then
		rig.lastStep = t
	end
	return landed
end

return EntityRig
