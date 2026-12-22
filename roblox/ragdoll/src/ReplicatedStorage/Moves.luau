--!strict
-- How a body on its feet moves. The same code runs on the server and on every client, from the same facts (what the
-- server publishes about a dummy, its speed, one shared clock), so a shot meets the body you see, and a fall starts from
-- the pose it was really in.
--   Walking: Gait's measured curves, in any direction (pushed back, it steps back; pushed sideways, it side-steps).
--   Knocks: every joint is a damped spring. A blow swings the part it hits, and less and less the joints above it; for a
--   moment the muscles go slack, then they catch it. Arms lag behind a body that's shoved, a broken arm just dangles.
--   Off balance (sway): the trunk goes with the push, the arms fly out, the feet step after it (the server moves them).
--   A leg that's hit gives way for a moment (buckle). A hand goes to the very spot that hurts (clutch).
--   Standing about: weight shifting, breathing, glances, hands on hips, crossed arms, a stretch; talking with its hands.
--   Getting up starts from the exact pose the body was lying in.
-- Rotations are Motor6D.Transforms (part axes: +X right, +Y up, -Z forward): A(+a, 0, 0) swings an arm or thigh forward,
-- bends an elbow, tips the head back; knees bend with -a.
--   local m = Moves.new(rootPart, motors, parts, seed)
--   Moves.read(m.facts, model)                      -- when its attributes change
--   Moves.struck(m, part, at, dir, power, amount, now)  -- a blow lands on it
--   Moves.thrown(m, dir, power, side, now)          -- it's off balance
--   Moves.rise(m, blend, prone, seconds, now)       -- it gets up
--   local pose = Moves.pose(m, now, dt)             -- now: workspace:GetServerTimeNow()
--   Moves.apply(m, pose)
--   Moves.motion(m)                                 -- how fast every part is moving because of it (a fall keeps that)

local Gait = require(script.Parent:WaitForChild("Gait"))

local Moves = {}

local A = CFrame.Angles
local ID = CFrame.identity
local V = Vector3.new
local ZERO = Vector3.zero
local TAU = math.pi * 2
local sin, cos, exp, abs, clamp, min, max = math.sin, math.cos, math.exp, math.abs, math.clamp, math.min, math.max

-- the part each joint moves
Moves.JOINTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm", RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot",
}

export type Pose = { [string]: CFrame }
export type Facts = {
	state: string,
	limp: string?, -- the bad leg
	leftArm: boolean,
	rightArm: boolean,
	persona: string,
	hurt: number, -- 0 fine … 1.6
	heavy: number, -- square root of its weight against a person's
	awake: boolean,
	talkAt: number, -- when it last said something (server time)
	gaze: Vector3?, -- what it's looking at
}
type Shake = { a: Vector3, w: Vector3 }
type Getup = { t0: number, blend: Pose, dur: number, keys: { { t: number, pose: Pose } } }
export type Mover = {
	root: any,
	motors: { [string]: any },
	parts: { [string]: any },
	facts: Facts,
	seed: number,
	gait: any,
	back: boolean,
	side: number,
	vel: Vector3,
	acc: Vector3,
	turn: number,
	last: CFrame,
	yaw: number,
	pitch: number,
	slack: number,
	air: number, -- 0 on the ground … 1 falling
	shake: { [string]: Shake },
	arms: { [string]: { s: Vector3, e: Vector3, f: Vector3 } },
	sway: { dir: Vector3, power: number, t0: number }?,
	buckle: { side: string, depth: number, t0: number, dur: number }?,
	clutch: { part: string, at: Vector3, t0: number, dur: number }?,
	getup: Getup?,
	slip: number, -- how far its stride is from the server's
	pose: Pose?, -- the last two poses, and the time between them
	was: Pose?,
	step: number,
}

function Moves.facts(): Facts
	return { state = "stand", limp = nil, leftArm = true, rightArm = true, persona = "calm", hurt = 0, heavy = 1, awake = true,
		talkAt = 0, gaze = nil }
end

function Moves.new(root: any, motors: { [string]: any }, parts: { [string]: any }, seed: number): Mover
	return {
		root = root, motors = motors, parts = parts, facts = Moves.facts(), seed = seed, gait = Gait.state(seed), back = false,
		side = 0, vel = ZERO, acc = ZERO, turn = 0, last = root.CFrame, yaw = 0, pitch = 0, slack = 0, air = 0, shake = {},
		arms = {}, sway = nil, buckle = nil, clutch = nil, getup = nil, slip = 0, pose = nil, was = nil, step = 0,
	}
end

-- every machine gives the same dummy the same habits
function Moves.seedOf(name: string): number
	return ((tonumber(name:match("%d+")) or 0) * 37.7) % 100
end

local HEAVY = { bone = 0.71, rot = 0.97, metal = 1.38, suit = 1.07, wood = 0.87, cookie = 0.84, snow = 0.92, straw = 0.67, jelly = 1.02 }

-- what the server publishes about it (Dummies.publish)
function Moves.read(f: Facts, m: any)
	f.state = m:GetAttribute("State") or "stand"
	f.leftArm = m:GetAttribute("LeftArm") ~= false
	f.rightArm = m:GetAttribute("RightArm") ~= false
	f.limp = nil
	if m:GetAttribute("Mobility") == "limp" then
		f.limp = if m:GetAttribute("LeftLeg") == false then "Left" elseif m:GetAttribute("RightLeg") == false then "Right" else nil
	end
	f.persona = m:GetAttribute("Persona") or "calm"
	f.hurt = clamp((60 - (m:GetAttribute("Health") or 100)) / 45, 0, 1) + clamp((75 - (m:GetAttribute("Blood") or 100)) / 50, 0, 1) * 0.6
	f.awake = m:GetAttribute("Awake") ~= false
	f.heavy = HEAVY[m:GetAttribute("Stuff") or ""] or 1
	f.talkAt = m:GetAttribute("SpeechAt") or 0
