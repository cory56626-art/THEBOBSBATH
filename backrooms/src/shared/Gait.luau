--!strict
--!native
-- How people move: an R6 body worked out from one clock.  The clock goes by the ground you cover, and everything follows it: legs, arms, the twist of the
-- chest, the camera in your hands (client Eyes) and the sound of each step (client Feet).
-- R6 arms and legs are one stiff piece each, so a knee that bends is a leg that gets shorter: it slides up into the body, where nobody sees it.
-- All of it is relative to the HumanoidRootPart.  Turning a limb by +x swings it forward.
local Gait = {}
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
Gait.CREEP = 3.4 -- on your knees
Gait.WALK, Gait.RUN = 5, 6.6 -- studs to a step.  The clock (phase, 0 to 1) is two of them: at 0 the right foot comes down, at 0.5 the left

export type State = {
	phase: number, run: number, walk: number, dir: number, roll: number, push: number, tired: number, light: number, pitch: number,
	clock: number, yaw: number?, still: number, foot: number, speed: number, low: number, lean: number, sit: number, -- sit: on a chair
}
export type Pose = { [string]: CFrame }

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- a smooth curve through a few moments of the cycle, going round
local N = 96
local function curve(keys: { { number } }): { number }
	local n, out = #keys, table.create(N + 1, 0)
	local function key(i: number): (number, number)
		local r = (i - 1) // n
		local k = keys[i - r * n]
		return k[1] + r, k[2]
	end
	for s = 0, N do
		local at, i = s / N, 0
		for k = 0, n do
			if key(k) <= at and key(k + 1) > at then i = k break end
		end
		local t0, v0 = key(i - 1)
		local t1, v1 = key(i)
		local t2, v2 = key(i + 1)
		local t3, v3 = key(i + 2)
		local h = t2 - t1
		local a, b = (v2 - v0) / (t2 - t0) * h, (v3 - v1) / (t3 - t1) * h
		local u = (at - t1) / h
		out[s + 1] = (2 * u ^ 3 - 3 * u ^ 2 + 1) * v1 + (u ^ 3 - 2 * u ^ 2 + u) * a + (3 * u ^ 2 - 2 * u ^ 3) * v2 + (u ^ 3 - u ^ 2) * b
	end
	return out
end
local function read(c: { number }, at: number): number
	local f = at % 1 * N
	local i = math.floor(f)
	return c[i + 1] + (c[i + 2] - c[i + 1]) * (f - i)
end
-- the right leg and the right arm; the left ones do the same half a cycle later.  Degrees, and studs for what the knee takes off
local RUN_LEG = curve({ { 0, 31 }, { 0.09, 17 }, { 0.2, -9 }, { 0.34, -43 }, { 0.43, -57 }, { 0.53, -50 }, { 0.65, -8 }, { 0.77, 38 }, { 0.87, 55 }, { 0.95, 44 } })
local RUN_KNEE = curve({ { 0, 0 }, { 0.3, 0 }, { 0.43, 0.08 }, { 0.54, 0.55 }, { 0.66, 0.78 }, { 0.78, 0.5 }, { 0.89, 0.14 }, { 0.96, 0 } })
local RUN_ARM = curve({ { 0.03, -58 }, { 0.12, -64 }, { 0.25, -38 }, { 0.38, 24 }, { 0.5, 74 }, { 0.58, 84 }, { 0.67, 70 }, { 0.8, 12 }, { 0.92, -38 } })
local WALK_LEG = curve({ { 0, 25 }, { 0.12, 17 }, { 0.26, 3 }, { 0.4, -12 }, { 0.52, -23 }, { 0.6, -25 }, { 0.7, -9 }, { 0.81, 13 }, { 0.91, 26 } })
local WALK_KNEE = curve({ { 0, 0 }, { 0.48, 0 }, { 0.6, 0.06 }, { 0.71, 0.2 }, { 0.82, 0.14 }, { 0.92, 0.03 } })
local WALK_ARM = curve({ { 0.04, -19 }, { 0.28, 1 }, { 0.54, 24 }, { 0.79, 4 } })

function Gait.new(): State
	return { phase = 0.3, run = 0, walk = 0, dir = 0, roll = 0, push = 0, tired = 0, light = 0, pitch = 0, clock = math.random() * 20, yaw = nil, still = 9, foot = -1, speed = 0, low = 0, lean = 0, sit = 0 }
end

