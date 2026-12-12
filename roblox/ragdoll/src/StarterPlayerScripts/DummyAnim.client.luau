--!strict
-- How standing dummies move, made in code on each client (no animation assets): a walk that speeds up with them,
-- breathing and looking around when idle, a limp on a broken leg (the bad leg stays stiff and drags), a broken arm
-- that dangles and swings, hands up when scared, fists up when angry, a stagger when hit, and getting up.
-- Getting up starts from the exact pose the body was lying in (the server sends it), then goes through push-up or
-- sit-up, a crouch, and up, so the body never pops.
-- When a dummy is down it's a physical ragdoll (the server runs that); nothing here touches it then.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local FxRemote = RS:WaitForChild("Net"):WaitForChild("Fx") :: RemoteEvent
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
	getup: { t0: number, blend: { [string]: CFrame }, prone: boolean }?,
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
-- Joint rotations (and the Root's offset, which lowers and tips the whole body under the standing root).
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
-- face down: hands under the shoulders, pushing up
local PUSHUP: { [string]: CFrame } = {
	Root = CFrame.new(0, -1.9, 0.4) * A(-1.15, 0, 0),
	Waist = A(0.2, 0, 0),
	Neck = A(0.5, 0, 0),
	LeftHip = A(0.9, 0, 0),
	RightHip = A(0.5, 0, 0),
	LeftKnee = A(-1.6, 0, 0),
	RightKnee = A(-1.2, 0, 0),
	LeftShoulder = A(1.45, 0, -0.15),
	RightShoulder = A(1.45, 0, 0.15),
	LeftElbow = A(0.35, 0, 0),
	RightElbow = A(0.35, 0, 0),
}
-- face up: sitting up, hands behind
local SITUP: { [string]: CFrame } = {
	Root = CFrame.new(0, -2.25, 0.3) * A(0.25, 0, 0),
	Waist = A(-0.35, 0, 0),
	Neck = A(-0.2, 0, 0),
	LeftHip = A(1.5, 0, 0),
	RightHip = A(1.25, 0, 0),
	LeftKnee = A(-0.9, 0, 0),
	RightKnee = A(-1.5, 0, 0),
	LeftShoulder = A(-0.5, 0, -0.25),
	RightShoulder = A(-0.5, 0, 0.25),
	LeftElbow = A(0.2, 0, 0),
	RightElbow = A(0.2, 0, 0),
}
local ID = CFrame.identity

-- the pose t seconds into getting up (the server gives it 1.5 s before it walks again)
local function getupPose(g: { t0: number, blend: { [string]: CFrame }, prone: boolean }, t: number, name: string): CFrame
	local lying = g.blend[name] or ID
	local mid = (if g.prone then PUSHUP else SITUP)[name] or ID
	local crouch = CROUCH[name] or ID
	if t < 0.45 then
		return lying:Lerp(mid, ease(t / 0.45))
	elseif t < 0.95 then
		return mid:Lerp(crouch, ease((t - 0.45) / 0.5))
	elseif t < 1.5 then
		return crouch:Lerp(ID, ease((t - 0.95) / 0.55))
	end
	return ID
end

-------------------------------------------------------------------------------- the walk and the rest
local function standPose(r: Rig, dt: number, now: number): { [string]: CFrame }
	local m = r.model
	local v = r.hrp.AssemblyLinearVelocity
	-- riding the sled it stands still on a moving floor: no walking
	local flat = if m:GetAttribute("State") == "ride" then 0 else Vector3.new(v.X, 0, v.Z).Magnitude
	r.speed += (flat - r.speed) * math.min(1, dt * 8)
	local speed = r.speed
	local limp = m:GetAttribute("Mobility") == "limp"
	local leftOk = m:GetAttribute("LeftLeg") ~= false
	local rightOk = m:GetAttribute("RightLeg") ~= false
	local lArm = m:GetAttribute("LeftArm") ~= false
	local rArm = m:GetAttribute("RightArm") ~= false
	local persona = m:GetAttribute("Persona")
	local health = (m:GetAttribute("Health") or 100) :: number
	local hurt = health < 45

	-- one stride is about 5.5 studs; a limp is slower and uneven
	local stride = if limp then 4.2 else 5.5
	r.phase += speed / stride * math.pi * 2 * dt
	local ph = r.phase
	local amp = math.clamp(speed / 9, 0, 1.25)
	local s = math.sin(ph)
	local c = math.cos(ph)
	local p: { [string]: CFrame } = {}

	-- legs
	local hipL, hipR = 0.55 * amp * s, -0.55 * amp * s
	local kneeL = -(0.12 + 0.85 * math.max(0, c)) * amp
	local kneeR = -(0.12 + 0.85 * math.max(0, -c)) * amp
	local bob = -math.abs(s) * 0.12 * amp
	local tilt = 0
	if limp then
		-- the broken leg swings stiff from the hip, the good one does the work; the body dips onto the good side
		if not leftOk then
			hipL, kneeL = 0.25 * amp * s, -0.05
			tilt = -0.12 * amp
		end
		if not rightOk then
			hipR, kneeR = -0.25 * amp * s, -0.05
			tilt = 0.12 * amp
		end
		bob = -math.abs(s) * 0.28 * amp
	end
	p.LeftHip = A(hipL, 0, 0)
	p.RightHip = A(hipR, 0, 0)
	p.LeftKnee = A(kneeL, 0, 0)
	p.RightKnee = A(kneeR, 0, 0)
	p.LeftAnkle = A(-0.25 * amp * math.max(0, -s), 0, if leftOk then 0 else 0.3)
	p.RightAnkle = A(-0.25 * amp * math.max(0, s), 0, if rightOk then 0 else -0.3)

	-- body: breathing when still, a little twist with the stride, bent over when it's hurt
	local breathe = math.sin(now * 1.7 + r.seed) * 0.025
	local lean = (if hurt then 0.28 else 0.06) * (0.5 + amp * 0.5)
	p.Root = CFrame.new(0, bob, 0) * A(0, 0, tilt)
	p.Waist = A(-lean + breathe, 0.1 * amp * s, -tilt * 0.6)

	-- looking around when idle
	if now > r.lookAt then
		r.lookAt = now + 1.5 + math.random() * 3
		r.lookGoal = if speed > 2 then 0 else (math.random() - 0.5) * 1.6
	end
	r.look += (r.lookGoal - r.look) * math.min(1, dt * 3)
	p.Neck = A(lean * 0.5 - breathe, r.look, 0)

	-- arms: swing against the legs
	local swing = 0.45 * amp
	local la = A(-swing * s, 0, -0.08)
	local ra = A(swing * s, 0, 0.08)
	local le, re = A(0.25 + 0.3 * amp, 0, 0), A(0.25 + 0.3 * amp, 0, 0)
	if persona == "scared" and speed > 6 then
		-- running away with its hands up
		la = A(2.6 + 0.3 * math.sin(now * 13), 0, -0.4)
		ra = A(2.6 + 0.3 * math.sin(now * 13 + 1), 0, 0.4)
		le, re = A(0.6, 0, 0), A(0.6, 0, 0)
	elseif persona == "angry" and speed > 9 then
		-- charging, fists up
		la = A(1.2 + 0.2 * s, 0, -0.1)
		ra = A(1.2 - 0.2 * s, 0, 0.1)
		le, re = A(1.7, 0, 0), A(1.7, 0, 0)
	end
	if not lArm then
		-- broken: hangs and swings loose; the other hand holds it
		la = A(0.08 + 0.25 * math.sin(ph + 0.6) * amp, 0, -0.02)
		le = A(0.15, 0, 0)
		p.LeftWrist = A(0.5, 0, 0)
		if rArm then
			ra = A(0.9, 0, -0.75)
			re = A(1.4, 0, 0)
		end
	end
	if not rArm then
		ra = A(0.08 - 0.25 * math.sin(ph + 0.6) * amp, 0, 0.02)
		re = A(0.15, 0, 0)
		p.RightWrist = A(0.5, 0, 0)
		if lArm then
			la = A(0.9, 0, 0.75)
			le = A(1.4, 0, 0)
		end
	end
	p.LeftShoulder = la
	p.RightShoulder = ra
	p.LeftElbow = le
	p.RightElbow = re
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
		r.getup = { t0 = now, blend = info.blend, prone = info.prone == true }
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
		local pose: { [string]: CFrame }
		local g = r.getup
		if g then
			local t = now - g.t0
			pose = {}
			for name in r.motors do
				pose[name] = getupPose(g, t, name)
			end
			if t >= 1.5 then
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
