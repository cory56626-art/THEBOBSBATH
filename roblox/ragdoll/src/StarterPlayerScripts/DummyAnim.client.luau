--!strict
-- How standing dummies move, made in code on each client (no animation assets). Walking, running and limping come
-- from measured human gait (Gait): real knee and ankle curves, the pelvis turning and dipping, arms against legs,
-- feet that stay planted. Standing about, the weight shifts and the chest breathes. A broken arm dangles and swings,
-- hands go up when scared, fists when angry; hits make it flinch, stagger and clutch the spot.
-- Getting up starts from the exact pose the body was lying in (the server sends it), then face down: push up, hands
-- and knees, kneel on the good leg, rise; face up: sit up, tuck, crouch, rise. Hurt dummies take longer.
-- When a dummy is down it's a physical ragdoll (the server runs that); nothing here touches it then.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local FxRemote = RS:WaitForChild("Net"):WaitForChild("Fx") :: RemoteEvent
local Gait = require(RS:WaitForChild("Gait"))
local Sfx = require(RS:WaitForChild("Sfx"))
local STEPS = { "Step1", "Step2", "Step3", "Step4" }
local folder = workspace:WaitForChild("Dummies")

local A = CFrame.Angles
local JOINTS = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
	LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	RightAnkle = "RightFoot",
}

type Rig = {
	model: Model,
	hrp: BasePart,
	motors: { [string]: Motor6D },
	phase: number,
	speed: number,
	seed: number,
	look: number,
	lookGoal: number,
	lookAt: number,
	getup: Getup?,
	gait: any,
	near: boolean?,
	stagger: { t0: number, dir: Vector3 }?,
	flinch: { t0: number, part: string }?,
	clutch: { t0: number, part: string, dur: number }?,
	wasStanding: boolean,
}

local rigs: { [Model]: Rig } = {}

local function track(m: Instance)
	if not m:IsA("Model") or rigs[m] then
		return
	end
	local hrp = m:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp then
		return
	end
	local motors: { [string]: Motor6D } = {}
	for joint, partName in JOINTS do
		local part = m:WaitForChild(partName, 5)
		local mo = part and part:WaitForChild(joint, 5)
		if mo and mo:IsA("Motor6D") then
			motors[joint] = mo
		end
	end
	rigs[m] = {
		model = m,
		hrp = hrp,
		motors = motors,
		phase = math.random() * 6,
		speed = 0,
		seed = math.random() * 100,
		look = 0,
		lookGoal = 0,
		lookAt = 0,
		getup = nil,
		gait = Gait.state(math.random() * 100),
		stagger = nil,
		flinch = nil,
		wasStanding = false,
	}
end