-- once a frame.  ahead, side: how fast you go, forward and to the right, in studs a second.  yaw: which way you look.
-- Says which foot has just come down: 1 the right one, -1 the left one, 0 none
function Gait.step(s: State, dt: number, ahead: number, side: number, yaw: number): number
	local speed = math.sqrt(ahead * ahead + side * side)
	local run = ss((speed - 14) / 5)
	local walk = ss(speed / 4) * (1 - run)
	local quick = 1 - math.exp(-dt * 9)
	s.speed = speed
	s.push += ((speed > 1 and run - s.run or -s.run * 0.7) - s.push) * (1 - math.exp(-dt * 12)) -- getting up to speed you lean into it, stopping you lean back
	s.run += (run - s.run) * quick
	s.walk += (walk - s.walk) * quick
	s.clock += dt * (1 + 1.6 * s.tired)
	if speed > 1.2 then
		local d = (math.atan2(side, ahead) - s.dir + pi) % (2 * pi) - pi
		s.dir = (s.dir + d * (1 - math.exp(-dt * 10)) + pi) % (2 * pi) - pi
	end
	local was = s.yaw or yaw
	local turned = (yaw - was + pi) % (2 * pi) - pi
	s.yaw = yaw
	local bank = dt > 0 and math.clamp(turned / dt * speed * 0.0022, -0.16, 0.16) or 0
	s.roll += (bank - s.roll) * (1 - math.exp(-dt * 6))
	if speed < 1.2 then
		s.still += dt
		return 0
	end
	if s.still > 0.25 then s.phase = s.foot == 1 and 0.28 or 0.78 end -- off again with the other foot, and soon
	s.still = 0
	local before = s.phase
	s.phase += math.min(speed * dt / (2 * (Gait.WALK + (Gait.RUN - Gait.WALK) * s.run + (Gait.CREEP - Gait.WALK) * s.low)), 0.45)
	local down = 0
	if before < 0.5 and s.phase >= 0.5 then down = -1 end
	if s.phase >= 1 then
		s.phase -= 1
		down = 1
	end
	if down ~= 0 then s.foot = down end
	return down
end

