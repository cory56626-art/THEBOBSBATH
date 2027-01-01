--!strict
--!native
-- The Familiar: somebody you know, who isn't.  What an ordinary R6 body looks like once it has stopped pretending, worked out the way Gait works out yours: the same
-- face and the same clothes on arms and legs that are far too long.  And the times of the end, so every screen and the server agree on them.
local Place = require(script.Parent.Place)
local Tall = {}
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
Tall.LEG, Tall.ARM, Tall.BODY = 5, 6.4, 2.9 -- studs.  Yours are 2
Tall.STEP = 8.4 -- studs to a step
Tall.TURN = 1.3 -- seconds from looking like your friend to this
Tall.BACK = 1.1 -- and back again
Tall.RUN = 23 -- studs a second: your own run, and not a bit less
Tall.STAND = 5.2 -- how far from you it stands when it has you
-- the end, and there is hardly anything of it: its hands are at your head, and it is turned round.  No signal.  It lets go of you; the next tape
Tall.SNAP, Tall.OFF, Tall.LET, Tall.DONE = 0.1, 0.36, 0.42, 2.5
local FLOOR = -3
export type State = { phase: number, run: number, foot: number }
export type Look = { grown: number, bow: number, reach: number, tilt: number, yaw: number, pitch: number, aim: Vector3?, fold: number?, grope: number? }

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
Tall.ss = ss
-- not smoothly but in hitches, like something that is being pulled
local function hitch(x: number, n: number): number
	x = math.clamp(x, 0, 1) * n
	local i = math.min(math.floor(x), n - 1)
	return (i + ss((x - i) * 2.4)) / n
end
Tall.hitch = hitch

function Tall.new(): State return { phase = 0.25, run = 0, foot = -1 } end
-- once a frame.  Which foot has just come down: 1, -1, or 0
function Tall.step(s: State, dt: number, speed: number): number
	s.run += (ss(speed / 9) - s.run) * (1 - math.exp(-dt * 8))
	if speed < 1 then return 0 end
	local before = s.phase
	s.phase += math.min(speed * dt / (2 * Tall.STEP), 0.4)
	if s.phase >= 1 then
		s.phase -= 1
		s.foot = 1
		return 1
	end
	if before < 0.5 and s.phase >= 0.5 then
		s.foot = -1
		return -1
	end
	return 0
end

-- stiff: back along the floor at one speed, and forward in one swing
local function swing(at: number): (number, number)
	at %= 1
	if at < 0.5 then return 40 - 160 * at, 0 end
	return -40 + 80 * ss((at - 0.5) * 2), sin((at - 0.5) * 2 * pi)
end