folder.ChildAdded:Connect(function(m)
	task.spawn(track, m)
end)
folder.ChildRemoved:Connect(function(m)
	rigs[m :: Model] = nil
end)
for _, m in folder:GetChildren() do
	task.spawn(track, m)
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-------------------------------------------------------------------------------- get-up keyframes
-- Joint rotations (and the Root's offset, which lowers and tips the whole body under the standing root), at points
-- through the get-up (0 = the pose it was lying in, 1 = standing). Face down: push up, onto hands and knees, kneel on
-- one knee (the good leg in front), rise. Face up: sit up, tuck the feet under and lean over them, crouch, rise.
-- Hurt dummies take longer (the server says how long).
type Keys = { { t: number, pose: { [string]: CFrame } } }
local function mirrorKneel(front: string): { [string]: CFrame }
	local back = if front == "Left" then "Right" else "Left"
	local inward = if front == "Left" then -1 else 1
	return {
		Root = CFrame.new(0, -1.05, 0.15) * A(-0.3, 0, 0),
		Waist = A(-0.25, 0, 0),
		Neck = A(0.3, 0, 0),
		[front .. "Hip"] = A(1.5, 0, 0),
		[front .. "Knee"] = A(-1.5, 0, 0),
		[front .. "Ankle"] = A(0.05, 0, 0),
		[back .. "Hip"] = A(-0.1, 0, 0),
		[back .. "Knee"] = A(-1.6, 0, 0),
		[back .. "Ankle"] = A(0.5, 0, 0),
		-- a hand on the front knee, the other out for balance
		[front .. "Shoulder"] = A(0.85, 0, 0.15 * inward),
		[front .. "Elbow"] = A(0.9, 0, 0),
		[back .. "Shoulder"] = A(0.35, 0, -0.35 * inward),
		[back .. "Elbow"] = A(0.35, 0, 0),
	}
end
local PUSH: { [string]: CFrame } = {
	Root = CFrame.new(0, -2.15, 0.35) * A(-1.2, 0, 0),
	Waist = A(0.35, 0, 0),
	Neck = A(0.55, 0, 0),
	LeftShoulder = A(1.35, 0, -0.12),
	RightShoulder = A(1.35, 0, 0.12),
	LeftElbow = A(0.25, 0, 0),
	RightElbow = A(0.25, 0, 0),
	LeftHip = A(0.15, 0, 0),
	RightHip = A(0.15, 0, 0),
	LeftKnee = A(-0.2, 0, 0),
	RightKnee = A(-0.2, 0, 0),
}
local ALL_FOURS: { [string]: CFrame } = {
	Root = CFrame.new(0, -1.15, 0.45) * A(-1.45, 0, 0),
	Waist = A(0.1, 0, 0),
	Neck = A(0.9, 0, 0),
	LeftShoulder = A(1.5, 0, -0.1),
	RightShoulder = A(1.5, 0, 0.1),
	LeftElbow = A(0.1, 0, 0),
	RightElbow = A(0.1, 0, 0),
	LeftHip = A(1.45, 0, 0),
	RightHip = A(1.45, 0, 0),
	LeftKnee = A(-1.6, 0, 0),
	RightKnee = A(-1.6, 0, 0),
	LeftAnkle = A(-0.5, 0, 0),
	RightAnkle = A(-0.5, 0, 0),
}
local SIT: { [string]: CFrame } = {
	Root = CFrame.new(0, -2.2, 0.2) * A(0.15, 0, 0),
	Waist = A(-0.45, 0, 0),
	Neck = A(-0.2, 0, 0),
	LeftHip = A(1.45, 0, 0),
	RightHip = A(1.3, 0, 0),
	LeftKnee = A(-0.9, 0, 0),
	RightKnee = A(-1.5, 0, 0),
	LeftShoulder = A(-0.45, 0, -0.3),
	RightShoulder = A(-0.45, 0, 0.3),
	LeftElbow = A(0.15, 0, 0),
	RightElbow = A(0.15, 0, 0),
}
local TUCK: { [string]: CFrame } = {
	Root = CFrame.new(0, -1.75, 0.35) * A(-0.55, 0, 0),
	Waist = A(-0.4, 0, 0),
	Neck = A(0.45, 0, 0),
	LeftHip = A(2.0, 0, 0),
	RightHip = A(1.9, 0, 0),
	LeftKnee = A(-2.25, 0, 0),
	RightKnee = A(-2.15, 0, 0),
	LeftAnkle = A(0.55, 0, 0),
	RightAnkle = A(0.5, 0, 0),
	LeftShoulder = A(1.25, 0, -0.2),
	RightShoulder = A(1.25, 0, 0.2),
	LeftElbow = A(0.2, 0, 0),
	RightElbow = A(0.2, 0, 0),
}
local CROUCH: { [string]: CFrame } = {
	Root = CFrame.new(0, -1.25, 0.25) * A(-0.3, 0, 0),
	Waist = A(-0.25, 0, 0),
	Neck = A(0.2, 0, 0),
	LeftHip = A(1.55, 0, 0),
	RightHip = A(1.2, 0, 0),
	LeftKnee = A(-2.0, 0, 0),
	RightKnee = A(-1.7, 0, 0),
	LeftAnkle = A(0.45, 0, 0),
	RightAnkle = A(0.4, 0, 0),
	LeftShoulder = A(0.7, 0, -0.2),
	RightShoulder = A(0.7, 0, 0.2),
	LeftElbow = A(0.4, 0, 0),
	RightElbow = A(0.4, 0, 0),
}
local RISE: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.45, 0.05) * A(-0.22, 0, 0),
	Waist = A(-0.22, 0, 0),
	Neck = A(0.15, 0, 0),
	LeftHip = A(0.7, 0, 0),
	RightHip = A(0.7, 0, 0),
	LeftKnee = A(-1.0, 0, 0),
	RightKnee = A(-1.0, 0, 0),
	LeftAnkle = A(0.35, 0, 0),
	RightAnkle = A(0.35, 0, 0),
	LeftShoulder = A(0.35, 0, -0.15),
	RightShoulder = A(0.35, 0, 0.15),
	LeftElbow = A(0.35, 0, 0),
	RightElbow = A(0.35, 0, 0),
}
local ID = CFrame.identity
local STANDING: { [string]: CFrame } = {}