end

local function ease(x: number): number
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- up over `up` seconds, held, down over the last `down` seconds of `dur`
local function bump(t: number, up: number, dur: number, down: number): number
	return ease(t / up) * ease((dur - t) / down)
end

-- 0…1, always the same for the same two numbers
local function chance(a: number, b: number): number
	local x = sin(a * 127.1 + b * 311.7) * 43758.5453
	return x - math.floor(x)
end

-------------------------------------------------------------------------------- a hand to a place
local function bend(f: Vector3, x: number): Vector3
	local c, s = cos(x), sin(x)
	return V(f.X, f.Y * c - f.Z * s, f.Y * s + f.Z * c)
end

local function across(v: Vector3, n: Vector3): Vector3
	local p = v - n * v:Dot(n)
	return if p.Magnitude > 1e-3 then p.Unit else n:Cross(if abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
end

-- Puts a hand on `target` (chest space), the elbow pointing toward `hint`; `k` = how much of that (0…1).
local function reach(m: Mover, p: Pose, side: string, target: Vector3, k: number, hint: Vector3)
	if k <= 0 then
		return
	end
	local a = m.arms[side]
	if not a then
		local sh, el, wr = m.motors[side .. "Shoulder"], m.motors[side .. "Elbow"], m.motors[side .. "Wrist"]
		if not sh or not el or not wr then
			return
		end
		-- shoulder in the chest, shoulder to elbow, elbow to palm
		a = { s = sh.C0.Position, e = el.C0.Position - sh.C1.Position, f = wr.C0.Position - el.C1.Position + V(0, -0.3, 0) }
		m.arms[side] = a
	end
	local to = target - a.s
	local far = clamp(to.Magnitude, 0.4, a.e.Magnitude + a.f.Magnitude - 0.02)
	local lo, hi = 0.05, 2.45 -- the more it bends, the closer the palm
	for _ = 1, 9 do
		local mid = (lo + hi) / 2
		if (a.e + bend(a.f, mid)).Magnitude > far then
			lo = mid
		else
			hi = mid
		end
	end
	local flex = (lo + hi) / 2
	local palm = (a.e + bend(a.f, flex)).Unit
	local dir = if to.Magnitude > 1e-3 then to.Unit else V(0, -1, 0)
	local from = CFrame.fromMatrix(ZERO, palm, across(a.e, palm))
	local onto = CFrame.fromMatrix(ZERO, dir, across(hint, dir))
	local s, e = side .. "Shoulder", side .. "Elbow"
	p[s] = (p[s] or ID):Lerp(onto * from:Inverse(), k)
	p[e] = (p[e] or ID):Lerp(A(flex, 0, 0), k)
end

Moves.reach = reach

local function put(p: Pose, name: string, cf: CFrame, k: number)
	p[name] = (p[name] or ID):Lerp(cf, k)
end

local function add(p: Pose, name: string, cf: CFrame)
	p[name] = (p[name] or ID) * cf
end

-- lowers the body by d studs over its feet
local function sit(p: Pose, d: number)
	local b = math.acos(clamp(1 - d / (Gait.THIGH + Gait.SHIN), -1, 1))
	p.Root = CFrame.new(0, -d, 0) * (p.Root or ID)
	for _, side in { "Left", "Right" } do
		p[side .. "Hip"] = A(b, 0, 0) * (p[side .. "Hip"] or ID)
		add(p, side .. "Knee", A(-2 * b, 0, 0))
		add(p, side .. "Ankle", A(b, 0, 0))
	end
end

-------------------------------------------------------------------------------- knocks
-- how each joint gives: swings a second, damping (1 = no overshoot), the furthest it goes (radians)
local SPRING: { [string]: { number } } = {
	Root = { 1.5, 0.5, 0.35 }, Waist = { 1.7, 0.42, 0.6 }, Neck = { 2.3, 0.36, 0.8 },
	LeftShoulder = { 1.35, 0.28, 1.7 }, LeftElbow = { 1.8, 0.3, 1.2 }, LeftWrist = { 2.8, 0.3, 0.9 },
	RightShoulder = { 1.35, 0.28, 1.7 }, RightElbow = { 1.8, 0.3, 1.2 }, RightWrist = { 2.8, 0.3, 0.9 },
	LeftHip = { 1.9, 0.5, 0.7 }, LeftKnee = { 2, 0.45, 1.1 }, LeftAnkle = { 2.6, 0.45, 0.5 },
	RightHip = { 1.9, 0.5, 0.7 }, RightKnee = { 2, 0.45, 1.1 }, RightAnkle = { 2.6, 0.45, 0.5 },
}
local HINGE = { LeftElbow = true, RightElbow = true, LeftKnee = true, RightKnee = true }
-- the joints between a part and the pelvis, nearest first
local CHAIN: { [string]: { string } } = {
	Head = { "Neck", "Waist", "Root" }, UpperTorso = { "Waist", "Root" }, LowerTorso = { "Root", "Waist" },
}
for _, s in { "Left", "Right" } do
	CHAIN[s .. "UpperArm"] = { s .. "Shoulder", "Waist", "Root" }
	CHAIN[s .. "LowerArm"] = { s .. "Elbow", s .. "Shoulder", "Waist" }
	CHAIN[s .. "Hand"] = { s .. "Wrist", s .. "Elbow", s .. "Shoulder", "Waist" }
	CHAIN[s .. "UpperLeg"] = { s .. "Hip", "Root", "Waist" }
	CHAIN[s .. "LowerLeg"] = { s .. "Knee", s .. "Hip", "Root" }
	CHAIN[s .. "Foot"] = { s .. "Ankle", s .. "Knee", s .. "Hip" }
end
local PASS = { 1, 0.6, 0.34, 0.16 }

local function shakeOf(m: Mover, joint: string): Shake
	local s = m.shake[joint]
	if not s then
		s = { a = ZERO, w = ZERO }
		m.shake[joint] = s
	end
	return s
end

-- A blow at a place in the world. `power` is about how fast it would throw that spot (studs a second).
function Moves.hit(m: Mover, part: string, at: Vector3, dir: Vector3, power: number)
	local chain = CHAIN[part]
	if not chain or dir.Magnitude < 1e-3 then
		return
	end
	local u = dir.Unit
	local v = clamp(power / m.facts.heavy, 1, 20)
	for i, joint in chain do
		local mo = m.motors[joint]
		local p1 = mo and m.parts[Moves.JOINTS[joint]]
		if p1 then
			local cf = p1.CFrame * mo.C1
			local r = at - cf.Position
			-- how that would turn it, in the joint's own axes
			local w = cf:VectorToObjectSpace(r:Cross(u)) * (v * PASS[i] / (r:Dot(r) + 0.2))
			if HINGE[joint] then
				w = V(w.X, 0, 0)
			end
			local s = shakeOf(m, joint)
			s.w += w
			if s.w.Magnitude > 22 then
				s.w = s.w.Unit * 22
			end
		end
	end
	-- the arms stay behind when the body goes
	if part == "UpperTorso" or part == "Head" or part == "LowerTorso" then
		local chest = m.parts.UpperTorso
		if chest then
			local w = chest.CFrame:VectorToObjectSpace(u:Cross(V(0, -1, 0))) * (v * 0.42)
			for _, side in { "Left", "Right" } do
				shakeOf(m, side .. "Shoulder").w += w * (0.8 + 0.4 * chance(m.seed, #side))
				shakeOf(m, side .. "Elbow").w += V(abs(w.X) * 0.4, 0, 0)
			end
		end
	end
	m.slack = max(m.slack, clamp(v / 11, 0, 1))
end

local function shakes(m: Mover, p: Pose, dt: number)
	local slack = m.slack
	m.slack = max(0, slack - dt * 1.9)
	-- the arms feel the body speed up and slow down
	local acc = m.acc
	for _, side in { "Left", "Right" } do
		local ok = if side == "Left" then m.facts.leftArm else m.facts.rightArm
		if acc.Magnitude > 6 or not ok then
			local s = shakeOf(m, side .. "Shoulder")
			local pull = (if ok then 0.1 else 0.55) * dt
			s.w += V(acc.Z * pull, 0, -acc.X * pull)
		end
	end
	for joint, s in m.shake do
		local q = SPRING[joint]
		local f, damp = q[1], q[2]
		if (joint:sub(1, 4) == "Left" and not m.facts.leftArm or joint:sub(1, 5) == "Right" and not m.facts.rightArm)
			and (joint:find("Shoulder") or joint:find("Elbow") or joint:find("Wrist")) then
			f, damp = 1.15, 0.1 -- a broken arm only has gravity
		end
		local w0 = TAU * f * (1 - 0.6 * slack)
		local n = if dt > 0.02 then 2 else 1
		local h = dt / n
		for _ = 1, n do
			s.w += (s.a * -(w0 * w0) - s.w * (2 * damp * w0)) * h
			s.a += s.w * h
		end
		local far = s.a.Magnitude
		if far > q[3] then
			s.a *= q[3] / far
			s.w *= 0.5
		end
		if far < 0.004 and s.w.Magnitude < 0.04 then
			m.shake[joint] = nil
			continue
		end
		if joint == "Root" then
			continue -- the pelvis: with the legs (Moves.pose)
		end
		if HINGE[joint] then
			local now = p[joint] or ID
			local bent = (now:ToEulerAnglesXYZ())
			p[joint] = if joint:find("Knee") then A(clamp(bent + s.a.X, -2.4, -0.02), 0, 0) else A(clamp(bent + s.a.X, 0.02, 2.4), 0, 0)
		elseif far > 1e-3 then
			add(p, joint, CFrame.fromAxisAngle(s.a, min(far, q[3])))
		end
	end
end

-- Off balance: `power` 0…1 (1 = only just stays up). The server steps it along `dir` at the same time.
function Moves.stagger(m: Mover, dir: Vector3, power: number, now: number)
	local flat = V(dir.X, 0, dir.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	m.sway = { dir = flat.Unit, power = clamp(power, 0.15, 1), t0 = now }
end

-- a leg gives way for a moment
function Moves.buckle(m: Mover, side: string, power: number, now: number)
	m.buckle = { side = side, depth = 0.35 + 0.75 * clamp(power, 0, 1), t0 = now, dur = 0.75 + 0.45 * clamp(power, 0, 1) }
end

-- a hand on the spot that hurts (`at` in the part's own space)
function Moves.hold(m: Mover, part: string, at: Vector3, seconds: number, now: number)
	m.clutch = { part = part, at = at, t0 = now, dur = seconds }
end

-- A blow, all of it: where the body gives, and the hand that goes to the spot after a real one.
function Moves.struck(m: Mover, part: any, at: Vector3, dir: Vector3, power: number, amount: number, now: number)
	Moves.hit(m, part.Name, at, dir, power)
	if amount >= 8 and m.facts.awake then
		-- (a hand still on its way to another spot stays there: a burst of hits isn't a dance)
		if not m.clutch or now - m.clutch.t0 > 0.5 then
			Moves.hold(m, part.Name, part.CFrame:PointToObjectSpace(at), clamp(1.5 + amount / 22, 1.5, 4.5), now)
		end
	end
end

-- Off balance along `dir`; `side`: the leg that was hit, if it was a leg.
function Moves.thrown(m: Mover, dir: Vector3, power: number, side: string?, now: number)
	Moves.stagger(m, dir, power, now)
	if side then
		Moves.buckle(m, side, power, now)
	end
end

-------------------------------------------------------------------------------- getting up
-- Joint rotations (and the Root's offset, which lowers and tips the whole body under the standing root), at points through
-- the get-up (0 = the pose it was lying in, 1 = standing). Face down: push up, onto hands and knees, kneel on one knee (the
-- good leg in front), rise. Face up: sit up, tuck the feet under and lean over them, crouch, rise.
local function kneel(front: string): Pose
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
local PUSH: Pose = {
	Root = CFrame.new(0, -2.15, 0.35) * A(-1.2, 0, 0),
	Waist = A(0.35, 0, 0), Neck = A(0.55, 0, 0),
	LeftShoulder = A(1.35, 0, -0.12), RightShoulder = A(1.35, 0, 0.12),
	LeftElbow = A(0.25, 0, 0), RightElbow = A(0.25, 0, 0),
	LeftHip = A(0.15, 0, 0), RightHip = A(0.15, 0, 0),
	LeftKnee = A(-0.2, 0, 0), RightKnee = A(-0.2, 0, 0),
}
local ALL_FOURS: Pose = {
	Root = CFrame.new(0, -1.15, 0.45) * A(-1.45, 0, 0),
	Waist = A(0.1, 0, 0), Neck = A(0.9, 0, 0),
	LeftShoulder = A(1.5, 0, -0.1), RightShoulder = A(1.5, 0, 0.1),
	LeftElbow = A(0.1, 0, 0), RightElbow = A(0.1, 0, 0),
	LeftHip = A(1.45, 0, 0), RightHip = A(1.45, 0, 0),
	LeftKnee = A(-1.6, 0, 0), RightKnee = A(-1.6, 0, 0),
	LeftAnkle = A(-0.5, 0, 0), RightAnkle = A(-0.5, 0, 0),
}
local SIT: Pose = {
	Root = CFrame.new(0, -2.2, 0.2) * A(0.15, 0, 0),
	Waist = A(-0.45, 0, 0), Neck = A(-0.2, 0, 0),
	LeftHip = A(1.45, 0, 0), RightHip = A(1.3, 0, 0),
	LeftKnee = A(-0.9, 0, 0), RightKnee = A(-1.5, 0, 0),
	LeftShoulder = A(-0.45, 0, -0.3), RightShoulder = A(-0.45, 0, 0.3),
	LeftElbow = A(0.15, 0, 0), RightElbow = A(0.15, 0, 0),
}
local TUCK: Pose = {
	Root = CFrame.new(0, -1.75, 0.35) * A(-0.55, 0, 0),
	Waist = A(-0.4, 0, 0), Neck = A(0.45, 0, 0),
	LeftHip = A(2.0, 0, 0), RightHip = A(1.9, 0, 0),
	LeftKnee = A(-2.25, 0, 0), RightKnee = A(-2.15, 0, 0),
	LeftAnkle = A(0.55, 0, 0), RightAnkle = A(0.5, 0, 0),
	LeftShoulder = A(1.25, 0, -0.2), RightShoulder = A(1.25, 0, 0.2),
	LeftElbow = A(0.2, 0, 0), RightElbow = A(0.2, 0, 0),
}
local CROUCH: Pose = {
	Root = CFrame.new(0, -1.25, 0.25) * A(-0.3, 0, 0),
	Waist = A(-0.25, 0, 0), Neck = A(0.2, 0, 0),
	LeftHip = A(1.55, 0, 0), RightHip = A(1.2, 0, 0),
	LeftKnee = A(-2.0, 0, 0), RightKnee = A(-1.7, 0, 0),
	LeftAnkle = A(0.45, 0, 0), RightAnkle = A(0.4, 0, 0),
	LeftShoulder = A(0.7, 0, -0.2), RightShoulder = A(0.7, 0, 0.2),
	LeftElbow = A(0.4, 0, 0), RightElbow = A(0.4, 0, 0),
}
local RISE: Pose = {
	Root = CFrame.new(0, -0.45, 0.05) * A(-0.22, 0, 0),
	Waist = A(-0.22, 0, 0), Neck = A(0.15, 0, 0),
	LeftHip = A(0.7, 0, 0), RightHip = A(0.7, 0, 0),
	LeftKnee = A(-1.0, 0, 0), RightKnee = A(-1.0, 0, 0),
	LeftAnkle = A(0.35, 0, 0), RightAnkle = A(0.35, 0, 0),
	LeftShoulder = A(0.35, 0, -0.15), RightShoulder = A(0.35, 0, 0.15),
	LeftElbow = A(0.35, 0, 0), RightElbow = A(0.35, 0, 0),
}
Moves.KEYS = { PUSH = PUSH, ALL_FOURS = ALL_FOURS, SIT = SIT, TUCK = TUCK, CROUCH = CROUCH, RISE = RISE, kneel = kneel }

-- back on its feet: from the pose it was lying in (`blend`, Ragdoll.stand), over `dur` seconds
function Moves.rise(m: Mover, blend: Pose, prone: boolean, dur: number, now: number)
	-- the good leg goes in front to kneel on
	local front = if m.facts.limp == "Left" then "Right" else "Left"
	local keys = if prone
		then { { t = 0.22, pose = PUSH }, { t = 0.46, pose = ALL_FOURS }, { t = 0.7, pose = kneel(front) }, { t = 0.86, pose = RISE } }
		else { { t = 0.26, pose = SIT }, { t = 0.5, pose = TUCK }, { t = 0.72, pose = CROUCH }, { t = 0.88, pose = RISE } }
	m.getup = { t0 = now, blend = blend, dur = dur, keys = keys }
	m.sway, m.buckle, m.clutch = nil, nil, nil
	table.clear(m.shake)
end

local function rising(m: Mover, g: Getup, t: number, stand: Pose): Pose
	local u = clamp(t / g.dur, 0, 1)
	local out: Pose = {}
	for joint in Moves.JOINTS do
		local t0, from = 0, g.blend[joint] or ID
		local done = false
		for _, k in g.keys do
			local to = k.pose[joint] or ID
			if u <= k.t then
				out[joint] = from:Lerp(to, ease((u - t0) / (k.t - t0)))
				done = true
				break
			end
			t0, from = k.t, to
		end
		if not done then
			out[joint] = from:Lerp(stand[joint] or ID, ease((u - t0) / (1 - t0)))
		end
	end
	-- a broken arm stays limp through it
	for _, side in { "Left", "Right" } do
		if not (if side == "Left" then m.facts.leftArm else m.facts.rightArm) then
			out[side .. "Shoulder"], out[side .. "Elbow"] = A(0.1, 0, 0), A(0.1, 0, 0)
		end
	end
	return out
end

-------------------------------------------------------------------------------- standing about
-- things people do with their arms when nothing's happening; `k` 0…1, `s` the side (+1 right)
local function gestures(m: Mover, p: Pose, now: number, calm: number)
	if calm < 0.02 then
		return
	end
	local every = 8.5
	local clock = now / every + m.seed
	local n = math.floor(clock)
	local t = (clock - n) * every
	local pick = chance(n % 1000, m.seed)
	local waist = m.motors.Waist
	local neck = m.motors.Neck
	if pick > 0.62 or not waist or not neck then
		return
	end
	local hip = waist.C1.Position -- the waist, in chest space
	local head = neck.C0.Position
	local side = if chance(n % 1000, m.seed + 3) < 0.5 then "Left" else "Right"
	local s = if side == "Left" then -1 else 1
	if pick < 0.16 then
		-- hands on hips
		local k = bump(t, 0.7, 6, 0.7) * calm
		for _, h in { "Left", "Right" } do
			local x = if h == "Left" then -1 else 1
			reach(m, p, h, hip + V(0.6 * x, -0.02, -0.12), k, V(x, 0, 0.55))
			put(p, h .. "Wrist", A(0, 0, 0.5 * x), k)
		end
	elseif pick < 0.3 then
		-- arms crossed
		local k = bump(t, 0.8, 6.5, 0.8) * calm
		reach(m, p, "Left", V(0.34, 0.02, -0.66), k, V(-0.8, -0.9, -0.1))
		reach(m, p, "Right", V(-0.34, 0.16, -0.78), k, V(0.8, -0.9, -0.1))
	elseif pick < 0.4 then
		-- scratches its head
		local k = bump(t, 0.5, 2.3, 0.5) * calm
		reach(m, p, side, head + V(0.42 * s, 0.95 + 0.05 * sin(now * 17), 0.05), k, V(s, 0.1, -0.5))
		add(p, "Neck", A(-0.12 * k, 0, 0.12 * s * k))
	elseif pick < 0.49 then
		-- a stretch, arms up and back arched
		local k = bump(t, 0.9, 3, 0.8) * calm
		for _, h in { "Left", "Right" } do
			local x = if h == "Left" then -1 else 1
			put(p, h .. "Shoulder", A(2.75, 0, 0.12 * x), k)
			put(p, h .. "Elbow", A(0.55, 0, 0), k)
		end
		add(p, "Waist", A(0.16 * k, 0, 0))
		add(p, "Neck", A(0.2 * k, 0, 0))
	elseif pick < 0.56 then
		-- looks at its hand
		local k = bump(t, 0.5, 2.8, 0.5) * calm
		reach(m, p, side, V(0.16 * s, 0.35, -1.0), k, V(s, -1, 0))
		add(p, "Neck", A(-0.35 * k, 0, 0))
	else
		-- rubs its neck
		local k = bump(t, 0.6, 3.2, 0.6) * calm
		reach(m, p, side, head + V(0.2 * s, 0.12, 0.42), k, V(s, 0.7, -0.45))
		add(p, "Neck", A(-0.1 * k, 0.1 * s * sin(now * 5) * k, 0.14 * s * k))
	end
end

local function talking(m: Mover, p: Pose, now: number, still: number)
	local t = now - m.facts.talkAt
	if t < 0 or t > 2.8 then
		return
	end
	local k = bump(t, 0.35, 2.8, 0.6) * (0.4 + 0.6 * still)
	local side = if chance(math.floor(m.facts.talkAt) % 1000, m.seed) < 0.5 then "Left" else "Right"
	local s = if side == "Left" then -1 else 1
	if not (if side == "Left" then m.facts.leftArm else m.facts.rightArm) then
		return
	end
	-- the hand keeps the beat
	local beat = sin(now * 7.3 + m.seed) * 0.16 + sin(now * 4.1) * 0.08
	reach(m, p, side, V(0.75 * s + 0.12 * sin(now * 3.1), 0.05 + beat, -0.95), k, V(s, -1, 0.3))
	put(p, side .. "Wrist", A(0.45 + beat, 0, 0), k)
	add(p, "Neck", A(sin(now * 6.1) * 0.05 * k, 0, sin(now * 2.7) * 0.05 * k))
end

-------------------------------------------------------------------------------- the whole body
function Moves.pose(m: Mover, now: number, dt: number): Pose
	local f = m.facts
	local root = m.root
	local cf = root.CFrame
	-- how it's moving, in its own space (riding the sled it stands still on a moving floor)
	local v = if f.state == "ride" then ZERO else cf:VectorToObjectSpace(root.AssemblyLinearVelocity)
	v = V(v.X, 0, v.Z)
	local k = min(1, dt * 12)
	local vel = m.vel + (v - m.vel) * k
	m.acc += (((vel - m.vel) / max(dt, 1e-3)) - m.acc) * min(1, dt * 10)
	m.vel = vel
	local spin = m.last:VectorToObjectSpace(cf.LookVector)
	m.turn += (clamp(math.atan2(-spin.X, -spin.Z) / max(dt, 1e-3), -8, 8) - m.turn) * min(1, dt * 6)
	m.last = cf
	local speed = v.Magnitude

	-- which way the feet go
	if speed > 0.8 then
		local th = math.atan2(v.X, -v.Z) -- 0 ahead, + to its right
		m.back = abs(th) > (if m.back then 1.4 else 1.85)
		if m.back then
			th -= math.sign(th) * math.pi
		end
		m.side += (clamp(th, -1.5, 1.5) - m.side) * min(1, dt * 14)
	else
		m.side *= 1 - min(1, dt * 6)
	end
	Gait.advance(m.gait, dt, speed, f.limp, m.back)
	if m.slip ~= 0 then
		local s = m.slip * min(1, dt * 4)
		m.gait.phase = (m.gait.phase + s) % 1
		m.slip = if abs(m.slip) < 0.004 then 0 else m.slip - s
	end
	local g = Gait.pose(m.gait, now, { limp = f.limp, hurt = min(f.hurt, 1) })
	local j = g.joints
	local p: Pose = {}
	for _, name in { "Neck", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "LeftWrist", "RightWrist", "LeftKnee",
		"RightKnee", "LeftAnkle", "RightAnkle" } do
		local a = j[name]
		p[name] = A(a[1], a[2], a[3])
	end
	-- the pelvis turns part of the way, the legs swing the rest of it, the chest stays facing ahead
	local hipsTurn = -m.side * 0.45
	local legs = A(0, -m.side * 0.55, 0)
	local unlegs = legs:Inverse()
	local cross = abs(sin(m.side)) * 0.16 -- stepping sideways one foot passes in front of the other
	local rh, lh = j.RightHip, j.LeftHip
	p.RightHip = legs * A(rh[1] + cross, 0, 0) * unlegs * A(0, 0, rh[3])
	p.LeftHip = legs * A(lh[1] - cross, 0, 0) * unlegs * A(0, 0, lh[3])
	local w = j.Waist
	p.Waist = A(w[1], w[2] - hipsTurn, w[3])
	local move = m.gait.move
	local still = 1 - move
	local ph = m.gait.phase * TAU

	-- leaning into a start, back from a stop, and into a turn
	local lean = V(clamp(m.acc.Z * 0.0055, -0.14, 0.14), 0, clamp(-m.acc.X * 0.005 + m.turn * speed * 0.006, -0.16, 0.16))

	-- the head and a little of the chest turn to what it's looking at
	local yaw, pitch = 0, 0
	local chest = m.parts.UpperTorso
	if f.gaze and chest and m.motors.Neck then
		local to = chest.CFrame:PointToObjectSpace(f.gaze) - m.motors.Neck.C0.Position - V(0, 0.6, 0)
		local a = math.atan2(-to.X, -to.Z)
		if abs(a) < 2 then
			yaw, pitch = clamp(a, -1.1, 1.1), clamp(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)), -0.6, 0.55)
		end
	else
		local n = now / 2.7 + m.seed
		yaw = (chance(math.floor(n) % 1000, m.seed) - 0.5) * (0.35 + 1.25 * still)
		pitch = (chance(math.floor(n) % 1000, m.seed + 5) - 0.5) * 0.3 * still
	end
	m.yaw += (yaw - m.yaw) * min(1, dt * 5)
	m.pitch += (pitch - m.pitch) * min(1, dt * 5)
	p.Waist = p.Waist * A(0, m.yaw * 0.22, 0)
	p.Neck = p.Neck * A(0, m.yaw * 0.78, 0) * A(m.pitch, 0, 0)

	-- arms: fear and anger change them
	local busy = 0 -- how much the arms already have to do
	if f.persona == "scared" and speed > 7 then
		busy = 1
		local a, b = 2.5 + 0.25 * sin(now * 13), 2.5 + 0.25 * sin(now * 13 + 1)
		p.LeftShoulder, p.RightShoulder = A(a, 0, -0.45), A(b, 0, 0.45)
		p.LeftElbow, p.RightElbow = A(0.9, 0, 0), A(0.9, 0, 0)
	elseif f.persona == "angry" and speed > 7 then
		busy = 1
		p.LeftShoulder, p.RightShoulder = A(1.15 + 0.2 * sin(ph), 0, -0.12), A(1.15 - 0.2 * sin(ph), 0, 0.12)
		p.LeftElbow, p.RightElbow = A(1.75, 0, 0), A(1.75, 0, 0)
	end
	local both = f.leftArm and f.rightArm
	if both and busy == 0 and not m.clutch and not m.sway and f.hurt < 0.4 and f.state == "stand" then
		gestures(m, p, now, still * (if now - f.talkAt < 3 then 0 else 1))
	end
	if busy == 0 and not m.clutch then
		talking(m, p, now, still)
	end

	-- a broken arm hangs; the other hand holds it
	if not f.leftArm then
		p.LeftShoulder, p.LeftElbow, p.LeftWrist = A(0.05, 0, -0.03), A(0.1, 0, 0), A(0.4, 0, 0)
	end
	if not f.rightArm then
		p.RightShoulder, p.RightElbow, p.RightWrist = A(0.05, 0, 0.03), A(0.1, 0, 0), A(0.4, 0, 0)
	end
	if f.leftArm ~= f.rightArm and busy == 0 then
		local side = if f.leftArm then "Left" else "Right"
		local s = if f.leftArm then -1 else 1
		reach(m, p, side, V(-0.62 * s, 0.02, -0.5), 1 - 0.5 * move, V(s, -1, -0.2))
	end

	local tilt = A(lean.X, 0, lean.Z)
	-- off balance
	local sw = m.sway
	if sw then
		local t = now - sw.t0
		if t > 1.7 then
			m.sway = nil
		elseif t >= 0 then
			local q = sw.power * min(1, t / 0.07) * exp(-t / 0.5)
			local to = cf:VectorToObjectSpace(sw.dir)
			local fwd, side = -to.Z, to.X
			tilt = tilt * A(-0.3 * fwd * q, 0, -0.26 * side * q)
			add(p, "Waist", A(-0.32 * fwd * q, 0.25 * side * q, -0.3 * side * q))
			add(p, "Neck", A(0.34 * fwd * q, 0, 0.2 * side * q))
			-- the arms fly out: up in front when it's going back, out and back when it's going forward
			local wheel = now * 12 + m.seed
			for _, h in { "Left", "Right" } do
				local ok = if h == "Left" then f.leftArm else f.rightArm
				if ok then
					local x = if h == "Left" then -1 else 1
					local out = 0.5 + 0.55 * max(0, side * x)
					local a = A((if fwd < 0 then 1.25 else -0.35) + 0.45 * sin(wheel + x), 0, out * x * 1.3)
					local kk = min(1, q * 1.5)
					put(p, h .. "Shoulder", a, kk)
					put(p, h .. "Elbow", A(0.55 + 0.25 * sin(wheel * 0.9 + 2 * x), 0, 0), kk)
				end
			end
			sit(p, 0.24 * q)
		end
	end
	-- a leg gives way
	local bk = m.buckle
	if bk then
		local t = now - bk.t0
		if t > bk.dur then
			m.buckle = nil
		elseif t >= 0 then
			local q = bump(t, 0.13, bk.dur, bk.dur * 0.62)
			local s = if bk.side == "Left" then -1 else 1
			sit(p, bk.depth * q)
			add(p, bk.side .. "Hip", A(-0.25 * q, 0, -0.12 * s * q))
			add(p, bk.side .. "Knee", A(-0.35 * q, 0, 0))
			tilt = tilt * A(-0.12 * q, 0, -0.16 * s * q)
			add(p, "Waist", A(-0.28 * q, 0, 0.1 * s * q))
			add(p, "Neck", A(0.12 * q, 0, 0))
		end
	end
	-- a hand on the spot that hurts
	local c = m.clutch
	if c then
		local t = now - c.t0
		if t > c.dur then
			m.clutch = nil
		elseif t >= 0 and chest then
			local onLeft = c.part:sub(1, 4) == "Left"
			local isArm = c.part:find("Arm") ~= nil or c.part:find("Hand") ~= nil
			local isLeg = c.part:find("Leg") ~= nil or c.part:find("Foot") ~= nil
			-- which hand: the other one for an arm, the same side for a leg, else the one that's closer
			local hand: string? = nil
			if isArm then
				hand = if onLeft then "Right" else "Left"
			elseif isLeg then
				hand = if onLeft then "Left" else "Right"
			else
				hand = if c.at.X < 0 then "Left" else "Right"
			end
			if hand == "Left" and not f.leftArm then
				hand = if f.rightArm and not isArm then "Right" else nil
			elseif hand == "Right" and not f.rightArm then
				hand = if f.leftArm and not isArm then "Left" else nil
			end
			local q = bump(t, 0.22, c.dur, 0.45)
			if isLeg then
				-- bent over it; the hurt leg takes no weight
				local side = if onLeft then "Left" else "Right"
				add(p, "Waist", A(-0.62 * q, 0, 0))
				add(p, "Neck", A(0.1 * q, 0, 0))
				tilt = tilt * A(-0.28 * q, 0, 0)
				if still > 0.5 then
					put(p, side .. "Hip", A(0.62, 0, 0), q)
					put(p, side .. "Knee", A(-0.95, 0, 0), q)
				end
			elseif c.part == "LowerTorso" or c.part == "UpperTorso" then
				add(p, "Waist", A((if c.part == "LowerTorso" then -0.34 else -0.2) * q, 0, 0))
				sit(p, 0.1 * q)
			elseif c.part == "Head" then
				add(p, "Neck", A(-0.28 * q, 0, 0))
			end
			local spot = m.parts[c.part]
			if hand and spot then
				local s = if hand == "Left" then -1 else 1
				local at = chest.CFrame:PointToObjectSpace(spot.CFrame * c.at)
				reach(m, p, hand, at + (if at.Magnitude > 0.1 then at.Unit * 0.14 else ZERO), q, V(s, if c.part == "Head" then -0.2 else -0.8, -0.1))
			end
		end
	end

	-- nothing under its feet: the arms go round, the legs run on air
	local falls = clamp((-root.AssemblyLinearVelocity.Y - 15) / 20, 0, 1)
	m.air += (falls - m.air) * min(1, dt * 11)
	if m.air > 0.02 and f.state == "stand" then
		local q, wheel = m.air, now * 11 + m.seed
		for _, h in { "Left", "Right" } do
			local x = if h == "Left" then -1 else 1
			if if h == "Left" then f.leftArm else f.rightArm then
				put(p, h .. "Shoulder", A(1.9 + 0.7 * sin(wheel + x), 0, (0.85 + 0.35 * cos(wheel + x)) * x), q)
				put(p, h .. "Elbow", A(0.6 + 0.3 * cos(wheel * 0.8 + x), 0, 0), q)
			end
			put(p, h .. "Hip", A(0.45 + 0.4 * sin(wheel * 0.8 + x * 1.5), 0, 0.08 * x), q)
			put(p, h .. "Knee", A(-0.75 + 0.35 * sin(wheel * 0.8 + x * 1.5 + 1), 0, 0), q)
		end
		add(p, "Neck", A(-0.35 * q, 0, 0))
	end

	shakes(m, p, dt)
	local sh = m.shake.Root
	if sh and sh.a.Magnitude > 1e-3 then
		tilt = tilt * CFrame.fromAxisAngle(sh.a, min(sh.a.Magnitude, SPRING.Root[3]))
	end
	-- the pelvis tips over legs that stay under it
	local at, turn = g.root, g.rootRot
	p.Root = CFrame.new(at[1], at[2], at[3]) * (p.Root or ID) * A(turn[1], turn[2] + hipsTurn, turn[3]) * tilt
	local back = tilt:Inverse()
	p.LeftHip = back * p.LeftHip
	p.RightHip = back * p.RightHip

	local up = m.getup
	if up then
		local t = now - up.t0
		if t >= up.dur then
			m.getup = nil
		else
			return rising(m, up, t, p)
		end
	end
	return p
end

-- The server's stride, now and then: this one catches up (or waits) over the next steps.
function Moves.sync(m: Mover, phase: number)
	m.slip = (phase - m.gait.phase + 0.5) % 1 - 0.5
end

function Moves.apply(m: Mover, p: Pose, dt: number)
	for joint, mo in m.motors do
		mo.Transform = p[joint] or ID
	end
	m.was, m.pose, m.step = m.pose, p, dt
end

-- parents before children
local ORDER = { "Root", "Waist", "Neck", "LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist",
	"LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle" }
local FROM = { Root = "HumanoidRootPart", Waist = "LowerTorso", Neck = "UpperTorso" }
for _, s in { "Left", "Right" } do
	FROM[s .. "Shoulder"], FROM[s .. "Elbow"], FROM[s .. "Wrist"] = "UpperTorso", s .. "UpperArm", s .. "LowerArm"
	FROM[s .. "Hip"], FROM[s .. "Knee"], FROM[s .. "Ankle"] = "LowerTorso", s .. "UpperLeg", s .. "LowerLeg"
end

-- where every part is, in the root's space, when the body holds a pose
function Moves.place(m: Mover, p: Pose): { [string]: CFrame }
	local out: { [string]: CFrame } = { HumanoidRootPart = ID }
	for _, joint in ORDER do
		local mo, from = m.motors[joint], out[FROM[joint]]
		if mo and from then
			out[Moves.JOINTS[joint]] = from * mo.C0 * (p[joint] or ID) * mo.C1:Inverse()
		end
	end
	return out
end

-- How fast every part moves because of the last step it took, in the world: { v = studs a second, w = radians a second }.
function Moves.motion(m: Mover): { [string]: { v: Vector3, w: Vector3 } }
	local out = {}
	local now, was, dt = m.pose, m.was, m.step
	if not now or not was or dt <= 0 then
		return out
	end
	local root = m.root.CFrame
	local a, b = Moves.place(m, was), Moves.place(m, now)
	for name, cf in b do
		local from = a[name]
		local axis, angle = (cf.Rotation * from.Rotation:Inverse()):ToAxisAngle()
		local v, w = (cf.Position - from.Position) / dt, axis * (angle / dt)
		out[name] = { v = root:VectorToWorldSpace(if v.Magnitude > 30 then v.Unit * 30 else v),
			w = root:VectorToWorldSpace(if w.Magnitude > 14 then w.Unit * 14 else w) }
	end
	return out
end

return Moves
