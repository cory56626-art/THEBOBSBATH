--!strict
--!native
-- What makes him move like a body and not like a machine.  The clips say where every part of him wants to be; here every part has weight:
-- arms, hands and fingers trail behind when he turns and swing on when he stops, he leans into corners, and a foot on the carpet stays where it is.
local Loose = {}
local N = 0
local rest: { CFrame }, parent: { number }, names: { string }, base: CFrame

-- how quickly each part gets where it wants to be (times a second), how soon it settles, how far behind it may get (degrees)
local PARTS: { [string]: { number } } = {
	Waist = { 8, 0.85, 14 }, Chest = { 6.4, 0.75, 18 }, Neck = { 5.6, 0.7, 24 }, Head = { 5, 0.7, 30 },
	UpperArm = { 5.2, 0.6, 34 }, Forearm = { 4.6, 0.55, 40 }, Palm = { 4, 0.5, 46 }, Fingers = { 3.8, 0.45, 44 }, FingerTips = { 3.8, 0.45, 40 },
}
local CARPET: { [string]: number } = { Forearm = 0.42, Palm = 0.3, Fingers = 0.16, FingerTips = 0.1 } -- his hands may brush the carpet, never go under it: how high the far end of each part stays
local FOLLOWS = 0.62 -- how much of the clip's own movement a part keeps up with.  Of his turning it keeps up with none: that is what trails
local HEAVY = 5.5 -- how hard speeding up, stopping and corners throw his parts about
local LEAN = 0.36 -- the furthest he leans into a corner, radians
local FASTEST = 26 -- radians a second; nothing on him flicks
local SLIP = 1.05 -- studs a planted foot may stay behind before it has to give

local soft: { { i: number, k: number, c: number, far: number, along: Vector3, long: number, floor: number?, left: boolean } } = {}
local turn: { CFrame } = {} -- how each part really is turned
local spin: { Vector3 } = {}
local aim: { CFrame } = {}
local world: { CFrame } = {}
local index: { [string]: number } = {}
local legs: { any } = {}
local at, yaw = Vector3.zero, 0
local vel, vel2, acc = Vector3.zero, Vector3.zero, Vector3.zero
local rate, rate2 = 0, 0
local lean, leaning, pitch, pitching = 0, 0, 0, 0
local fresh = true
local weight, swinging = 0, 0
Loose.lean = 0

local function wrap(x: number): number
	return (x + math.pi) % (2 * math.pi) - math.pi
end
local function arc(r: CFrame): Vector3 -- a turn as an arrow: which way, and how far
	local axis, angle = r:ToAxisAngle()
	angle = wrap(angle)
	return axis * angle
end
local function by(v: Vector3): CFrame
	local m = v.Magnitude
	return m < 1e-7 and CFrame.identity or CFrame.fromAxisAngle(v / m, m)
end
local function cut(v: Vector3, m: number): Vector3
	local l = v.Magnitude
	return l > m and v * (m / l) or v
end
local function onto(a: Vector3, b: Vector3): CFrame -- the shortest turn from one direction to another
	local x = a:Cross(b)
	local s = x.Magnitude
	return s < 1e-6 and CFrame.identity or CFrame.fromAxisAngle(x / s, math.atan2(s, a:Dot(b)))
end

function Loose.load(names_: { string }, rest_: { CFrame }, parent_: { number }, base_: CFrame)
	names, rest, parent, base, N = names_, rest_, parent_, base_, #names_
	for i, n in names do index[n] = i end
	local child: { [number]: number } = {}
	for i = 1, N do if not child[parent[i]] then child[parent[i]] = i end end
	for i, n in names do
		local p = PARTS[n:gsub("^Left", ""):gsub("^Right", "")]
		if p then
			local w = p[1] * 2 * math.pi
			local c = child[i]
			local d = c and rest[c].Position or Vector3.new(0, 0.3, 0)
			table.insert(soft, { i = i, k = w * w, c = 2 * p[2] * w, far = math.rad(p[3]), along = d.Magnitude > 1e-3 and d.Unit or Vector3.yAxis, long = d.Magnitude, floor = CARPET[n:gsub("^Left", ""):gsub("^Right", "")], left = n:sub(1, 4) == "Left" })
		end
		turn[i], spin[i], aim[i], world[i] = CFrame.identity, Vector3.zero, CFrame.identity, CFrame.identity
	end
	for _, s in { "Left", "Right" } do
		table.insert(legs, { thigh = index[s .. "Thigh"], shin = index[s .. "Shin"], foot = index[s .. "Foot"], off = Vector3.zero, toe = 0, was = Vector3.zero, faced = 0, down = 0, sole = 0 })
	end