local function getupKeys(prone: boolean, front: string): Keys
	if prone then
		return {
			{ t = 0.22, pose = PUSH },
			{ t = 0.46, pose = ALL_FOURS },
			{ t = 0.7, pose = mirrorKneel(front) },
			{ t = 0.86, pose = RISE },
			{ t = 1, pose = STANDING },
		}
	end
	return {
		{ t = 0.26, pose = SIT },
		{ t = 0.5, pose = TUCK },
		{ t = 0.72, pose = CROUCH },
		{ t = 0.88, pose = RISE },
		{ t = 1, pose = STANDING },
	}
end

type Getup = { t0: number, blend: { [string]: CFrame }, prone: boolean, dur: number, keys: Keys }

-- the pose t seconds into getting up
local function getupPose(g: Getup, t: number, name: string): CFrame
	local u = math.clamp(t / g.dur, 0, 1)
	local prevT, prev = 0, g.blend[name] or ID
	for _, k in g.keys do
		local cur = k.pose[name] or ID
		if u <= k.t then
			return prev:Lerp(cur, ease((u - prevT) / (k.t - prevT)))
		end
		prevT, prev = k.t, cur
	end
	return ID
end

-------------------------------------------------------------------------------- the walk and the rest
local TAU = math.pi * 2
local function toCF(a: { number }): CFrame
	return A(a[1], a[2], a[3])
end

