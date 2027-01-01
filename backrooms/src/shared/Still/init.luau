--!strict
--!native
-- How the Still Life stands, walks and runs (made by tools/still.py from still/source/gait.py): one walk for every speed there is, so nothing has to be cut from one movement to another.
-- He stands there and smiles.  Then he walks, and three seconds later he is as fast as he gets.  Numbers only: the server knows from it how far he has come, your screen what he looks like meanwhile
local Clip = require(script.Parent.Clip)
local Moves = require(script.Moves)
local Ends = require(script.Ends)
local Grip = require(script.Parent.Grip)
local Still = {
	bones = Moves.bones, parent = Moves.parent, WAKE = Moves.wake.seconds, -- seconds from the first step to flat out
	RUN = Moves.speeds[#Moves.speeds], WALK = Moves.speeds[1], -- studs a second: as fast as he gets, and how he walks when nothing is the matter
	HEIGHT = 7.9, -- studs: his eyes
	SCREAM = 9.5, -- studs a second: from here on he screams
	NEAR = { 26, 10 }, -- studs from you where the long arm begins to come up, and where it is all the way out
}
local N = #Moves.bones
local PH, V = Moves.phases, #Moves.speeds
local ID: { [string]: number } = {}
for i, n in Moves.bones do ID[n] = i end
Still.id = ID
local function cf(q: { number }): CFrame return CFrame.new(table.unpack(q)) end
local lies: { CFrame }, back: { CFrame } = {}, {} -- how each bone lies in the whole of him when he stands straight, and the other way round
for i, q in Moves.lies do lies[i] = cf(q) back[i] = lies[i]:Inverse() end
local rest: { CFrame } = {} -- seen from the one it hangs on
for i, p in Moves.parent do rest[i] = p > 0 and back[p] * lies[i] or lies[i] end
local JAW = cf(Moves.jaw)
local REACH: { { any } } = {}
for k, q in Moves.reach do REACH[k] = { q[1], cf(q[2]) } end

-- six bytes for how a bone is turned (the biggest of the four numbers is left out), six more for the ones that also shift
local function unpack_(chunks: { string }, moves: { number }): { { CFrame } }
	local b = Clip.unpack(chunks)
	local K = 0.70711 / 16383
	local SIZE = (N + #moves) * 6
	local out = {}
	for i = 0, buffer.len(b) // SIZE - 1 do
		local at, pose = i * SIZE, table.create(N)
		for j = 1, N do
			local q = at + (j - 1) * 6
			local r0, r1, r2 = buffer.readi16(b, q), buffer.readi16(b, q + 2), buffer.readi16(b, q + 4)
			local big, u, v, w = r0 % 2 + (r1 % 2) * 2, (r0 // 2) * K, (r1 // 2) * K, (r2 // 2) * K
			local g = math.sqrt(math.max(0, 1 - u * u - v * v - w * w))
			local x, y, z = 0, 0, 0
			local m = table.find(moves, j)
			if m then
				local s = at + N * 6 + (m - 1) * 6
				x, y, z = buffer.readi16(b, s) / 4000, buffer.readi16(b, s + 2) / 4000, buffer.readi16(b, s + 4) / 4000
			end
			pose[j] = big == 0 and CFrame.new(x, y, z, g, u, v, w) or big == 1 and CFrame.new(x, y, z, u, g, v, w) or big == 2 and CFrame.new(x, y, z, u, v, g, w) or CFrame.new(x, y, z, u, v, w, g)
		end
		out[i + 1] = pose
	end
	return out
end
local grid: { { CFrame } }, start: { { CFrame } }, stand: { CFrame }, ends: { { CFrame } }
-- once, before he is needed
function Still.load()
	if stand then return end
	grid, start = unpack_(Moves.grid, Moves.moves), unpack_(Moves.start, Moves.moves)
	ends = unpack_(Ends.clip, Ends.moves)
	stand = unpack_(Moves.stand, Moves.moves)[1]
end

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
Still.ss = ss
-- u seconds after he has begun to walk: how fast he is, how far he has come, and where in his stride he is
function Still.speed(u: number): number
	if u >= Still.WAKE then return Still.RUN end
	u = math.max(u, 0)
	return (Still.WALK + (Still.RUN - Still.WALK) * (u / Still.WAKE) ^ 1.45) * ss(u / 0.55)
end
local function read(list: { number }, u: number): number
	local f = math.clamp(u, 0, Still.WAKE) * Moves.wake.hz
	local i = math.min(math.floor(f), #list - 2)
	return list[i + 1] + (list[i + 2] - list[i + 1]) * (f - i)
end
function Still.dist(u: number): number return read(Moves.wake.dist, u) + math.max(0, u - Still.WAKE) * Still.RUN end
function Still.phase(u: number): number return read(Moves.wake.phase, u) end
-- how far one step goes at that speed
function Still.stride(v: number): number
	local s, l = Moves.speeds, Moves.step
	if v <= s[1] then return l[1] end
	for i = 2, V do if v <= s[i] then return l[i - 1] + (l[i] - l[i - 1]) * (v - s[i - 1]) / (s[i] - s[i - 1]) end end
	return l[V]
end

-- what he looks like at one moment
export type Look = {
	u: number?, -- seconds since he set off from standing there, while that lasts
	v: number, ph: number, go: number, -- how fast, where in his stride (one is two steps), and 0 standing to 1 on his way
	t: number, -- the time, for everything that never keeps quite still
	jaw: number, grab: number, -- 0 shut, 1 as far as it drops.  0 the long arm hangs, 1 it comes for you
	yaw: number, pitch: number, -- where you are, seen from his head: to his left and up is more (radians)
}
function Still.look(): Look return { u = nil, v = Still.WALK, ph = 0.3, go = 0, t = 0, jaw = 0, grab = 0, yaw = 0, pitch = 0 } end

local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
-- degrees: nodding, to one side, round
local function turned(x: number, y: number, z: number): CFrame
	local r = CFrame.fromAxisAngle(Z, math.rad(y)) * CFrame.fromAxisAngle(X, math.rad(-x))
	return z == 0 and r or r * CFrame.fromAxisAngle(Y, math.rad(z))
end
local function add(out: { CFrame }, i: number, q: CFrame) out[i] *= back[i] * q * lies[i] end
-- what hangs off him, how much it sways and how long after the rest of him
local HANG = {
	LongUpper = { 1, 0 }, LongMiddle = { 1.3, 0.1 }, LongLower = { 1.5, 0.2 }, LongPalm = { 2.2, 0.3 }, RightUpper = { 0.8, 0.1 }, RightLower = { 1.2, 0.2 },
	ExtraLower = { 1.8, 0.15 }, RibUpper = { 1.4, 0.2 }, RibLower = { 2, 0.3 },
}
local FINGERS = { "LongFingers", "LongTips", "RightFingers", "ExtraFingers", "RibFingers", "CollarFingers" }
-- standing there: he breathes, his weight goes from one leg to the other, the fingers don't keep still, and now and then his head gives a tick
local function idle(out: { CFrame }, t: number, k: number)
	local function w(f: number, o: number?): number return math.sin(2 * math.pi * (f * t + (o or 0))) end
	local function tick(e: number, o: number): number return math.max(0, 1 - math.abs((t + o) % e - 0.05) / 0.05) end
	add(out, ID.Chest, turned(1.3 * w(0.23) * k, 0.7 * w(0.09, 0.3) * k, 0))
	add(out, ID.Waist, turned(0, 0.9 * w(0.09) * k, 0))
	add(out, ID.Head, turned(-0.9 * w(0.23, -0.06) * k, (0.8 * w(0.11, 0.2) + 7.5 * tick(5.3, 2.6) - 4 * tick(3.9, 0.7)) * k, 3 * tick(5.3, 2.52) * k))
	for n, q in HANG :: { [string]: { number } } do add(out, ID[n], turned(q[1] * w(0.17, -q[2]) * k, 0.5 * q[1] * w(0.12, -q[2]) * k, 0)) end
	for i, n in FINGERS do add(out, ID[n], turned((4 * w(0.31 + 0.05 * (i - 1), 0.17 * (i - 1)) - 11 * tick(3.1 + 0.7 * (i - 1), 0.9 * (i - 1))) * k, 0, 0)) end
end

local SPINE = { ID.Hips, ID.Waist, ID.Chest, ID.Neck }
-- writes how every bone is turned into out (Bone.Transform)
function Still.pose(l: Look, out: { CFrame })
	local go = math.clamp(l.go, 0, 1)
	if l.u and l.u < Still.WAKE then
		local f = math.clamp(l.u, 0, Still.WAKE) * Moves.wake.hz
		local i = math.min(math.floor(f), #start - 2)
		local a, b, w = start[i + 1], start[i + 2], f - i
		for k = 1, N do out[k] = a[k]:Lerp(b[k], w) end
		go = ss(l.u / 0.55)
	elseif go <= 0 then
		for k = 1, N do out[k] = stand[k] end
	else
		-- between two speeds, and between two moments of the stride
		local s = Moves.speeds
		local v = math.clamp(l.v, s[1], s[V])
		local i = 1
		while i < V - 1 and s[i + 1] < v do i += 1 end
		local w = (v - s[i]) / (s[i + 1] - s[i])
		local f = l.ph % 1 * PH
		local p = math.floor(f) % PH
		local q, e = (p + 1) % PH, f - math.floor(f)
		local a0, a1, b0, b1 = grid[(i - 1) * PH + p + 1], grid[(i - 1) * PH + q + 1], grid[i * PH + p + 1], grid[i * PH + q + 1]
		for k = 1, N do out[k] = a0[k]:Lerp(a1[k], e):Lerp(b0[k]:Lerp(b1[k], e), w) end
		if go < 1 then
			local g = ss(go)
			for k = 1, N do out[k] = stand[k]:Lerp(out[k], g) end
		end
	end
	if go < 1 then idle(out, l.t, 1 - go) end

	-- his head is on you, whatever the rest of him does
	local chest = CFrame.identity
	for _, i in SPINE do chest = i == ID.Neck and chest or chest * rest[i].Rotation * out[i].Rotation end
	local yaw, pitch = math.clamp(l.yaw, -1.3, 1.3), math.clamp(l.pitch, -0.6, 0.4)
	if yaw ~= 0 or pitch ~= 0 then
		local function swing(under: CFrame, i: number, much: number): CFrame
			local joint = under * rest[i].Rotation
			local now = joint * out[i].Rotation
			local to = CFrame.fromAxisAngle(Y, yaw * much) * CFrame.fromAxisAngle(X, pitch * much) * now
			out[i] = CFrame.new(out[i].Position) * (joint:Inverse() * to)
			return to
		end
		local neck = chest * rest[ID.Neck].Rotation * out[ID.Neck].Rotation
		local head = neck * rest[ID.Head].Rotation * out[ID.Head].Rotation
		local after = swing(chest, ID.Neck, 0.35)
		-- the head goes all the way, from where it was before the neck went along
		local joint = after * rest[ID.Head].Rotation
		out[ID.Head] = joint:Inverse() * (CFrame.fromAxisAngle(Y, yaw) * CFrame.fromAxisAngle(X, pitch) * head)
	end
	out[ID.Jaw] = CFrame.identity:Lerp(JAW, math.clamp(l.jaw, 0, 1.15))
	-- the long arm comes up, the shoulder first and the fingers last
	if l.grab > 0 then
		local under = chest
		local to = CFrame.fromAxisAngle(Y, math.clamp(yaw, -0.7, 0.7)) * CFrame.fromAxisAngle(X, math.clamp(pitch, -0.5, 0.4) * 0.5)
		for k, q in REACH do
			local i = q[1] :: number
			local joint = under * rest[i].Rotation
			out[i] = out[i]:Lerp(joint:Inverse() * (to * (q[2] :: CFrame)), ss(l.grab * 1.25 - 0.05 * (k - 1)))
			under = joint * out[i].Rotation
		end
	end
end

-- THE END.  plan: where he stands for it and which way, and how far round he turns with you (Grip).  u: seconds since his hand was on you
export type Plan = { x: number, z: number, yaw: number, round: number }
function Still.round(u: number): number
	local back = 0.09 * ss((u - Grip.SWING + 0.3) / 0.28)
	return (1 + back) * ss((u - Grip.SWING) / (Grip.SLAM - Grip.SWING)) - back
end
function Still.root(p: Plan, u: number): CFrame return CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, p.yaw + p.round * Still.round(u), 0) end
function Still.ending(u: number, out: { CFrame })
	local f = math.clamp(u, 0, 60) * Ends.hz
	local i = math.min(math.floor(f), #ends - 2)
	local w = math.min(1, f - i)
	for k = 1, N do out[k] = ends[i + 1][k]:Lerp(ends[i + 2][k], w) end
end
-- where your eyes are meanwhile, and what they see: him
function Still.eyes(p: Plan, u: number): CFrame
	local l = Ends.lens
	local f = math.clamp(u * 60, 0, #l / 9 - 1.001)
	local i = math.floor(f)
	f -= i
	local function at(k: number): Vector3
		local a, b = i * 9 + k, i * 9 + 9 + k
		return Vector3.new(l[a + 1], l[a + 2], l[a + 3]):Lerp(Vector3.new(l[b + 1], l[b + 2], l[b + 3]), f)
	end
	local look = at(3).Unit
	local right = look:Cross(at(6)).Unit
	return Still.root(p, u) * CFrame.fromMatrix(at(0), right, right:Cross(look))
end
return Still