end

function Loose.forget() fresh = true end

local function heading(r: CFrame): number
	local v = r.UpVector -- the bones point along their own length
	return math.atan2(-v.X, -v.Z)
end

-- cf: where he stands.  a: how the clips turn every bone; comes back with the weight in it
-- hold: 0 he is free, 1 every part has to be exactly where the clip says (he has somebody in his hands).  free: ... but his left arm may swing
function Loose.step(dt: number, cf: CFrame, a: { CFrame }, hold: boolean, free: boolean)
	local p = cf.Position
	local _, y = cf:ToOrientation()
	if fresh or dt > 0.25 or (p - at).Magnitude > 4 then
		fresh, at, yaw = true, p, y
		vel, vel2, acc, rate, rate2 = Vector3.zero, Vector3.zero, Vector3.zero, 0, 0
		lean, leaning, pitch, pitching = 0, 0, 0, 0
		weight, swinging = 0, 0
	end
	dt = math.max(dt, 1 / 1000)

	-- how he moves, smoothed twice so that nothing twitches
	local v, r = (p - at) / dt, wrap(y - yaw) / dt
	at, yaw = p, y
	local s1, s2 = 1 - math.exp(-dt / 0.05), 1 - math.exp(-dt / 0.045)
	vel += (v - vel) * s1
	rate += (r - rate) * s1
	local before = vel2
	vel2 += (vel - vel2) * s2
	rate2 += (rate - rate2) * s2
	acc += (cut((vel2 - before) / dt, 130) - acc) * s2
	if fresh then acc = Vector3.zero end
	weight = math.clamp(weight + (hold and -dt / 0.12 or dt / 0.35), 0, 1)
	local w = weight * weight * (3 - 2 * weight)
	swinging = math.max(weight, math.clamp(swinging + (free and dt / 0.3 or -dt / 0.12), 0, 1)) -- the arm that holds nobody
	local other = swinging * swinging * (3 - 2 * swinging)

	-- into the corner, and with his whole body: the hips go over, the feet stay down
	local face = cf.LookVector
	local speed = vel2:Dot(face)
	local want = math.clamp(math.atan(speed * rate2 / 62), -LEAN, LEAN)
	local dive = math.clamp(-acc:Dot(face) / 420, -0.12, 0.12)
	local n = math.clamp(math.ceil(dt * 100), 1, 25)
	local h = dt / n
	for _ = 1, n do
		leaning += ((want - lean) * 190 - leaning * 15.5) * h
		lean += leaning * h
		pitching += ((dive - pitch) * 190 - pitching * 15.5) * h
		pitch += pitching * h
	end
	Loose.lean = lean
	local over = CFrame.new(p) * CFrame.fromAxisAngle(face, -lean * w) * CFrame.fromAxisAngle(cf.RightVector, pitch * w) * CFrame.new(-p)

	-- his feet where the clip puts them, before anything leans
	local ground = cf * base
	for _, l in legs do
		local hip = parent[l.thigh]
		local m = ground * rest[hip] * a[hip] * rest[l.thigh] * a[l.thigh]
		l.knee = m * rest[l.shin] * a[l.shin]
		l.ankle = l.knee * rest[l.foot] * a[l.foot]
	end

	local root = over * ground
	for i = 1, N do
		local up = parent[i]
		local from = (up == 0 and root or world[up]) * rest[i]
		world[i] = from * a[i]
	end
	for _, s in soft do
		local i = s.i
		local much = s.left and other or w
		local up = parent[i]
		local from = (up == 0 and root or world[up]) * rest[i]
		local goal = from * a[i]
		local R = goal.Rotation
		if fresh or much <= 0 then
			turn[i], spin[i], aim[i] = R, Vector3.zero, R
			world[i] = goal
			continue
		end
		local moved = arc(R * aim[i]:Inverse()) / dt
		aim[i] = R
		local lead = cut(moved - Vector3.new(0, rate2, 0), 14) * FOLLOWS
		local push = (R * s.along):Cross(-acc) * HEAVY
		local q, o = turn[i], spin[i]
		for _ = 1, n do
			o += (arc(R * q:Inverse()) * s.k - (o - lead) * s.c + push) * h
			q = by(o * h) * q
		end
		local off = arc(q * R:Inverse())
		local d = off.Magnitude
		if d > s.far * 0.6 then
			-- the further behind, the harder it pulls: no joint ever goes past what a body does
			local past = d - s.far * 0.6
			q = by(off * (s.far * (0.6 + 0.4 * (1 - math.exp(-past / (s.far * 0.4)))) / d)) * R
			o *= math.exp(-dt * 14 * past / s.far)
		end
		if s.floor then
			local way = q * s.along
			local least = math.clamp((s.floor + p.Y - goal.Position.Y) / s.long, -1, 0.9)
			if way.Y < least then
				local flat = Vector3.new(way.X, 0, way.Z) - face * 0.22 -- straight down?  Then they fold back, the way they are dragged
				flat = flat.Magnitude > 1e-3 and flat.Unit or -face
				q = onto(way, flat * math.sqrt(1 - least * least) + Vector3.new(0, least, 0)) * q
				o *= math.exp(-dt * 10)
			end
		end
		local swung = arc(q * turn[i]:Inverse())
		if swung.Magnitude > FASTEST * dt then q = by(swung * (FASTEST * dt / swung.Magnitude)) * turn[i] end
		turn[i], spin[i] = q:Orthonormalize(), o
		local z = much >= 1 and q or R:Lerp(q, much)
		a[i] = from:Inverse() * (CFrame.new(goal.Position) * z)
		world[i] = from * a[i]
	end

	-- his legs: from the leaning hips to feet that stay put
	for _, l in legs do
		local A = l.ankle.Position
		local toe = heading(l.ankle)
		if fresh then l.was, l.faced, l.off, l.toe, l.down = A, toe, Vector3.zero, 0, 0 end
		local step = A - l.was
		local slide = Vector3.new(step.X, 0, step.Z)
		local round = wrap(toe - l.faced)
		l.was, l.faced = A, toe
		-- on the carpet: low, and slow over it compared with him
		local low = A.Y - p.Y < 0.62
		local quick = slide.Magnitude / dt
		local down = low and quick < math.max(1.6, speed * 0.42) and not hold
		l.down = math.clamp(l.down + (down and dt / 0.03 or -dt / 0.03), 0, 1)
		l.off = l.off - slide * l.down
		l.toe = math.clamp(l.toe - round * l.down, -0.6, 0.6)
		local give = math.exp(-dt / (down and 1.2 or 0.075))
		l.off = cut(l.off * give, SLIP)
		l.toe *= give
		if w > 0 then
			local hip = parent[l.thigh]
			local top = world[hip] * rest[l.thigh]
			local H = top.Position
			local T = A + l.off * w
			local thigh, shin = top * a[l.thigh], CFrame.identity
			local K = (thigh * rest[l.shin]).Position
			shin = thigh * rest[l.shin] * a[l.shin]
			local F = (shin * rest[l.foot]).Position
			local l1, l2 = (K - H).Magnitude, (F - K).Magnitude
			local to = T - H
			local d = to.Magnitude
			local reach = (l1 + l2) * 0.9985
			if d > reach then
				to *= reach / d
				d = reach
			end
			local u = to / d
			local x = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
			local side = math.sqrt(math.max(0, l1 * l1 - x * x))
			-- the knee keeps pointing the way it did
			local pole = K - H
			local along = (F - H).Unit
			pole -= along * pole:Dot(along)
			if pole.Magnitude < 0.02 then pole = cf.LookVector * 0.02 end
			pole = onto(along, u) * pole
			pole -= u * pole:Dot(u)
			local knee = H + u * x + pole.Unit * side
			local t1 = CFrame.new(H) * onto((K - H).Unit, (knee - H).Unit) * thigh.Rotation
			local s0 = onto((K - H).Unit, (knee - H).Unit) * shin.Rotation
			local bent = onto((K - H).Unit, (knee - H).Unit) * (F - K)
			local ankle = H + to
			local t2 = CFrame.new(knee) * onto(bent.Unit, (ankle - knee).Unit) * s0
			a[l.thigh] = top:Inverse() * t1
			local j = t1 * rest[l.shin]
			a[l.shin] = CFrame.new(a[l.shin].Position) * (j.Rotation:Inverse() * t2.Rotation)
			local f = t1 * rest[l.shin] * a[l.shin] * rest[l.foot]
			local flat = CFrame.Angles(0, l.toe * w, 0) * l.ankle.Rotation
			a[l.foot] = CFrame.new(a[l.foot].Position) * (f.Rotation:Inverse() * flat)
		end
	end
	-- and the hips themselves
	for i = 1, N do
		if parent[i] == 0 then a[i] = (ground * rest[i]):Inverse() * world[i] end
	end
	fresh = false
end

return Loose
