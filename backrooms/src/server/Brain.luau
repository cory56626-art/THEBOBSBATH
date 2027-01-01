--!strict
--!native
-- What Remainder does.  He can't hear and he can't smell.  He can only see, and only where his head points (Look), so he keeps looking round.
-- See you: he runs, that instant, screaming, and cuts you off instead of following you.  Lose you: he goes quiet, works out where you could be by now (Mind), and goes and looks there.
-- No Roblox objects in here, only numbers, so whole chases can be played out in a test.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Beat = require(Shared:WaitForChild("Shared"):WaitForChild("Beat"))
local Pace = require(Shared:WaitForChild("Shared"):WaitForChild("Pace"))
local Kill = require(Shared:WaitForChild("Shared"):WaitForChild("Kill"))
local Look = require(Shared:WaitForChild("Shared"):WaitForChild("Look"))
local Power = require(Shared:WaitForChild("Shared"):WaitForChild("Power"))
local Doors = require(Shared:WaitForChild("Shared"):WaitForChild("Doors"))
local Ways = require(script.Parent:WaitForChild("Ways"))
local Mind = require(script.Parent:WaitForChild("Mind"))

-- wet: in a pool room, where he doesn't look and doesn't go.  lit: how light it is where they are, 0 to 1 (Power).  torch: their flashlight is on, and he sees that from anywhere.  low: on their knees
export type Person = { id: number, x: number, z: number, speed: number, vx: number?, vz: number?, wet: boolean?, lit: number?, torch: boolean?, low: boolean? }

local Brain = {}
Brain.__index = Brain