local function standPose(r: Rig, dt: number, now: number): { [string]: CFrame }
	local m = r.model
	local v = r.hrp.AssemblyLinearVelocity
	-- riding the sled it stands still on a moving floor: no walking
	local flat = if m:GetAttribute("State") == "ride" then 0 else Vector3.new(v.X, 0, v.Z).Magnitude
	local leftOk = m:GetAttribute("LeftLeg") ~= false
	local rightOk = m:GetAttribute("RightLeg") ~= false
	local limpSide: string? = nil
	if m:GetAttribute("Mobility") == "limp" then
		limpSide = if not leftOk then "Left" elseif not rightOk then "Right" else nil
	end
	local lArm = m:GetAttribute("LeftArm") ~= false
	local rArm = m:GetAttribute("RightArm") ~= false
	local persona = m:GetAttribute("Persona")
	local health = (m:GetAttribute("Health") or 100) :: number
	local blood = (m:GetAttribute("Blood") or 100) :: number
	local hurt = math.clamp((60 - health) / 45, 0, 1) + math.clamp((75 - blood) / 50, 0, 1) * 0.6

	-- legs, pelvis, chest and arm swing from measured human gait (Gait)
	local before = r.gait.phase
	Gait.advance(r.gait, dt, flat, limpSide)
	-- footsteps: a heel lands at 0 (right) and 0.5 (left) of the stride; heard close by
	local after = r.gait.phase
	if r.gait.move > 0.5 and r.near then
		local crossed = if after < before then "Right" elseif before < 0.5 and after >= 0.5 then "Left" else nil
		if crossed then
			local foot = m:FindFirstChild(crossed .. "Foot") :: BasePart?
			local dragged = limpSide == crossed
			if foot then
				Sfx.play("World", STEPS[math.random(#STEPS)], foot, {
					volume = (if dragged then 0.18 else 0.3) * math.clamp(flat / 6, 0.5, 1.4),
					pitch = (if dragged then 0.8 else 1) * (0.92 + math.random() * 0.16), range = 45, minRange = 4 })
			end
		end
	end
	local g = Gait.pose(r.gait, now, { limp = limpSide, hurt = hurt })
	local p: { [string]: CFrame } = {}
	for name, a in g.joints do
		p[name] = toCF(a)
	end
	p.Root = CFrame.new(g.root[1], g.root[2], g.root[3]) * toCF(g.rootRot)
	local move = r.gait.move
	local ph = r.gait.phase * TAU

	-- looking around when standing about
	if now > r.lookAt then
		r.lookAt = now + 1.2 + math.random() * 3.5
		r.lookGoal = if flat > 2 then (math.random() - 0.5) * 0.3 else (math.random() - 0.5) * 1.6
	end
	r.look += (r.lookGoal - r.look) * math.min(1, dt * 4)
	p.Neck = (p.Neck :: CFrame) * A(0, r.look, 0)

	-- arms: fear and anger change them
	if persona == "scared" and flat > 7 then
		-- running away, hands up by the head
		p.LeftShoulder = A(2.5 + 0.25 * math.sin(now * 13), 0, -0.45)
		p.RightShoulder = A(2.5 + 0.25 * math.sin(now * 13 + 1), 0, 0.45)
		p.LeftElbow, p.RightElbow = A(0.9, 0, 0), A(0.9, 0, 0)
	elseif persona == "angry" and flat > 7 then
		-- charging, fists up
		p.LeftShoulder = A(1.15 + 0.2 * math.sin(ph), 0, -0.12)
		p.RightShoulder = A(1.15 - 0.2 * math.sin(ph), 0, 0.12)
		p.LeftElbow, p.RightElbow = A(1.75, 0, 0), A(1.75, 0, 0)
	end
	if not lArm then
		-- broken: hangs and swings loose; the other hand holds it
		p.LeftShoulder = A(0.06 + 0.22 * math.sin(ph + 0.6) * move, 0, -0.02)
		p.LeftElbow = A(0.12, 0, 0)
		p.LeftWrist = A(0.5, 0, 0)
		if rArm then
			p.RightShoulder = A(0.9, 0, -0.75)
			p.RightElbow = A(1.4, 0, 0)
		end
	end
	if not rArm then
		p.RightShoulder = A(0.06 - 0.22 * math.sin(ph + 0.6) * move, 0, 0.02)
		p.RightElbow = A(0.12, 0, 0)
		p.RightWrist = A(0.5, 0, 0)
		if lArm then
			p.LeftShoulder = A(0.9, 0, 0.75)
			p.LeftElbow = A(1.4, 0, 0)
		end
	end
	return p
end

-- a hit while standing: the body rocks away from it, arms out for balance
local function staggerPose(r: Rig, p: { [string]: CFrame }, now: number)
	local st = r.stagger
	if not st then
		return
	end
	local t = (now - st.t0) / 0.7
	if t >= 1 then
		r.stagger = nil
		return
	end
	local k = math.sin(math.pi * t) * (1 - t * 0.4)
	local local_ = r.hrp.CFrame:VectorToObjectSpace(st.dir)
	local back = math.clamp(-local_.Z, -1, 1) -- pushed back (+) or forward (-)
	local side = math.clamp(local_.X, -1, 1)
	p.Waist = (p.Waist or ID) * A(0.5 * back * k, 0, -0.4 * side * k)
	p.Neck = (p.Neck or ID) * A(0.4 * back * k, 0, 0)
	p.LeftShoulder = (p.LeftShoulder or ID) * A(0.6 * k, 0, -1.0 * k)
	p.RightShoulder = (p.RightShoulder or ID) * A(0.6 * k, 0, 1.0 * k)
end

local function flinchPose(r: Rig, p: { [string]: CFrame }, now: number)
	local f = r.flinch
	if not f then
		return
	end
	local t = (now - f.t0) / 0.3
	if t >= 1 then
		r.flinch = nil
		return
	end
	local k = math.sin(math.pi * t)
	if f.part == "Head" then
		p.Neck = (p.Neck or ID) * A(0.5 * k, (math.random() - 0.5) * 0.3 * k, 0)
	elseif f.part:find("Torso") then
		p.Waist = (p.Waist or ID) * A(-0.35 * k, 0, 0)
	end
end

-- after a real hit it holds the spot: a free hand goes to the head, the chest, the belly, the other arm, or it bends
-- over and grips the leg. It eases in, holds, and lets go.
local function clutchPose(r: Rig, p: { [string]: CFrame }, now: number)
	local c = r.clutch
	if not c then
		return
	end
	local t = now - c.t0
	if t >= c.dur then
		r.clutch = nil
		return
	end
	local k = math.min(1, t / 0.18) * math.min(1, (c.dur - t) / 0.45)
	k = k * k * (3 - 2 * k)
	local m = r.model
	local lArm = m:GetAttribute("LeftArm") ~= false
	local rArm = m:GetAttribute("RightArm") ~= false
	local name = c.part
	local onLeft = name:sub(1, 4) == "Left"
	local isArm = name:find("Arm") ~= nil or name:find("Hand") ~= nil
	local isLeg = name:find("Leg") ~= nil or name:find("Foot") ~= nil
	-- which hand: the other one for an arm, the same side for a leg, else whichever is free (right first)
	local side: string?
	if isArm then
		side = if onLeft then (if rArm then "Right" else nil) else (if lArm then "Left" else nil)
	elseif isLeg then
		side = if onLeft then (if lArm then "Left" else nil) else (if rArm then "Right" else nil)
	else
		side = if rArm then "Right" elseif lArm then "Left" else nil
	end
	if not side then
		return
	end
	local inward = if side == "Left" then 1 else -1 -- a shoulder's Z turns the arm across the body
	local sh, el
	if name == "Head" then
		sh, el = A(2.3, 0, 0.35 * inward), A(2.1, 0, 0)
		p.Neck = (p.Neck or ID) * A(0.25 * k, 0, 0)
	elseif name == "UpperTorso" then
		sh, el = A(0.9, 0, 0.55 * inward), A(1.9, 0, 0)
		p.Waist = (p.Waist or ID) * A(-0.18 * k, 0, 0)
	elseif name == "LowerTorso" then
		sh, el = A(0.45, 0, 0.45 * inward), A(1.4, 0, 0)
		p.Waist = (p.Waist or ID) * A(-0.3 * k, 0, 0)
	elseif isArm then
		sh, el = A(0.9, 0, 0.75 * inward), A(1.4, 0, 0)
	else
		-- bent over, gripping the leg; the hurt leg takes no weight
		sh, el = A(0.35, 0, 0), A(0.3, 0, 0)
		p.Waist = (p.Waist or ID) * A(-0.55 * k, 0, 0)
		p.Neck = (p.Neck or ID) * A(-0.2 * k, 0, 0)
		local legSide = if onLeft then "Left" else "Right"
		p[legSide .. "Hip"] = (p[legSide .. "Hip"] or ID):Lerp(A(0.35, 0, 0), k)
		p[legSide .. "Knee"] = (p[legSide .. "Knee"] or ID):Lerp(A(-0.6, 0, 0), k)
	end
	p[side .. "Shoulder"] = (p[side .. "Shoulder"] or ID):Lerp(sh, k)
	p[side .. "Elbow"] = (p[side .. "Elbow"] or ID):Lerp(el, k)
end

FxRemote.OnClientEvent:Connect(function(kind: string, info: any)
	if type(info) ~= "table" then
		return
	end
	local m = info.model
	local r = m and rigs[m]
	if not r then
		return
	end
	local now = os.clock()
	if kind == "getup" and type(info.blend) == "table" then
		local m2 = r.model
		-- the good leg goes in front to kneel on
		local front = if m2:GetAttribute("LeftLeg") == false then "Right" else "Left"
		local dur = if type(info.dur) == "number" then math.clamp(info.dur, 0.8, 4) else 1.7
		r.getup = { t0 = now, blend = info.blend, prone = info.prone == true, dur = dur,
			keys = getupKeys(info.prone == true, front) }
		-- show the lying pose straight away, before the next frame
		for name, mo in r.motors do
			mo.Transform = info.blend[name] or ID
		end
	elseif kind == "stagger" then
		local dir = if typeof(info.dir) == "Vector3" and info.dir.Magnitude > 0.01 then info.dir.Unit else -r.hrp.CFrame.LookVector
		r.stagger = { t0 = now, dir = dir }
	elseif kind == "hit" and info.part then
		r.flinch = { t0 = now, part = info.part.Name }
		local amount = if type(info.amount) == "number" then info.amount else 0
		if amount >= 8 and info.part.Name ~= "HumanoidRootPart" then
			r.clutch = { t0 = now, part = info.part.Name, dur = math.clamp(1.6 + amount / 22, 1.6, 4.5) }
		end
	end
end)

-------------------------------------------------------------------------------- every frame
local animated = 0
local cam = workspace.CurrentCamera
RunService.PreSimulation:Connect(function(dt)
	local now = os.clock()
	cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	animated = 0
	for m, r in rigs do
		if not m.Parent then
			rigs[m] = nil
			continue
		end
		local st = m:GetAttribute("State")
		local standing = st == "stand" or st == "getup" or st == "ride"
		if not standing then
			-- the get-up event can arrive a moment before the state does: keep a fresh one
			if r.getup and (st == "dead" or now - r.getup.t0 > 0.6) then
				r.getup = nil
			end
			if not r.getup then
				r.wasStanding = false
				continue
			end
		end
		-- far away dummies move less often
		local dist = (r.hrp.Position - eye).Magnitude
		if dist > 260 then
			continue
		end
		animated += 1
		r.near = dist < 45
		local pose: { [string]: CFrame }
		local g = r.getup
		if g then
			local t = now - g.t0
			pose = {}
			for name in r.motors do
				pose[name] = getupPose(g, t, name)
			end
			-- a broken arm stays limp through it
			if m:GetAttribute("LeftArm") == false then
				pose.LeftShoulder, pose.LeftElbow = A(0.1, 0, 0), A(0.1, 0, 0)
			end
			if m:GetAttribute("RightArm") == false then
				pose.RightShoulder, pose.RightElbow = A(0.1, 0, 0), A(0.1, 0, 0)
			end
			if t >= g.dur then
				r.getup = nil
			end
		else
			pose = standPose(r, dt, now)
			clutchPose(r, pose, now)
			staggerPose(r, pose, now)
			flinchPose(r, pose, now)
		end
		for name, mo in r.motors do
			mo.Transform = pose[name] or ID
		end
		r.wasStanding = true
	end
end)

_G.DummyAnimStatus = function(): string
	local n = 0
	for _ in rigs do
		n += 1
	end
	return string.format("anim rigs=%d animated=%d", n, animated)
end
