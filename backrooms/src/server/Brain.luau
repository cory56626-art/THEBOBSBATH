--!strict
--!native
-- What Remainder does.  He only knows what he has seen and heard.  See you: he runs, that instant, screaming, and cuts you off instead of following you.
-- Lose you: he goes quiet and searches where you could be by now (Mind).  Hear you run: he comes, by a way you can't see.
-- No Roblox objects in here, only numbers, so whole chases can be played out in a test.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Beat = require(Shared:WaitForChild("Shared"):WaitForChild("Beat"))
local Pace = require(Shared:WaitForChild("Shared"):WaitForChild("Pace"))
local Kill = require(Shared:WaitForChild("Shared"):WaitForChild("Kill"))
local Ways = require(script.Parent:WaitForChild("Ways"))
local Mind = require(script.Parent:WaitForChild("Mind"))

export type Person = { id: number, x: number, z: number, speed: number, vx: number?, vz: number? }

local Brain = {}
Brain.__index = Brain

local SEES = 120 -- studs, down a long hallway
local SIDE = math.rad(112) -- how far round he can see without turning
local HEARS = 62 -- somebody running, even behind walls
local STEPS = 12 -- somebody walking; more when he stands still and listens
local KNOWS = 0.55 -- seconds he still knows where you are after you turn a corner
local TRUSTS = 2.4 -- then he runs on to where you should be by now.  Nobody there, or this long blind: he has lost you
local SOONER = 0.9 -- he only goes round if it gets him to you this many seconds earlier
local TURNS = 145 -- degrees a second while he runs: straight ahead he beats you, corners are your chance
local CLOSE = 10 -- while he chases, he hears you running this close, so a corner alone doesn't lose him
local TOUCH = 3.4 -- middle of him to middle of you
local REACH = 6.5 -- this close for a second in all, and his arms get you anyway
local HOT = 20 -- seconds he keeps searching hard after the last sight or sound of you
local QUIET = 45 -- this long with nothing, and he gets a feeling which part of the place you are in
local FAST, LOPE, SLOW = 25.2, 14.1, 3.05 -- his three gaits, studs a second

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
		clue = -99, heard = 0, near = 0, at = nil :: any, plan_ = nil :: any, quiet = now, random = random, goal = 0, sure = 0, cut = 0, checks = false, last = nil :: number?, mind = Mind.new(random),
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

function Brain:sees(p: Person): boolean
	local dx, dz = p.x - self.x, p.z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > SEES then return false end
	if d > 9 and self.mode ~= "run" and math.abs(wrap(toward(dx, dz) - self.yaw)) > SIDE then return false end
	return Place.clear(self.x, self.z, p.x, p.z)
end

function Brain:follow(x: number, z: number)
	self.way, self.step = Place.way(self.x, self.z, x, z), 1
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
	self.x, self.z = Place.push(self.x - math.sin(self.yaw) * far, self.z - math.cos(self.yaw) * far, Place.girth - 0.15)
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
				local v = far(n, to)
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

-- the way to somebody he can see or hear: straight at them, or round the other side if that gets them sooner
function Brain:hunt(x: number, z: number, vx: number, vz: number)
	local dx, dz = x - self.x, z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	-- a moment ahead of you, if there is no wall there
	local t = math.min(d / FAST, 0.6)
	local ax, az = x + vx * t, z + vz * t
	if not Place.clear(x, z, ax, az, 1) then ax, az = x, z end
	local open = Place.clear(self.x, self.z, x, z)
	if d < 14 or (open and d < 22) then
		self.cut = 0
		self:follow(ax, az)
		return
	end
	local you, me = Ways.at(x, z), Ways.at(self.x, self.z)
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
	for _ = 1, 14 do
		local c = self.random:NextInteger(1, Ways.count)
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
			if Place.clear(x, z, Ways.x[list[q]], Ways.z[list[q]], Place.girth - 0.1) then k = q break end
		end
		local m = list[k]
		if k == i and not Place.clear(x, z, Ways.x[m], Ways.z[m], Place.girth - 0.1) then
			for _, p in Place.way(x, z, Ways.x[m], Ways.z[m]) or {} do table.insert(way, p) end
		else
			table.insert(way, { Ways.x[m], Ways.z[m] })
		end
		x, z = Ways.x[m], Ways.z[m]
		i = k + 1
	end
	self.way, self.step = way, 1
