--!strict
-- How a standing dummy walks, runs, limps and stands: from measured human movement, not made-up sine waves.
-- The legs follow normative gait data (walking after Winter's lab measurements, running after Novacheck's): joint
-- angles every 10% of a stride, with 0 = that leg's heel strike, joined by a smooth loop (periodic Catmull-Rom).
-- Hip angles are the thigh against the vertical (the lab's pelvic tilt taken out), so the feet land under the body.
-- On top of the legs: the pelvis turns, tips and shifts over the standing foot; the chest turns against it; the arms
-- swing against the legs, a beat late; the head stays level and looks ahead; and the body sinks exactly as much as
-- the legs need for the lower foot to stay on the floor (no floating, no sinking). The stride is as long as the speed
-- needs, so a planted foot doesn't slide.
-- A limp: the bad leg's time on the ground is squeezed into a short, painful moment (the good leg rushes through its
-- swing), its knee stays stiff, the foot drags and swings out, and the body dips and leans over it.
-- Standing still: the weight moves from one leg to the other now and then, the chest breathes (faster when hurt).
-- Stepping back is the same stride played backwards (as people really do it), with shorter, quicker steps.
-- Pure maths (no Roblox types): Moves turns the angles into Motor6D transforms; tests/gait.test.luau checks it.
--   local s = Gait.state(seed)
--   Gait.advance(s, dt, speed, limp, back) the stride moves on by how far it went (back: it's going backwards)
--   local pose = Gait.pose(s, now, { limp = "Left"|"Right"|nil, hurt = 0..1 })
--     pose.joints[name] = { x, y, z }     radians, Transform convention (CFrame.Angles(x, y, z)):
--                                          +x swings a thigh or arm forward, bends an elbow, tips the chest or head back,
--                                          and lifts the toes; knees bend with -x
--     pose.root = { x, y, z }             studs: how far the pelvis moves from where it stands
--     pose.rootRot = { x, y, z }          radians: how the pelvis turns and tips

local Gait = {}

local rad = math.rad
local TAU = math.pi * 2

-- thigh and shin, joint to joint (the characters' own: tools/dummies/rig.py)
Gait.THIGH = 1.151
Gait.SHIN = 1.179

-- degrees at 0, 10, ... 90% of the stride (100% = 0%)
local WALK = {
	hip = { 20, 17, 9, 0, -8, -19, -13, 2, 16, 22 },
	knee = { 5, 17, 15, 8, 5, 12, 38, 60, 40, 12 },
	ankle = { 0, -6, 2, 7, 10, 6, -15, -8, 0, 2 },
	toeOff = 0.6, -- the foot leaves the floor
}
local RUN = {
	hip = { 23, 18, 6, -7, -20, -12, 8, 26, 33, 30 },
	knee = { 20, 38, 30, 20, 18, 55, 90, 100, 75, 35 },
	ankle = { 0, 15, 18, 5, -20, -15, -5, 5, 8, 5 },
	toeOff = 0.4,
}
Gait.WALK = WALK
Gait.RUN = RUN

-- a smooth loop through evenly spaced samples
function Gait.sample(c: { number }, phase: number): number
	local n = #c
	local x = (phase % 1) * n
	local i = math.floor(x)
	local t = x - i
	local p0 = c[(i - 1) % n + 1]
	local p1 = c[i % n + 1]
	local p2 = c[(i + 1) % n + 1]
	local p3 = c[(i + 2) % n + 1]
	return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
		+ (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t)
end
local sample = Gait.sample

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the leg's angles (radians) at a phase: hip (thigh from vertical, + forward), knee (+ bent), ankle (+ toes up)
function Gait.leg(phase: number, run: number, amp: number): (number, number, number)
	local h = lerp(sample(WALK.hip, phase), sample(RUN.hip, phase), run)
	local k = lerp(sample(WALK.knee, phase), sample(RUN.knee, phase), run)
	local a = lerp(sample(WALK.ankle, phase), sample(RUN.ankle, phase), run)
	-- a smaller (or bigger) stride: the same shape, scaled toward standing straight
	local ka = math.min(amp, 1.25)
	return rad(h * amp), rad(math.max(2, k * ka)), rad(a * math.min(amp, 1))
end

-- where the ankle is from the hip: forward (+) and down (+), for a hip and knee angle
function Gait.foot(h: number, k: number): (number, number)
	local shin = h - k
	return Gait.THIGH * math.sin(h) + Gait.SHIN * math.sin(shin), Gait.THIGH * math.cos(h) + Gait.SHIN * math.cos(shin)
end

-- how far the planted foot sweeps back under the body between heel strike and toe off
local function sweep(run: number, amp: number): number
	local toeOff = lerp(WALK.toeOff, RUN.toeOff, run)
	local h0, k0 = Gait.leg(0.02, run, amp)
	local h1, k1 = Gait.leg(toeOff - 0.02, run, amp)
	local x0 = Gait.foot(h0, k0)
	local x1 = Gait.foot(h1, k1)
	return x0 - x1
end

-- strides per second at a speed (studs/s): a walk speeds up mostly by longer strides, a run by both
function Gait.cadence(speed: number, run: number): number
	local walk = 0.55 + 0.14 * speed
	local runF = 1.45 + 0.025 * speed
	return lerp(math.min(walk, 1.75), runF, run)
end

-- how much running there is in a speed (0 = walking, 1 = running)
function Gait.runBlend(speed: number): number
	return smooth((speed - 8.5) / 3.5)
end

-- the stride scale whose planted foot travels exactly as far as the body does while it's down
function Gait.ampFor(speed: number, run: number): number
	if speed < 0.05 then
		return 0
	end
	local f = Gait.cadence(speed, run)
	local stance = lerp(WALK.toeOff, RUN.toeOff, run) - 0.04
	local need = speed / f * stance
	local lo, hi = 0.05, 1.8
	for _ = 1, 14 do
		local mid = (lo + hi) * 0.5
		if sweep(run, mid) < need then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) * 0.5
end

export type State = {
	phase: number, -- strides, 0..1 (the right leg's heel strike at 0)
	speed: number, -- smoothed studs/s
	amp: number, -- smoothed stride scale
	move: number, -- 0 standing .. 1 moving
	run: number,
	ampSpeed: number,
	ampCache: number,
	seed: number,
}

function Gait.state(seed: number?): State
	return { phase = 0, speed = 0, amp = 0, move = 0, run = 0, ampSpeed = -1, ampCache = 0, seed = seed or 0 }
end

-- the bad leg's stance squeezed into this much of the stride
local LIMP_STANCE = 0.36
local function warp(t: number): number
	t = t % 1
	if t < LIMP_STANCE then
		return t * WALK.toeOff / LIMP_STANCE
	end
	return WALK.toeOff + (t - LIMP_STANCE) * (1 - WALK.toeOff) / (1 - LIMP_STANCE)
end
Gait.warp = warp
Gait.LIMP_STANCE = LIMP_STANCE

function Gait.advance(s: State, dt: number, speed: number, limp: string?, back: boolean?)
	-- (a shove is quick: the feet have to be there at once)
	s.speed += (speed - s.speed) * math.min(1, dt * (if speed > s.speed + 3 then 16 else 7))
	local v = s.speed
	local runTarget = if limp or back then 0 else Gait.runBlend(v)
	s.run += (runTarget - s.run) * math.min(1, dt * 4)
	if math.abs(v - s.ampSpeed) > 0.2 then
		s.ampSpeed = v
		s.ampCache = Gait.ampFor(v, s.run)
	end
	local ampTarget = if limp then math.min(s.ampCache, 0.85) else s.ampCache
	s.amp += (ampTarget - s.amp) * math.min(1, dt * 6)
	s.move += ((if v > 0.6 then 1 else 0) - s.move) * math.min(1, dt * (if v > 0.6 then 5 else 3))
	local f = Gait.cadence(v, s.run) * (if limp then 0.8 else 1)
	if v > 0.3 then
		s.phase = (s.phase + (if back then -f else f) * dt) % 1
	end
end

export type Pose = {
	joints: { [string]: { number } },
	root: { number },
	rootRot: { number },
}

local function v3(x: number, y: number, z: number): { number }
	return { x, y, z }
end

function Gait.pose(s: State, now: number, opts: { limp: string?, hurt: number? }?): Pose
	local limp = opts and opts.limp
	local hurt = math.clamp(opts and opts.hurt or 0, 0, 1)
	local amp, run, move = s.amp, s.run, s.move
	local j: { [string]: { number } } = {}
	-- legs: each at its own point in the stride
	local phR, phL = s.phase, s.phase + 0.5
	local limpT = s.phase
	if limp == "Left" then
		phL = warp(limpT)
		phR = phL + 0.5
	elseif limp == "Right" then
		phR = warp(limpT)
		phL = phR + 0.5
	end
	local hR, kR, aR = Gait.leg(phR, run, amp)
	local hL, kL, aL = Gait.leg(phL, run, amp)
	local abR, abL = 0, 0 -- hip out to the side (+ = away from the body)
	local function stiff(h: number, k: number, a: number, ph: number): (number, number, number, number)
		-- the broken leg: knee barely bends, the toes drag, it swings out to clear the floor
		local swing = if (ph % 1) > WALK.toeOff then math.sin(((ph % 1) - WALK.toeOff) / (1 - WALK.toeOff) * math.pi) else 0
		return h * 0.75, rad(4) + (k - rad(4)) * 0.25, a * 0.3 - rad(10), rad(11) * swing
	end
	if limp == "Left" then
		hL, kL, aL, abL = stiff(hL, kL, aL, phL)
	elseif limp == "Right" then
		hR, kR, aR, abR = stiff(hR, kR, aR, phR)
	end
	-- the body sinks until the lower foot is on the floor
	local _, dR = Gait.foot(hR, kR)
	local _, dL = Gait.foot(hL, kL)
	local full = Gait.THIGH + Gait.SHIN
	local sink = math.max(dR, dL) - full
	-- a run leaves the floor between steps
	local flight = run * 0.22 * math.max(0, math.sin(TAU * 2 * (s.phase - 0.32)))
	local yaw = rad(5) * amp * math.cos(TAU * phR) * (1 - 0.4 * run)
	local tip = rad(4) * amp * math.sin(TAU * phR) * (1 - 0.5 * run)
	local shift = 0.07 * amp * math.sin(TAU * phR) * (1 - 0.6 * run)
	local dip, lurch, twitch = 0, 0, 0
	if limp then
		-- weight on the bad leg: it hurts, the body drops and leans over it
		local t = limpT % 1
		local on = if t < LIMP_STANCE then math.sin(t / LIMP_STANCE * math.pi) else 0
		dip = -0.14 * on * math.min(amp * 1.5, 1)
		lurch = (if limp == "Left" then 1 else -1) * rad(12) * on * math.min(amp * 1.5, 1)
		twitch = math.exp(-t * 18) * math.min(amp * 2, 1)
	end

	-- standing still: the weight on one leg, then the other; the chest breathes
	local idle = 1 - move
	local w = math.sin(now * 0.33 + s.seed) + 0.35 * math.sin(now * 0.71 + s.seed * 1.7)
	local lean = math.clamp(w * 1.6, -1, 1) -- -1 on the left leg, +1 on the right
	local breatheRate = if hurt > 0.3 then 0.55 else 0.24
	local breathe = math.sin(TAU * breatheRate * now + s.seed) * (0.022 + 0.03 * hurt)
	if idle > 0 then
		local onRight = math.max(0, lean)
		local onLeft = math.max(0, -lean)
		-- the resting leg bends at the knee, its hip forward a touch
		hR += rad(4) * onLeft * idle
		kR += rad(10) * onLeft * idle
		aR -= rad(4) * onLeft * idle
		hL += rad(4) * onRight * idle
		kL += rad(10) * onRight * idle
		aL -= rad(4) * onRight * idle
		shift += 0.09 * lean * idle
		tip += rad(3.5) * lean * idle
		sink -= 0.03 * idle * math.abs(lean)
	end

	j.RightHip = v3(hR, 0, abR)
	j.LeftHip = v3(hL, 0, -abL)
	j.RightKnee = v3(-kR, 0, 0)
	j.LeftKnee = v3(-kL, 0, 0)
	j.RightAnkle = v3(aR, 0, -abR * 0.5)
	j.LeftAnkle = v3(aL, 0, abL * 0.5)

	-- chest against the pelvis; leaning into a run, bent over when hurt
	local fwd = rad(3) + rad(9) * run + rad(16) * hurt
	local sway = math.sin(now * 0.8 + s.seed) * rad(0.8) * idle
	local chestYaw = -yaw * 1.5
	j.Waist = v3(-fwd + breathe + sway - twitch * rad(6), chestYaw, -tip * 0.7 + lurch)
	-- the head: level, looking ahead (DummyAnim adds where it looks)
	j.Neck = v3(fwd * 0.55 - breathe * 0.6 + twitch * rad(10) - rad(6) * hurt, -(yaw + chestYaw), (tip * 0.7 - lurch) * 0.8)

	-- arms: each against the other side's leg, a beat late; more and bent harder in a run
	local gain = lerp(0.55, 0.85, run)
	local hLlag = Gait.leg(phL - 0.05, run, amp)
	local hRlag = Gait.leg(phR - 0.05, run, amp)
	local out = rad(6) + rad(7) * run
	local elbowBase = lerp(rad(16), rad(85), run)
	local rSwing = hLlag * gain * move
	local lSwing = hRlag * gain * move
	local limpOut = if limp then rad(14) * move else 0
	local breathArm = breathe * 0.4
	j.RightShoulder = v3(rSwing + rad(3) * idle + breathArm, 0, out + (if limp == "Right" then limpOut else 0))
	j.LeftShoulder = v3(lSwing + rad(3) * idle + breathArm, 0, -out - (if limp == "Left" then limpOut else 0))
	j.RightElbow = v3(elbowBase + math.max(0, rSwing) * 0.5 + rad(3) * idle, 0, 0)
	j.LeftElbow = v3(elbowBase + math.max(0, lSwing) * 0.5 + rad(3) * idle, 0, 0)
	j.RightWrist = v3(rad(4), 0, 0)
	j.LeftWrist = v3(rad(4), 0, 0)

	return {
		joints = j,
		root = v3(shift, sink + flight + dip, 0),
		rootRot = v3(-rad(2) * run, yaw, tip),
	}
end

return Gait