local FLOOR = -3 -- below the middle of you
-- what an R6 body looks like at this moment
function Gait.pose(s: State): Pose
	local run, walk, phase = s.run, s.walk, s.phase
	local idle = math.max(0, 1 - run - walk)
	local turn = 2 * pi * phase
	local ahead = cos(s.dir) -- 1 forward, 0 sideways, -1 backwards
	-- breathing, more of it when you are out of breath, and your weight going from one foot to the other now and then
	local breath = sin(s.clock * 1.7) * (1 + 3.4 * s.tired)
	local sway = math.noise(s.clock * 0.17, 3.7) * idle
	local torchy = s.light
	local sit = ss(s.sit)
	local low = ss(s.low) * (1 - sit)
	local going = math.min(1, walk + run)

	-- THE BODY.  Low as the weight comes down on a foot, high between the steps; walking it is the other way round
	local high = run * (-0.13 - 0.13 * cos(2 * turn - 1.3)) + walk * (-0.05 - 0.045 * cos(2 * turn)) + idle * (-0.02 + 0.012 * breath) - 0.1 * s.tired * (1 - run)
	local lean = run * (13 + 2.5 * cos(2 * turn - 0.6)) + walk * 3 + 9 * s.push + 9 * s.tired * (1 - 0.6 * run) + 0.9 * breath * (idle + 0.3)
	if ahead < 0 then lean *= 1 + 0.5 * ahead end
	local twist = -(run * 27 * cos(turn - 0.35) + walk * 7 * cos(turn - 0.25)) * (0.35 + 0.65 * math.abs(ahead)) * (1 - 0.45 * torchy)
	twist -= 14 * sin(2 * s.dir) * (run + walk) -- going at an angle your hips go with your legs
	-- ON YOUR KNEES: one foot in front of you and one behind, bent forward over them, and a little up and down as they change places
	high += (-0.93 - 0.04 * going * cos(2 * turn) - high) * low
	lean += (41 + 1.2 * breath + 2 * going * cos(2 * turn) - lean) * low
	-- ON A CHAIR: leaning back a little, legs out in front of you, hands in your lap
	high += (-0.3 + 0.012 * breath - high) * sit
	lean += (-5 + 0.8 * breath - lean) * sit
	local over = sin(turn + 0.6) -- over the foot you stand on
	local tip = -(run * 3.6 + walk * 1.6) * over + 2.2 * sway - 17 * s.lean
	local chest = CFrame.new((run * 0.07 + walk * 0.05) * over + 0.12 * sway, high, 0.1 * run)
		* CFrame.new(0, -1, 0)
		* CFrame.Angles(0, 0, rad(tip) + s.roll)
		* CFrame.Angles(0, -s.dir, 0) * CFrame.Angles(-rad(lean), 0, 0) * CFrame.Angles(0, s.dir, 0)
		* CFrame.Angles(0, rad(twist), 0)
		* CFrame.new(0, 1, 0)
	local pose: Pose = { Torso = chest }

	-- THE HEAD stays level and looks where you look, however much the rest goes round
	local _, flat = chest:ToOrientation()
	local neck = chest * Vector3.new(0, 1, 0)
	pose.Head = CFrame.new(neck) * CFrame.Angles(0, flat * 0.12, rad(tip) * 0.3) * CFrame.Angles(math.clamp(s.pitch, -1, 1) * 0.75 - rad(lean) * 0.22, 0, 0) * CFrame.new(0, 0.5, 0)

	for side = -1, 1, 2 do
		local at = side == 1 and phase or phase + 0.5
		-- LEGS swing the way you go, sideways and backwards too
		local swing = run * read(RUN_LEG, at) * (0.72 + 0.28 * ahead * ahead) + walk * read(WALK_LEG, at)
		local knee = run * read(RUN_KNEE, at) + walk * read(WALK_KNEE, at)
		local hip = chest * Vector3.new(0.5 * side, -1, 0)
		local leg = CFrame.Angles(0, -s.dir, 0) * CFrame.Angles(rad(swing), 0, 0) * CFrame.Angles(0, s.dir + rad(twist) * 0.35, 0)
		if low > 0 then
			-- the same legs, further apart and slower.  Standing still, the right one is in front
			local wide = going * (38 * cos(2 * pi * at) - 4) + (1 - going) * (side == 1 and 44 or -47)
			leg = leg:Lerp(CFrame.Angles(0, -s.dir, 0) * CFrame.Angles(rad(wide), 0, 0) * CFrame.Angles(0, s.dir, 0) * CFrame.Angles(0, 0, rad(4 * side)), low)
			knee = knee * (1 - low) + low * going * (sin(2 * pi * at) < 0 and 0.35 * -sin(2 * pi * at) or 0)
		end
		if sit > 0 then
			leg = leg:Lerp(CFrame.Angles(rad(84), 0, 0) * CFrame.Angles(0, 0, rad(3 * side)), sit)
			knee *= 1 - sit
		elseif idle * (1 - low) > 0 then
			-- standing, each foot stays where it is on the floor and the leg goes from there to the hip
			local foot = Vector3.new(0.56 * side, FLOOR, side == 1 and 0.1 or -0.1)
			local d = hip - foot
			leg = leg:Lerp(CFrame.Angles(math.atan2(d.Z, d.Y), rad(-5 * side), 0) * CFrame.Angles(0, 0, -math.atan2(d.X, d.Y)), idle * (1 - low))
		end
		-- a foot never goes through the floor: the knee gives instead
		local under = math.huge
		for k = -0.5, 0.5, 1 do
			under = math.min(under, hip.Y + (leg * Vector3.new(0, -2, k)).Y)
		end
		if under < FLOOR then knee = math.max(knee, (FLOOR - under) / math.max(0.4, leg.UpVector.Y)) end
		pose[side == 1 and "Right Leg" or "Left Leg"] = CFrame.new(hip) * leg * CFrame.new(0, math.min(knee, 1.2) - 1, 0)

		-- ARMS swing from the shoulder against the legs: across you in front, out behind
		local s_ = run * read(RUN_ARM, at) + walk * read(WALK_ARM, at)
		s_ *= 0.25 + 0.75 * math.abs(ahead)
		local fore = ss((s_ + 10) / 90)
		local inward = run * (-7 + 34 * fore) + walk * 5 * fore
		local out = 3 + 3.5 * run + 1.5 * s.tired + (idle + 0.4 * walk) * (1 + 0.8 * breath)
		-- bent over, your hands hang in front of your knees
		s_ += (16 + 9 * going * cos(2 * pi * at + pi) - s_) * low
		s_ += (34 - s_) * sit
		inward += (16 - inward) * sit
		local arm = CFrame.Angles(0, rad(inward) * side, 0) * CFrame.Angles(rad(s_ + 5 * idle + 7 * s.tired * idle + lean * 0.5), 0, 0) * CFrame.Angles(0, 0, rad(out) * side)
		local whole = chest * CFrame.new(1.5 * side, 0.5, 0) * arm * CFrame.new(0, -0.5, 0)
		if side == 1 and torchy > 0 then
			-- holding a light: the arm points where you look, and only rocks a little
			local shoulder = chest * Vector3.new(1.45, 0.45, 0)
			local rock = run * 4 * sin(2 * turn) + walk * 1.5 * sin(2 * turn)
			local held = CFrame.new(shoulder) * CFrame.Angles(0, rad(7), 0) * CFrame.Angles(rad(90 + rock) + math.clamp(s.pitch, -1.2, 1), 0, 0) * CFrame.new(0, -0.5, 0)
			whole = whole:Lerp(held, torchy)
		end
		pose[side == 1 and "Right Arm" or "Left Arm"] = whole
	end
	return pose
end
return Gait