-- grown: 0 an ordinary body, 1 all of it.  bow: 1 with its legs apart and its face in front of yours.  reach: 1 its arms go to aim (from the middle of it, where your head is).
-- fold: 1 it is down on the floor, flat enough to look into a hole there (Nooks), legs out behind it and its arms spread.  grope: one arm goes in, at aim but never as far as that.
-- tilt: its head, over to the side.  yaw, pitch: which way it looks, from straight ahead.  All of it from the HumanoidRootPart, which stays at the height of yours
function Tall.pose(s: State, l: Look): ({ [string]: CFrame }, { [string]: Vector3 })
	local legs, arms, body = hitch(l.grown / 0.62, 3), hitch((l.grown - 0.22) / 0.66, 3), hitch((l.grown - 0.5) / 0.5, 2)
	local L, A, B = 2 + (Tall.LEG - 2) * legs, 2 + (Tall.ARM - 2) * arms, 2 + (Tall.BODY - 2) * body
	local thin, bony, narrow = 1 - 0.2 * legs, 1 - 0.3 * arms, 2 - 0.2 * body
	local run, turn = s.run, 2 * pi * s.phase
	local right, liftR = swing(s.phase)
	local left, liftL = swing(s.phase + 0.5)
	local stands = s.phase < 0.5 and right or left
	local fold, grope = l.fold or 0, l.grope or 0
	local back = 64 * fold -- its legs, out behind it
	local apart = rad(3 + 47 * l.bow + 19 * fold)
	local hip = FLOOR + L * cos(apart) * (1 + (cos(rad(stands)) - 1) * run) * cos(rad(back))
	local bend = (3 + 5 * body) * (1 - l.bow) + (24 + 5 * cos(2 * turn)) * run * body + 70 * l.bow + 82 * fold
	local roll = -5 * run * sin(turn + 0.5)
	local chest = CFrame.new(0, hip, 0) * CFrame.Angles(0, rad(-9 * run * cos(turn)), rad(roll)) * CFrame.Angles(-rad(bend), 0, 0) * CFrame.new(0, B / 2, 0)
	local pose: { [string]: CFrame } = { Torso = chest }
	local size: { [string]: Vector3 } = { Torso = Vector3.new(narrow, B, 1 - 0.1 * body) }

	-- the head stays level and never leaves you, whatever the rest does
	local neck = chest * Vector3.new(0, B / 2, 0)
	pose.Head = CFrame.new(neck) * CFrame.Angles(0, l.yaw, 0) * CFrame.Angles(l.pitch, 0, 0) * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, l.tilt)

	for side = -1, 1, 2 do
		local deg, lift = side == 1 and right or left, side == 1 and liftR or liftL
		local hang = chest * Vector3.new(0.5 * side * narrow / 2, -B / 2, 0)
		local leg = CFrame.Angles(0, 0, apart * side) * CFrame.Angles(rad(deg * run - back), 0, 0)
		-- the foot never goes through the floor: what is too much goes up into the body
		local most = (hang.Y - FLOOR) / math.max(0.3, leg.UpVector.Y)
		local up = math.max(lift * 1.1 * run, L - most)
		pose[side == 1 and "Right Leg" or "Left Leg"] = CFrame.new(hang) * leg * CFrame.new(0, up - L / 2, 0)
		size[side == 1 and "Right Leg" or "Left Leg"] = Vector3.new(thin, L, thin)

		local from = chest * Vector3.new(side * (narrow / 2 + bony / 2), B / 2 - 0.35, 0)
		-- hanging, they come after the rest of it; and they drag behind when there is no room for them
		local way = -12 * run + 24 * run * cos(turn + (side == 1 and pi or 0) - 0.7) + 3
		local room = math.clamp((from.Y - FLOOR - 0.06) / (A - 0.3), 0, 1)
		if cos(rad(way)) > room then way = -math.deg(math.acos(room)) end
		local arm = CFrame.Angles(rad(way), 0, 0) * CFrame.Angles(0, 0, rad(2 * side))
		-- folded up, its hands are on the floor to both sides of it, like a spider's
		if fold > 0 then arm = arm:Lerp(CFrame.Angles(0, rad(14 * side), 0) * CFrame.Angles(0, 0, math.acos(math.clamp(room, 0, 0.98)) * side), fold) end
		if l.reach > 0 then
			local to = (l.aim or Vector3.new(0, 1.5, -6)) + Vector3.new(1.05 * side, -0.25, 0)
			local up_ = (from - to).Unit
			local out = Vector3.xAxis
			out = (out - up_ * out:Dot(up_)).Unit
			arm = arm:Lerp(CFrame.fromMatrix(Vector3.zero, out, up_), ss(l.reach))
		end
		local out_ = 0
		if grope > 0 and side == 1 then
			-- as far as it can reach, and a bit less than that.  The rest of the arm is behind it
			-- next to you, low: its face is behind it, and you see both
			local to = (l.aim or Vector3.new(0, -0.4, -8)) + Vector3.new(1.1 + 0.35 * cos(grope * 9), -1.15, 0)
			local up_ = (from - to).Unit
			local x_ = Vector3.xAxis
			x_ = (x_ - up_ * x_:Dot(up_)).Unit
			arm = arm:Lerp(CFrame.fromMatrix(Vector3.zero, x_, up_), ss(grope))
			out_ = math.max(0, A - 0.3 - ((from - to).Magnitude - 1.5)) * ss(grope) + 2.4 * (1 - ss(grope)) * fold
		end
		pose[side == 1 and "Right Arm" or "Left Arm"] = CFrame.new(from) * arm * CFrame.new(0, 0.3 - A / 2 + out_, 0)
		size[side == 1 and "Right Arm" or "Left Arm"] = Vector3.new(bony, A, bony)
	end
	return pose, size
end

-- where it stands when it has reached somebody at px, pz coming from hx, hz: as straight on as it can.  x, z, yaw
function Tall.spot(px: number, pz: number, hx: number, hz: number): (number, number, number)
	local dx, dz = px - hx, pz - hz
	local yaw = math.atan2(-dx, -dz)
	local best, x, z, a = -math.huge, px + sin(yaw) * 2.5, pz + cos(yaw) * 2.5, yaw
	for i = 0, 23 do
		local way = yaw + (i % 2 == 0 and 1 or -1) * math.ceil(i / 2) * rad(15)
		local ux, uz = sin(way), cos(way)
		local sx, sz = px + ux * Tall.STAND, pz + uz * Tall.STAND
		if Place.wet(sx, sz) or not Place.clear(px, pz, sx, sz, 0.9) then continue end
		local score = -math.ceil(i / 2)
		if score > best then best, x, z, a = score, sx, sz, way end
	end
	return x, z, a
end
-- the rest of you, u seconds after the touch: the middle of it, how far your knees have gone (0 to 1), and how far over you are (1: on your chest)
function Tall.body(at: any, u: number): (CFrame, number, number)
	local t = u - Tall.LET
	local lift = 0.35 * ss(u / 0.08) * (1 - math.clamp(t / 0.1, 0, 1) ^ 2)
	local sink = math.clamp(t / 0.28, 0, 1) ^ 2
	local over = math.clamp((t - 0.22) / 0.32, 0, 1) ^ 2
	local since = t - 0.54
	if since > 0 then over -= 0.05 * math.exp(-since * 9) * math.abs(sin(since * 15)) end
	local hip = 2 - 1.5 * sink + lift
	return CFrame.new(at.px, hip, at.pz) * CFrame.Angles(0, at.yaw + pi, 0) * CFrame.Angles(-pi / 2 * over, 0, 0) * CFrame.new(0, 1, 0), sink, over
end
return Tall