end

-- eyes and ears, ten times a second
function Brain:sense(now: number, people: { Person }): (Person?, Person?)
	local mode = self.mode
	local seen, best = nil :: Person?, math.huge
	for _, p in people do
		if self:sees(p) then
			local d = (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2
			-- the one he is after counts as closer: he doesn't let go because somebody else walks past
			if mode == "run" and p.id == self.who then d *= 0.35 end
			if d < best then best, seen = d, p end
		end
	end
	if seen then return seen, nil end
	local heard = nil :: Person?
	best = math.huge
	local still = mode == "stand" or mode == "rest" or mode == "halt"
	for _, p in people do
		local d = math.sqrt((p.x - self.x) ^ 2 + (p.z - self.z) ^ 2)
		local reach = p.speed > Pace.loud and HEARS or p.speed > 2 and (still and STEPS * 1.6 or STEPS) or 0
		if d < reach and d / reach < best then best, heard = d / reach, p end
	end
	return nil, heard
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
			self.who, self.clue, self.quiet = 0, -99, now
			self.wait = now + self.random:NextNumber(5, 10)
			self.mind:blank()
			self:enter("halt", self.since + plan.stomp, "done with you")
		end
		return
	end

	if now >= self.look then
		local gap = math.min(0.3, now - self.look + 0.1)
		self.look = now + 0.1
		local seen, heard = self:sense(now, people)
		local here = Ways.at(self.x, self.z)
		if seen and mode == "halt" and t < 0.45 then seen, heard, self.look = nil, nil, now end -- finish stopping first, or it looks like a hiccup
		if seen then
			if self.mode ~= "run" then
				if now - self.clue < HOT then self.mind:learn(seen.x, seen.z) end
				self.who, self.near = seen.id, 0
				self.plan, self.cut = 0, 0
				self:gait("run", now, string.format("saw you %.0f studs away", math.sqrt((seen.x - self.x) ^ 2 + (seen.z - self.z) ^ 2)))
				mode, t = "run", 0
			elseif seen.id ~= self.who then
				self.who, self.plan = seen.id, 0
			end
			self.seenAt, self.clue, self.quiet = now, now, now
			self.lx, self.lz, self.lvx, self.lvz = seen.x, seen.z, seen.vx or 0, seen.vz or 0
		else
			if heard then
				local d = math.sqrt((heard.x - self.x) ^ 2 + (heard.z - self.z) ^ 2)
				if mode == "run" and heard.id == self.who and (d < CLOSE or now - self.seenAt < KNOWS) then
					-- right behind the wall: as good as seeing you
					self.seenAt, self.clue = now, now
					self.lx, self.lz, self.lvx, self.lvz = heard.x, heard.z, heard.vx or 0, heard.vz or 0
				elseif mode ~= "run" and now > self.heard then
					self.heard = now + 0.5
					self.clue, self.quiet = now, now
					self.mind:fix(heard.x, heard.z, heard.vx or 0, heard.vz or 0, d * 0.16, here)
					-- he heads for the sound, and stays on that way unless it has moved
					local there = self.mind.at[1]
					if mode ~= "prowl" or self.goal == 0 or Ways.far(self.goal, there) > 14 then
						self.goal = there
						self:sneak(there)
					end
					self.plan = now + 1.5
					if mode ~= "prowl" and (mode == "walk" or t > 0.5) then
						self:gait("prowl", now, string.format("heard you %.0f studs away", d))
						mode, t = "prowl", 0
					end
				end
			end
			if mode ~= "run" then
				self.muse += gap
				if self.muse >= 0.2 then
					self.mind:think(self.muse, here)
					self.muse = 0
				end
				local x, z, yaw = self.x, self.z, self.yaw
				self.mind:strike(here, function(m: number): boolean
					if m == here then return true end
					if not Ways.sees(here, m) or Ways.far(here, m) > SEES then return false end
					local dx, dz = Ways.x[m] - x, Ways.z[m] - z
					return dx * dx + dz * dz < 81 or math.abs(wrap(toward(dx, dz) - yaw)) < SIDE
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
		if prey and blind < KNOWS then self.lx, self.lz, self.lvx, self.lvz = prey.x, prey.z, prey.vx or 0, prey.vz or 0 end
		if not prey then
			self.who = 0
			self.mind:blank()
			self:gait("prowl", now, "you are gone")
			return
		end
		if blind < KNOWS then self.stopAt = nil
		elseif not self.stopAt and (blind >= TRUSTS or self.checks and self:left() < 4.5) then
			self.stopAt = self.since + Beat.nextStop("run", t, self.from)
		end
		if self.stopAt and now >= self.stopAt then
			-- lost you.  The scream cuts off, he stops dead and listens.  Now he has to think
			self.who = 0
			self.mind:fix(self.lx + self.lvx * 0.6, self.lz + self.lvz * 0.6, self.lvx, self.lvz, 10, Ways.at(self.x, self.z))
			self.mind:learn(self.lx, self.lz)
			self.goal, self.plan, self.muse = 0, 0, 0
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
				self.cut, self.checks = 0, true
				local gx, gz = Place.push(self.lx + self.lvx * blind * 0.8, self.lz + self.lvz * blind * 0.8, Place.girth)
				if not Place.clear(self.lx, self.lz, gx, gz, 0.5) then gx, gz = self.lx, self.lz end
				self:follow(gx, gz)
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
		if now >= self.plan or self:left() < 4 or self.goal == 0 then
			self.plan = now + 1
			local here = Ways.at(self.x, self.z)
			local old = self.goal
			self.goal, self.sure = self.mind:best(here, old > 0 and old or nil)
			if self.goal ~= old or self:left() < 4 then self:sneak(self.goal) end
		end
		self:go("prowl", now, dt, math.rad(200), 0.2)
		if now - self.clue > HOT and now > self.wait then
			self.wait = now + self.random:NextNumber(9, 18)
			self.quiet = math.max(self.quiet, now - QUIET * 0.4)
			self:gait("walk", now, "gave up looking hard")
		end
	elseif mode == "walk" then
		if now >= self.plan or self:left() < 3 then
			self.plan = now + 2.5
			local old = self.goal
			self.goal, self.sure = self.mind:best(Ways.at(self.x, self.z), old > 0 and old or nil)
			if self.goal ~= old or self:left() < 3 then self:follow(Ways.x[self.goal], Ways.z[self.goal]) end
		end
		self:go("walk", now, dt, math.rad(90), 0.10)
		if now - self.quiet > QUIET then
			-- a feeling: roughly which part of the place somebody is in, never where
			self.quiet = now - QUIET * 0.5
			local p = #people > 0 and people[self.random:NextInteger(1, #people)] or nil
			if p then
				self.mind:fix(p.x, p.z, 0, 0, 34, Ways.at(self.x, self.z))
				self.goal, self.plan, self.wait = 0, 0, now + 14
				self:gait("prowl", now, "has a feeling")
				return
			end
		end
		if now > self.wait then self.stopAt = self.stopAt or self.since + Beat.nextStop("walk", t, self.from) end
		if self.stopAt and now >= self.stopAt then
			self.wait = now + self.random:NextNumber(3.2, 5)
			self:enter("rest", self.stopAt, "listens")
		end
	elseif mode == "rest" or mode == "stand" or mode == "halt" then
		if self.plan_ then
			self.x, self.z = Kill.at(self.plan_, self.plan_.stomp + t)
		elseif mode ~= "stand" then
			-- the last bit of the step carries him forward
			local far = Beat.settles(mode, t, dt)
			self.x, self.z = Place.push(self.x - math.sin(self.yaw) * far, self.z - math.cos(self.yaw) * far, Place.girth - 0.15)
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