local SEES = 200 -- studs, down a long hallway
local DARK, AFTER = 15, 27 -- and when you are somewhere pitch dark; and the same while he runs after you
local SMALL = 0.6 -- on your knees in the dark you are only this much of that
local EYES, KNEES = 8, 3 -- how high his eyes are, and how high you are on your knees: behind something that comes up further than that he can't see you
local TOUCHES = 4 -- this close behind him you are against his back
local KNOWS = 1.7 -- seconds he still knows where you are after you turn a corner: he saw which way you went.  About as long as it takes him to get to that corner
local TRUSTS = 4.6 -- then he works out which way you must have gone, runs there, looks, and tries the next likeliest.  This long blind: he has lost you
local SOONER = 0.9 -- he only goes round if it gets him to you this many seconds earlier
local TURNS = 215 -- degrees a second while he runs: straight ahead he beats you, corners are your chance
local TOUCH = 3.4 -- middle of him to middle of you
local REACH = 6.5 -- this close for a second in all, and his arms get you anyway
local TRACKS = 46 -- studs from which he sees wet footprints on the carpet (Wet)
local HOT = 20 -- seconds he keeps searching hard after the last sight of you
local STROLLS = 7 -- seconds he walks about before he gets restless and goes looking again
local FAST, LOPE, SLOW = 25.2, 14.1, 3.05 -- his three gaits, studs a second
local GLOW = 120 -- studs from which he notices the light of a flashlight on a wall, if he can see that wall
local HANDS: { [string]: number } = { run = 2, prowl = 4.4, walk = 3.4 } -- studs before a shut door: that is where he goes through it, or puts a hand on it

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function toward(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end
Brain.wrap, Brain.toward, Brain.TOUCH = wrap, toward, TOUCH

function Brain.new(x: number, z: number, yaw: number, now: number, random: any)
	local self = setmetatable({
		x = x, z = z, yaw = yaw, mode = "stand", since = now, who = 0, count = 1, from = nil :: number?, pace = 0, why = "",
		wait = now + 4, way = nil :: any, step = 1, look = 0, plan = 0, muse = now, seenAt = -99, lx = 0, lz = 0, lvx = 0, lvz = 0, stopAt = nil :: number?,
		clue = -99, near = 0, at = nil :: any, plan_ = nil :: any, random = random, goal = 0, again = 0, sure = 0, cut = 0, checks = false, door = nil :: { number }?, last = nil :: number?, track = -99, prints = nil :: { any }?, glow = 0, mind = Mind.new(random, Ways.at(x, z)),
	}, Brain)
	return self
end

-- from: how far round its loop his stride already is; pace: how fast he already goes, 1 being the new gait's own speed
function Brain:enter(mode: string, at: number, why: string?, from: number?, pace: number?)
	self.mode, self.since, self.stopAt = mode, at, nil
	if mode ~= "halt" then self.plan_ = nil end
	self.from, self.pace, self.why = from, pace or 0, why or ""
	self.count += 1
end

-- from one gait to another without missing a step
function Brain:gait(mode: string, now: number, why: string)
	local old = self.mode
	if old == mode then return end
	local speed = { run = FAST, prowl = LOPE, walk = SLOW }
	local from, pace = nil, 0
	if speed[old] then pace = math.min(2.4, speed[old] / speed[mode]) end
	if (old == "run" and mode == "prowl") or (old == "prowl" and mode == "run") then from = Beat.at(old, now - self.since, self.from) / Beat[old].length end
	self:enter(mode, now, why, from, pace)
end

-- which way his face points
function Brain:faces(now: number): number
	return self.yaw + Look.at(self.mode, now - self.since, self.count)
end

-- from how far off he can see somebody there
local function reach(lit: number, near: number): number
	local v = math.clamp((lit - 0.08) / 0.4, 0, 1)
	return near + (SEES - near) * v * v
end
function Brain:sees(p: Person, now: number): boolean
	local dx, dz = p.x - self.x, p.z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > SEES or p.wet then return false end
	local small = p.low and SMALL or 1
	if d > DARK * small and not p.torch and p.lit and d > reach(p.lit, (self.mode == "run" and p.id == self.who and AFTER or DARK) * small) then return false end
	if d > TOUCHES and self.mode ~= "run" and math.abs(wrap(toward(dx, dz) - self:faces(now))) > Look.SIDE then return false end
	if p.low and d > TOUCHES then return Place.over(self.x, self.z, EYES, p.x, p.z, KNEES) end
	return Place.clear(self.x, self.z, p.x, p.z)
end

function Brain:follow(x: number, z: number)
	self.way, self.step = Place.way(self.x, self.z, x, z), 1
end

-- there is no way to where he wanted to go (or none he can think of: it is too far).  Looking for it takes a server moment every time, so he
-- doesn't try again and again: his guesses start over from where he stands, and he takes a breath first
function Brain:blocked(now: number)
	local here = Ways.at(self.x, self.z)
	if self.goal == here or self.way and #self.way > 0 then return end
	self.mind:blank(here, 5)
	self.goal, self.again = 0, now + 0.5
end

-- one stride along the way.  He always moves the way he faces, so his feet never slide sideways.
function Brain:go(kind: string, now: number, dt: number, rate: number, low: number)
	local way = self.way
	if not way then return end
	local far = Beat.covers(kind, now - self.since, dt, self.from, self.pace)
	local p = way[self.step]
	local reach = kind == "walk" and 1.2 or 2.4
	while p and self.step < #way and (p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2 < reach * reach do
		self.step += 1
		p = way[self.step]
	end
	if not p then return end
	local err = wrap(toward(p[1] - self.x, p[2] - self.z) - self.yaw)
	self.yaw = wrap(self.yaw + math.clamp(err, -rate * dt, rate * dt))
	far *= math.clamp(math.cos(wrap(toward(p[1] - self.x, p[2] - self.z) - self.yaw)) * 1.25, low, 1)
	local sx, sz = -math.sin(self.yaw), -math.cos(self.yaw)
	-- a shut door.  After somebody he goes straight through it, and it is never a door again; otherwise he opens it and leaves it open
	local b = Place.gate(self.x, self.z, self.x + sx * (far + HANDS[kind]), self.z + sz * (far + HANDS[kind]))
	if b then Doors.set(b.door, (kind == "run" and Doors.GONE or Doors.OPEN) * -Doors.side(b, self.x, self.z), 0) end
	self.x, self.z = Place.dry(Place.push(self.x + sx * far, self.z + sz * far, Place.girth - 0.15))
end

-- nobody is anywhere near and nobody can see him: he is somewhere else now, walking about.  tx, tz: the part of the building where he has a feeling somebody could be
function Brain:elsewhere(x: number, z: number, now: number, tx: number, tz: number, waits: boolean?)
	self.x, self.z, self.yaw = x, z, toward(tx - x, tz - z)
	self.way, self.goal, self.plan, self.stopAt, self.door = nil, 0, 0, nil, nil
	self.who, self.clue, self.look = 0, -99, now + 0.1
	self.mind:blank(Ways.at(tx, tz), 5)
	if waits then
		-- he just stands there, looking your way
		self.wait = now + self.random:NextNumber(9, 15)
		self:enter("rest", now, "is just there")
	else
		self.wait = now + self.random:NextNumber(10, 16)
		self:enter("prowl", now, "comes looking")
	end
end

-- he has gone away: he stands somewhere far from everybody, without a sound, until he comes back (Roam)
function Brain:gone(x: number, z: number, now: number)
	self.x, self.z = x, z
	self.way, self.goal, self.plan, self.stopAt, self.door, self.plan_ = nil, 0, 0, nil, nil, nil
	self.who, self.clue, self.near, self.track = 0, -99, 0, -99
	self:enter("stand", now, "has gone away")
end

function Brain:left(): number
	local way = self.way
	local p = way and way[#way]
	return p and math.sqrt((p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2) or 0
end

-- he has you, and stands at x, z, yaw, face to face
function Brain:catch(id: number, x: number, z: number, yaw: number, now: number)
	self.x, self.z, self.yaw = x, z, wrap(yaw)
	self.at, self.plan_ = { x = x, z = z, yaw = self.yaw }, nil -- the plan comes from Main, which has time to work it out
	self.who, self.near = id, 0
	self.mind:learn(x, z)
	self:enter("catch", now)
end

-- plays the next few seconds out in his head: he runs to square c first and then at you, while you run the way scared people run.
-- Gives how long it takes until he has you (more than AHEAD: he doesn't)
local AHEAD, TICK = 4.2, 0.22
local function play(me: number, you: number, vx: number, vz: number, c: number, looks: number, bend: number): number
	local at, to, own, left, yours = 0, c, me, -bend, 0
	local px, pz = vx, vz
	local X, Z, near, far = Ways.x, Ways.z, Ways.near, Ways.far
	while at < AHEAD do
		at += TICK
		-- you: on the way you were going, away from him
		yours += Pace.run * TICK
		for _ = 1, 2 do
			local best, pick, long = -math.huge, you, 6
			local l = math.sqrt(px * px + pz * pz) + 0.01
			for _, n in near[you] do
				local dx, dz = X[n] - X[you], Z[n] - Z[you]
				local e = math.sqrt(dx * dx + dz * dz)
				local v = far(own, n) * looks + 9 * (dx * px + dz * pz) / (e * l)
				if v > best then best, pick, long = v, n, e end
			end
			if yours < long then break end
			yours -= long
			px, pz = X[pick] - X[you], Z[pick] - Z[you]
			you = pick
		end
		-- him
		left += FAST * TICK
		for _ = 1, 2 do
			if own == to then to = you end
			if far(own, you) <= 7 then return at + far(own, you) / 60 end
			local best, pick, long = math.huge, own, 6
			for _, n in near[own] do
				local v = far(to, n)
				if v < best then
					local dx, dz = X[n] - X[own], Z[n] - Z[own]
					best, pick, long = v, n, math.sqrt(dx * dx + dz * dz)
				end
			end
			if left < long then break end
			left -= long
			own = pick
		end
	end
	return AHEAD + far(own, you) / 20
end

-- where you will be in one, two and three seconds if you go on like this, away from him
local function flight(me: number, you: number, vx: number, vz: number): { number }
	local out = {}
	local px, pz, yours = vx, vz, 0
	local X, Z = Ways.x, Ways.z
	for s = 1, 3 do
		yours += Pace.run
		for _ = 1, 6 do
			local best, pick, long = -math.huge, you, 6
			local l = math.sqrt(px * px + pz * pz) + 0.01
			for _, n in Ways.near[you] do
				local dx, dz = X[n] - X[you], Z[n] - Z[you]
				local e = math.sqrt(dx * dx + dz * dz)
				local v = Ways.far(me, n) * 0.7 + 9 * (dx * px + dz * pz) / (e * l)
				if v > best then best, pick, long = v, n, e end
			end
			if yours < long then break end
			yours -= long
			px, pz = X[pick] - X[you], Z[pick] - Z[you]
			you = pick
		end
		out[s] = you
	end
	return out
end

-- the way to somebody he can see: straight at them, or round the other side if that gets them sooner
function Brain:hunt(x: number, z: number, vx: number, vz: number)
	local dx, dz = x - self.x, z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	-- a moment ahead of you, if there is no wall there
	local t = math.min(d / FAST, 0.6)
	local ax, az = x + vx * t, z + vz * t
	if not Place.clear(x, z, ax, az, 1) or Place.wet(ax, az) then ax, az = x, z end
	local open = Place.clear(self.x, self.z, x, z)
	if d < 14 or (open and d < 22) then
		self.cut = 0
		self:follow(ax, az)
		return
	end
	local you, me = Ways.at(x, z), Ways.at(self.x, self.z)
	if not Ways.known(you) and d > 30 then
		-- he has never been over there: straight at you, until he has worked it out (Roam, a little every frame)
		self.cut = 0
		self:follow(ax, az)
		return
	end
	local function worth(c: number): number
		local turn = math.abs(wrap(toward(Ways.x[c] - self.x, Ways.z[c] - self.z) - self.yaw))
		local bend = math.max(0, turn - 0.6) * 3
		return (play(me, you, vx, vz, c, 0.5, bend) + play(me, you, vx, vz, c, 1.4, bend)) / 2
	end
	local pick, best = 0, worth(you) - SOONER
	if self.cut ~= 0 and self.cut ~= me and Ways.far(me, self.cut) > 5 then
		-- he made up his mind; he only drops it for something clearly better
		local v = worth(self.cut) - SOONER - 0.4
		if v < best then best, pick = v, self.cut end
	end
	-- first of all where you are running to: the next corner, and the way out after that
	local ahead = flight(me, you, vx, vz)
	for i = 1, 7 do
		local c = ahead[i] or Ways.some(self.random, you, 8)
		if Ways.far(you, c) < 60 and Ways.far(me, c) < 70 and c ~= me then
			local v = worth(c)
			if v < best then best, pick = v, c end
		end
	end
	self.cut = pick
	if pick == 0 then self:follow(ax, az) else self:follow(Ways.x[pick], Ways.z[pick]) end
end

-- a way to a square that keeps out of sight of where he thinks you are, until he is on top of you
function Brain:sneak(to: number)
	local list = Ways.route(Ways.at(self.x, self.z), to, function(m: number): number
		return Ways.far(m, to) > 16 and Ways.sees(m, to) and 2.6 or 1
	end)
	-- pull it tight
	local way, x, z, i = {}, self.x, self.z, 1
	while i <= #list do
		local k = i
		for q = math.min(#list, i + 5), i + 1, -1 do
			if Place.walks(x, z, Ways.x[list[q]], Ways.z[list[q]]) then k = q break end
		end
		local m = list[k]
		if k == i and not Place.walks(x, z, Ways.x[m], Ways.z[m]) then
			for _, p in Place.way(x, z, Ways.x[m], Ways.z[m]) or {} do table.insert(way, p) end
		else
			table.insert(way, { Ways.x[m], Ways.z[m] })
		end
		x, z = Ways.x[m], Ways.z[m]
		i = k + 1
	end
	self.way, self.step = way, 1
end

-- Wet footprints: the freshest one he can see tells him where you were, when, and which way you went.  Then the next one, and the next
function Brain:tracks(now: number)
	local prints = self.prints
	if not prints then return end
	for i = #prints, 1, -1 do
		local p = prints[i]
		if p.t <= self.track then return end
		local dx, dz = p.x - self.x, p.z - self.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < TRACKS and (d < DARK or d < reach(Power.about(p.x, p.z), DARK)) and (d < TOUCHES or math.abs(wrap(toward(dx, dz) - self:faces(now))) < Look.SIDE) and Place.clear(self.x, self.z, p.x, p.z) then
			local here = Ways.at(self.x, self.z)
			local new = self.track < now - 60
			self.track, self.clue = p.t, now
			self.mind:fix(p.x, p.z, -math.sin(p.yaw) * 9, -math.cos(p.yaw) * 9, 3, here)
			self.mind:think(math.min(12, now - p.t), here)
			self.goal, self.plan, self.muse = 0, 0, 0
			if self.mode ~= "prowl" then self:gait("prowl", now, new and "found wet footprints" or "follows the footprints") end
			return
		end
	end
end

-- Your flashlight in the dark: he may not see you, but he sees the light move on a wall.  Then he knows about where you are, and comes
local CAST = {} -- how far the light goes, all the way round: you never hold it still
for i = 0, 11 do for _, d in { 30, 20, 11 } do table.insert(CAST, { math.cos(i * math.pi / 6) * d, math.sin(i * math.pi / 6) * d }) end end
function Brain:glows(now: number, people: { Person })
	if now < self.glow then return end
	self.glow = now + 0.5
	for _, p in people do
		if not p.torch or p.wet or (p.lit or 1) > 0.35 then continue end
		local d = math.sqrt((p.x - self.x) ^ 2 + (p.z - self.z) ^ 2)
		if d > GLOW then continue end
		for _, c in CAST do
			local x, z = p.x + c[1], p.z + c[2]
			if math.abs(wrap(toward(x - self.x, z - self.z) - self:faces(now))) < Look.SIDE and Place.clear(self.x, self.z, x, z) and Place.clear(p.x, p.z, x, z) then
				self.glow, self.clue = now + 2.5, now
				self.mind:fix(p.x, p.z, p.vx or 0, p.vz or 0, 9, Ways.at(self.x, self.z))
				self.goal, self.plan, self.muse, self.wait = 0, 0, 0, math.max(self.wait, now + 8)
				if self.mode ~= "prowl" then self:gait("prowl", now, "saw your light") end
				return
			end
		end
	end
end
-- a feeling that somebody is about there (Roam).  He has seen nothing, he only goes that way
function Brain:feel(x: number, z: number, loose: number, now: number)
	if self.stopAt or self.door or self.mode ~= "prowl" and self.mode ~= "walk" and not (self.mode == "rest" and now - self.since > 2.5) then return end
	self.mind:fix(x, z, 0, 0, loose, Ways.at(self.x, self.z))
	self.goal, self.plan, self.muse, self.wait = 0, 0, 0, math.max(self.wait, now + 9)
	if self.mode ~= "prowl" then self:gait("prowl", now, "has a feeling") end
end

-- his eyes, ten times a second
function Brain:sense(now: number, people: { Person }): Person?
	local mode = self.mode
	local seen, best = nil :: Person?, math.huge
	for _, p in people do
		if self:sees(p, now) then
			local d = (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2
			-- the one he is after counts as closer: he doesn't let go because somebody else walks past
			if mode == "run" and p.id == self.who then d *= 0.35 end
			if d < best then best, seen = d, p end
		end
	end
	return seen
end

function Brain:step_(now: number, dt: number, people: { Person })
	local mode, t = self.mode, now - self.since
	if mode == "catch" then
		if not self.plan_ and t > 1.5 then self.plan_ = Kill.plan(self.at.x, self.at.z, self.at.yaw) end
		local plan = self.plan_
		if not plan then return end
		self.x, self.z, self.yaw = Kill.at(plan, math.min(t, plan.stomp))
		self.yaw = wrap(self.yaw)
		if t >= plan.stomp then
			-- the foot he stops on is the one on the camera
			self.who, self.clue = 0, -99
			self.wait = now + self.random:NextNumber(5, 10)
			self.mind:blank(Ways.at(self.x, self.z))
			self:enter("halt", self.since + plan.stomp, "done with you")
		end
		return
	end

	if now >= self.look then
		local gap = math.min(0.3, now - self.look + 0.1)
		self.look = now + 0.1
		local seen = self:sense(now, people)
		local here = Ways.at(self.x, self.z)
		if seen and mode == "halt" and t < 0.45 then seen, self.look = nil, now end -- finish stopping first, or it looks like a hiccup
		if seen then
			if self.mode ~= "run" then
				if now - self.clue < HOT then self.mind:learn(seen.x, seen.z) end
				self.who, self.near = seen.id, 0
				self.plan, self.cut, self.checks, self.door = 0, 0, false, nil
				self:gait("run", now, string.format("saw you %.0f studs away", math.sqrt((seen.x - self.x) ^ 2 + (seen.z - self.z) ^ 2)))
				mode, t = "run", 0
			elseif seen.id ~= self.who then
				self.who, self.plan = seen.id, 0
			end
			self.seenAt, self.clue = now, now
			self.lx, self.lz, self.lvx, self.lvz = seen.x, seen.z, seen.vx or 0, seen.vz or 0
		else
			-- (finish the step he is on first, and never from a doorway he is on his way to)
			if (mode == "walk" or mode == "prowl" or (mode == "rest" or mode == "halt") and t > 0.8) and not self.door and not self.stopAt then
				self:tracks(now)
				self:glows(now, people)
				if self.mode ~= mode then mode, t = self.mode, 0 end
			end
			if mode ~= "run" or self.checks then
				self.muse += gap
				if self.muse >= 0.2 then
					self.mind:think(self.muse, here)
					self.muse = 0
				end
				local x, z, yaw = self.x, self.z, self:faces(now)
				self.mind:strike(here, function(m: number): boolean
					if m == here then return true end
					if not Ways.sees(here, m) or Ways.far(here, m) > SEES then return false end
					-- where it is dark he can't say nobody is there
					local away = math.sqrt((Ways.x[m] - x) ^ 2 + (Ways.z[m] - z) ^ 2)
					if away > DARK and away > reach(Power.about(Ways.x[m], Ways.z[m]), DARK) then return false end
					if mode == "run" then return true end
					local dx, dz = Ways.x[m] - x, Ways.z[m] - z
					return dx * dx + dz * dz < 36 or math.abs(wrap(toward(dx, dz) - yaw)) < Look.SIDE
				end)
			end
		end
	end

	if mode == "run" then
		local prey: Person? = nil
		for _, p in people do
			if p.id == self.who then prey = p end
		end
		local blind = now - self.seenAt
		-- in the dark he loses you sooner
		local black = prey ~= nil and not prey.torch and (prey.lit or 1) < 0.1
		local KNOWS, TRUSTS = black and KNOWS * 0.5 or KNOWS, black and TRUSTS * 0.6 or TRUSTS
		if prey and not prey.wet and blind < KNOWS then self.lx, self.lz, self.lvx, self.lvz = prey.x, prey.z, prey.vx or 0, prey.vz or 0 end
		if not prey then
			self.who, self.checks = 0, false
			self.mind:blank(Ways.at(self.x, self.z))
			self:gait("prowl", now, "you are gone")
			return
		end
		if prey.wet then
			-- into the water.  He doesn't go in there.  Up to the doorway he runs, and stops dead
			local d = Place.door(self.lx, self.lz)
			if now >= self.plan and not self.stopAt then
				self.plan, self.cut = now + 0.3, 0
				self:follow(d[1] + d[3] * 5, d[2] + d[4] * 5)
			end
			if not self.stopAt then
				-- the last step before the one that would take him in
				local next_ = Beat.nextStop("run", t, self.from)
				if (Beat.nextStop("run", next_, self.from) - t) * FAST + 1 > self:left() or blind > 4 then self.stopAt = self.since + next_ end
			end
			if self.stopAt and now >= self.stopAt then
				self.who, self.door = 0, d
				self.mind:learn(self.lx, self.lz)
				self.goal, self.plan, self.muse, self.checks = 0, 0, 0, false
				self.wait = now + self.random:NextNumber(1.6, 2.6)
				self:enter("halt", self.stopAt, "won't go in there")
				return
			end
			self:go("run", now, dt, math.rad(TURNS), 0.1)
			return
		end
		if blind < KNOWS then self.stopAt = nil
		elseif not self.stopAt and blind >= TRUSTS then
			self.stopAt = self.since + Beat.nextStop("run", t, self.from)
		end
		if self.stopAt and now >= self.stopAt then
			-- lost you.  The scream cuts off, he stops dead and looks round.  Now he has to think
			self.who = 0
			self.mind:learn(self.lx, self.lz)
			self.goal, self.plan, self.muse, self.checks = 0, 0, 0, false
			self.wait = now + self.random:NextNumber(1.7, 3)
			self:enter("halt", self.stopAt, string.format("lost you after %.0f s", t))
			return
		end
		if now >= self.plan and (self.cut == 0 or blind < KNOWS or self:left() < 5) then
			self.plan = now + 0.16
			if blind < KNOWS then
				self.checks = false
				self:hunt(self.lx, self.lz, self.lvx, self.lvz)
			else
				local here = Ways.at(self.x, self.z)
				if not self.checks then
					-- just gone.  You were here, you went that way: every guess starts from there
					self.cut, self.checks, self.goal, self.muse = 0, true, 0, 0
					self.mind:fix(self.lx, self.lz, self.lvx, self.lvz, 4, here)
					self.mind:think(blind, here)
				end
				self.plan = now + 0.3
				local old = self.goal
				self.goal, self.sure = self.mind:best(here, old > 0 and old or nil)
				if self.goal ~= old or self:left() < 4 then self:follow(Ways.x[self.goal], Ways.z[self.goal]) end
			end
		end
		-- corners cost a body that size something; right next to you he whips round
		local gap = math.sqrt((prey.x - self.x) ^ 2 + (prey.z - self.z) ^ 2)
		self:go("run", now, dt, math.rad(TURNS + (400 - TURNS) * math.clamp((15 - gap) / 7, 0, 1)), 0.1)
		-- your own screen decides the touch, but standing inside him counts too, and nobody dances round arms that long
		gap = math.sqrt((prey.x - self.x) ^ 2 + (prey.z - self.z) ^ 2)
		if gap < REACH and Place.clear(self.x, self.z, prey.x, prey.z) then self.near += dt * (gap < 2.6 and 3 or 1) else self.near = math.max(0, self.near - dt) end
		if self.near > 1 then
			local fx, fz, fyaw = Place.face(prey.x, prey.z, self.x, self.z, self.yaw)
			self:catch(prey.id, fx, fz, fyaw, now)
			return
		end
	elseif mode == "prowl" then
		if now >= self.again and (now >= self.plan or self:left() < 4 or self.goal == 0) then
			self.plan = now + 1
			local here = Ways.at(self.x, self.z)
			local old = self.goal
			self.goal, self.sure = self.mind:best(here, old > 0 and old or nil)
			if self.goal ~= old or self:left() < 4 then self:sneak(self.goal) self:blocked(now) end
		end
		self:go("prowl", now, dt, math.rad(200), 0.2)
		if now - self.clue > HOT and now > self.wait then
			self.wait = now + self.random:NextNumber(9, 18)
			self:gait("walk", now, "gave up looking hard")
		end
	elseif mode == "walk" and self.door then
		-- the last bit he walks.  In the doorway he stands, and looks in after you
		if not self.stopAt and (self.step == #self.way or t > 14) then
			-- the last step before the one that would take him in
			local d, next_ = self.door, Beat.nextStop("walk", t, self.from)
			if (self.x - d[1]) * d[3] + (self.z - d[2]) * d[4] - (Beat.nextStop("walk", next_, self.from) - t) * SLOW < 1.6 or t > 14 then self.stopAt = self.since + next_ end
		end
		if self.stopAt and now >= self.stopAt then
			self.door = nil
			self.mind:blank(Ways.at(self.x, self.z), 9)
			self.wait = now + self.random:NextNumber(5, 9)
			self:enter("rest", self.stopAt, "looks in after you")
			return
		end
		self:go("walk", now, dt, math.rad(90), 0.10)
	elseif mode == "walk" then
		if now >= self.again and (now >= self.plan or self:left() < 3) then
			self.plan = now + 2.5
			local old = self.goal
			self.goal, self.sure = self.mind:best(Ways.at(self.x, self.z), old > 0 and old or nil)
			if self.goal ~= old or self:left() < 3 then self:follow(Ways.x[self.goal], Ways.z[self.goal]) self:blocked(now) end
		end
		self:go("walk", now, dt, math.rad(90), 0.10)
		if t > STROLLS and now - self.clue > HOT and not self.stopAt and self.wait - now > 1.5 then
			self.goal, self.plan, self.wait = 0, 0, now + self.random:NextNumber(12, 20)
			self:gait("prowl", now, "goes looking")
			return
		end
		if now > self.wait then self.stopAt = self.stopAt or self.since + Beat.nextStop("walk", t, self.from) end
		if self.stopAt and now >= self.stopAt then
			self.wait = now + self.random:NextNumber(3.2, 5)
			self:enter("rest", self.stopAt, "looks round")
		end
	elseif mode == "rest" or mode == "stand" or mode == "halt" then
		if self.plan_ then
			self.x, self.z = Kill.at(self.plan_, self.plan_.stomp + t)
		elseif mode ~= "stand" then
			-- the last bit of the step carries him forward
			local far = Beat.settles(mode, t, dt)
			self.x, self.z = Place.dry(Place.push(self.x - math.sin(self.yaw) * far, self.z - math.cos(self.yaw) * far, Place.girth - 0.15))
		end
		if now > self.wait and self.door then
			-- to a spot straight in front of it, and then straight at it
			local d = self.door
			local out = (self.x - d[1]) * d[3] + (self.z - d[2]) * d[4]
			local from = math.clamp(out * 0.55, 3, 10)
			self:follow(d[1] + d[3] * from, d[2] + d[4] * from)
			self.way = self.way or {}
			table.insert(self.way, { d[1] - d[3] * 30, d[2] - d[4] * 30 })
			self:gait("walk", now, "comes to the doorway")
			return
		end
		if now > self.wait then
			self.goal, self.plan = 0, 0
			local to = self.mind:best(Ways.at(self.x, self.z))
			local after = mode == "halt" and self.why ~= "done with you" -- he lost somebody, and wants them back
			local lope = after or Ways.far(Ways.at(self.x, self.z), to) > 45 and self.random:NextNumber(0, 1) < 0.35
			self.wait = now + self.random:NextNumber(9, 18)
			self:gait(lope and "prowl" or "walk", now, after and "hunts" or lope and "goes somewhere else" or "wanders")
		end
	end
end

function Brain:update(now: number, people: { Person })
	-- steps of one 60th, so a slow server moment never lets him skip through a wall
	local last = self.last or now - 1 / 60
	local n = math.clamp(math.ceil((now - last) * 60 - 1e-6), 1, 30)
	local dt = math.min((now - last) / n, 1 / 30)
	for i = 1, n do self:step_(last + (now - last) * i / n, dt, people) end
	self.last = now
end

return Brain
