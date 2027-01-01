--!strict
-- The Still Life.  There is one of them, a big one, and it lives in the abandoned office and nowhere else (Office).
-- Far away at the end of a hallway somebody stands and smiles at you.  That is all he does.  Look at him through the camera, close up, and he starts to walk;
-- three seconds later he is as fast as he gets, which is a little faster than you (shared Still).  Come too near him and it is the same.
-- While nobody can see him he stands somewhere else: always a long way off, always where you are about to look.
-- After you he runs with his head, like the others (Hunt): where you will be, which way out you are making for, and when he has lost you, where you must be by now (Mind).
-- Doors don't slow him down.  He looks down over everything lower than he is.  He hears you run while he looks for you.  He never leaves the office: he stops at the way out and looks after you
local Storage = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Doors = require(Shared:WaitForChild("Doors"))
local Office = require(Shared:WaitForChild("Office"))
local Grip = require(Shared:WaitForChild("Grip"))
local Body = require(Shared:WaitForChild("Still"))
local Ways = require(script.Parent:WaitForChild("Ways"))
local Mind = require(script.Parent:WaitForChild("Mind"))
local Hunt = require(script.Parent:WaitForChild("Hunt"))

local Still = {}
Still.__index = Still
local AREA = Office.area
local IN = Place.girth + 0.5 -- so far he stays away from the edge of it
local NEAR, LONG = 38, 0.5 -- this near to him, and for so many seconds: he doesn't wait to be looked at
local VIEW = 84 -- studs: he only stands where somebody can see him from that far away
local PLACED = { 16, 30 } -- seconds he stays where he is, at least
local UNSEEN = 5 -- and nobody has been able to see him for so long
local WANT = { 120, 86, 62 } -- how far from you he would like to stand: every time a little nearer
local CALM = 9 -- seconds after he has lost you before he can be woken again
local KNOWS = 1.6 -- he still knows where you are, so long after he has lost sight of you
local LOSES = 2.6 -- and then he stops screaming, and looks for you
local STANDS = 9 -- unless you stood still: so long he goes on to where that was
local LOOKS = { 13, 19 } -- seconds
local SEEKS = 12.5 -- studs a second, while he looks for you
local EARS = 58 -- studs: he hears you run
local SOONER, SURE = 0.45, 4 -- he goes round another way if that gets him to you this much earlier, and only if he has you within so many seconds then
local DIRECT = 1.9 -- seconds: first of all he comes straight at you
local DIM = 0.3 -- darker than this he doesn't see somebody on their knees from far away
local IDLE = 4 -- seconds he tries to get to somebody where he doesn't fit
local GATE = 7 -- seconds he stands at the way out and looks after you
-- low: on your knees.  nook: in a crawl space
export type Person = { id: number, x: number, z: number, speed: number, yaw: number, torch: boolean, low: boolean, wet: boolean, tired: number?, lit: number?, vx: number?, vz: number?, nook: any? }

local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end
local function toward(dx: number, dz: number): number return math.atan2(-dx, -dz) end
local function inside(p: any): boolean return Office.inside(p.x, p.z) end
Still.inside = inside

-- WHERE HE STANDS: the places somebody can see from a long way off, and which way that is
type View = { x: number, z: number, ways: { { number } } }
local views: { View }? = nil
local function spots(): { View }
	if views then return views end
	local out: { View } = {}
	for i = AREA[1] // 12, AREA[3] // 12 - 1 do
		for j = AREA[2] // 12, AREA[4] // 12 - 1 do
			local s = Place.spot(i, j)
			if not Place.clear(s[1], s[2], s[1], s[2], 2.1) then continue end
			local ways = {}
			for k = 0, 15 do
				local a = k * math.pi / 8
				local dx, dz = -math.sin(a), -math.cos(a)
				local far = Place.reach(s[1], s[2], dx, dz, 200)
				-- from inside the office: he doesn't care who looks in from outside
				while far >= VIEW and not inside({ x = s[1] + dx * (far - 4), z = s[2] + dz * (far - 4) }) do far -= 6 end
				if far >= VIEW then table.insert(ways, { a, far }) end
			end
			if #ways > 0 then table.insert(out, { x = s[1], z = s[2], ways = ways }) end
		end
	end
	views = out
	return out
end
Still.spots = spots

function Still.new(random: any, now: number)
	local all = spots()
	local s = all[random:NextInteger(1, #all)]
	return setmetatable({
		random = random, mode = "stand", since = now, count = 0, who = 0, from = 0, x = s.x, z = s.z, yaw = s.ways[1][1], speed = 0, dir = s.ways[1][1],
		placed = now, till = 0, unseen = 0, visits = 0, calm = now + 4, close = 0, -- standing there
		best = nil :: any, tries = 0, -- the next place, while he looks for one
		way = nil :: { { number } }?, step = 1, stuck = 0, think = 0, cut = 0, goal = 0,
		saw = 0, kx = 0, kz = 0, vx = 0, vz = 0, blank = false, muse = 0, mind = nil :: any, looks = 0, -- after you
		idle = 0, gate = nil :: { number }?, at = nil :: any, why = "", edge = 0,
	}, Still)
end
function Still:enter(mode: string, now: number, why: string?)
	self.mode, self.since, self.why = mode, now, why or ""
	self.count += 1
	self.way, self.think, self.cut, self.stuck, self.idle = nil, 0, 0, 0, 0
end

-- can he see them?  He looks down over desks and thin walls.  In the dark, on your knees and far away, you are nothing; and while he only looks for you it is enough to be on your knees and keep still
function Still:sees(p: Person): boolean
	if not inside(p) then return false end
	local d = math.sqrt((p.x - self.x) ^ 2 + (p.z - self.z) ^ 2)
	if p.low and not p.torch and d > (self.mode == "seek" and p.speed < 2 and 21 or (p.lit or 1) < DIM and 44 or 999) then return false end
	return Place.over(self.x, self.z, Body.HEIGHT, p.x, p.z, p.low and 2.9 or 4.6)
end
local function find(people: { Person }, id: number): Person?
	for _, p in people do if p.id == id then return p end end
	return nil
end
-- could anybody be looking at that?
local function open(x: number, z: number, people: { Person }): boolean
	for _, p in people do if (p.x - x) ^ 2 + (p.z - z) ^ 2 < 330 * 330 and Place.clear(p.x, p.z, x, z) then return true end end
	return false
end

-- the next place to stand: out of everybody's sight now, and where somebody will look down a long hallway before long.  A few of them at a time
function Still:search(now: number, people: { Person }, t: Person)
	local r, all = self.random, spots()
	local want = WANT[math.min(#WANT, self.visits + 1)]
	for _ = 1, 3 do
		self.tries += 1
		local s = all[r:NextInteger(1, #all)]
		local d = math.sqrt((s.x - t.x) ^ 2 + (s.z - t.z) ^ 2)
		if d < want * 0.62 or d > 230 or (s.x - self.x) ^ 2 + (s.z - self.z) ^ 2 < 20 * 20 or open(s.x, s.z, people) then continue end
		local near = false
		for _, p in people do if (s.x - p.x) ^ 2 + (s.z - p.z) ^ 2 < 52 * 52 then near = true end end
		if near then continue end
		-- from how many of the places round you would you see him there, and how soon do you come past them?
		local seen, sx, sz = 0, 0, 0
		for _ = 1, 9 do
			local a, far = r:NextNumber(0, 2 * math.pi), r:NextNumber(10, 46)
			local x, z = t.x + math.cos(a) * far + (t.vx or 0) * 1.4, t.z + math.sin(a) * far + (t.vz or 0) * 1.4
			if Office.inside(x, z) and Place.clear(x, z, x, z, 1.2) and Place.clear(t.x, t.z, x, z) and Place.clear(s.x, s.z, x, z) then
				local w = 1 / (1 + far / 30)
				seen += w
				sx += x * w
				sz += z * w
			end
		end
		if seen <= 0 then continue end
		local score = seen - math.abs(d - want) / 60 + r:NextNumber(0, 0.5)
		if not self.best or score > self.best.score then self.best = { score = score, x = s.x, z = s.z, yaw = toward(sx / seen - s.x, sz / seen - s.z) } end
	end
end

function Still:stand(now: number, dt: number, people: { Person })
	self.speed = 0
	local t, best = nil, math.huge
	for _, p in people do
		if not inside(p) then continue end
		local d = (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2
		if d < best then t, best = p, d end
	end
	if not t then
		self.best, self.tries, self.close, self.visits = nil, 0, 0, 0
		return
	end
	t = t :: Person
	local seen = open(self.x, self.z, people)
	self.unseen = seen and 0 or self.unseen + dt
	-- too near
	self.close = now > self.calm and best < NEAR * NEAR and self:sees(t) and self.close + dt or 0
	if self.close > LONG then self:wake(t.id, now, "too near") return end
	-- and somewhere else, when nobody would know
	if self.unseen > UNSEEN and now > self.till then
		self:search(now, people, t)
		local b = self.best
		if self.tries > 90 and b and not open(b.x, b.z, people) then
			self.x, self.z, self.yaw, self.dir = b.x, b.z, b.yaw, b.yaw
			self.best, self.tries, self.till = nil, 0, now + self.random:NextNumber(PLACED[1], PLACED[2])
			self.unseen = 0
			self.visits += 1
			self:enter("stand", now, "stands somewhere else")
		elseif self.tries > 90 then
			self.best, self.tries = nil, 0
		end
	end
end
-- somebody looks at him close up through their camera
function Still:noticed(id: number, now: number, people: { Person }): boolean
	local t = find(people, id)
	if self.mode ~= "stand" or now < self.calm or not t or not inside(t) or not Place.clear(t.x, t.z, self.x, self.z) then return false end
	self:wake(id, now, "looked at")
	return true
end
-- from: how long he would have had to run already to be as fast as he is
function Still:wake(id: number, now: number, why: string?)
	self.who, self.from = id, 0
	if self.speed > 1 then
		while self.from < Body.WAKE and Body.speed(self.from) < self.speed do self.from += 0.05 end
	end
	self.saw, self.blank, self.goal = now, false, 0
	Hunt.fresh(id)
	self:enter("run", now, why)
end

-- a stretch of the way.  false: he is there
function Still:walk(dt: number, speed: number, rate: number): boolean
	local way = self.way
	local p = way and way[self.step]
	while p and self.step < #(way :: any) and (p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2 < 1.6 * 1.6 do
		self.step += 1
		p = (way :: any)[self.step]
	end
	local d = p and math.sqrt((p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2) or 0
	if not p or d < 0.9 then
		self.speed = math.max(0, self.speed - dt * 40)
		return false
	end
	local err = wrap(toward(p[1] - self.x, p[2] - self.z) - self.dir)
	self.dir = wrap(self.dir + math.clamp(err * (1 - math.exp(-dt * rate * 1.3)), -rate * dt, rate * dt))
	self.yaw = self.dir
	local want = speed * math.clamp(math.cos(err) * 1.25, 0.12, 1)
	self.speed += math.clamp(want - self.speed, -90 * dt, 60 * dt)
	-- as fast as it goes, the way he goes.  There is no door in front of him, only what is left of one
	local sx, sz = -math.sin(self.dir), -math.cos(self.dir)
	local far = 2.4 + self.speed * 0.07
	local b = Place.gate(self.x, self.z, self.x + sx * far, self.z + sz * far)
	if b then Doors.set(b.door, (self.mode == "back" and Doors.OPEN or Doors.GONE) * -Doors.side(b, self.x, self.z), 2) end
	local ox, oz = self.x, self.z
	local x, z = Place.push(ox + sx * self.speed * dt, oz + sz * self.speed * dt, Place.girth - 0.15)
	self.x, self.z = math.clamp(x, AREA[1] + IN, AREA[3] - IN), math.clamp(z, AREA[2] + IN, AREA[4] - IN)
	-- caught on something: think again
	local moved = math.sqrt((self.x - ox) ^ 2 + (self.z - oz) ^ 2)
	self.stuck = moved < self.speed * dt * 0.3 and self.stuck + dt or 0
	if self.stuck > 0.5 then self.goal, self.think, self.cut, self.stuck = 0, 0, 0, 0 end
	return true
end
function Still:to(x: number, z: number, now: number, every: number)
	if now < self.goal then return end
	self.goal = now + every
	x, z = math.clamp(x, AREA[1] + IN, AREA[3] - IN), math.clamp(z, AREA[2] + IN, AREA[4] - IN)
	if Place.clear(self.x, self.z, x, z, Place.girth - 0.1) then self.way = { { x, z } } else
		self.way = Place.way(self.x, self.z, x, z, AREA)
		if not self.way then
			-- between a table and a wall, where he doesn't fit: as near to it as he gets
			for _, q in Ways.near[Ways.at(x, z)] do
				local qx, qz = Ways.x[q], Ways.z[q]
				if inside({ x = qx, z = qz }) and Place.clear(qx, qz, x, z) then self.way = Place.way(self.x, self.z, qx, qz, AREA) end
				if self.way then break end
			end
			self.goal = now + math.max(every, 0.6)
		end
	end
	self.step = 1
end
-- somebody else he can see, now that the one he was after has gone
function Still:another(people: { Person }): Person?
	local best, pick = math.huge, nil
	for _, p in people do
		local d = (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2
		if p.id ~= self.who and d < best and d < 130 * 130 and self:sees(p) then best, pick = d, p end
	end
	return pick
end

function Still:run(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	local u = now - self.since + self.from
	if not t or not inside(t) then
		local o = self:another(people)
		if o then
			self:wake(o.id, now, "somebody else")
		elseif t then
			local w = Place.door(t.x, t.z)
			self.gate = { w[1] - w[3] * 4.5, w[2] - w[4] * 4.5, toward(w[3], w[4]) }
			self.edge = 0
			self:enter("edge", now, "got out")
		else self:enter("back", now, "gone") end
		return
	end
	local sees = self:sees(t)
	if sees then
		self.saw = now
		Hunt.watch(t.id, t.x, t.z, t.vx or 0, t.vz or 0, now)
	end
	local blind = now - self.saw
	-- you didn't move when he last saw you: then you are still there, and he runs all the way to it, even if that takes him round a corner
	local there = self.vx ^ 2 + self.vz ^ 2 < 9 and (self.kx - self.x) ^ 2 + (self.kz - self.z) ^ 2 > 10 * 10 and blind < STANDS and self.speed > 4
	if blind > LOSES and not there then
		self.looks = now + self.random:NextNumber(LOOKS[1], LOOKS[2])
		self:enter("seek", now, "lost them")
		return
	end
	if blind < KNOWS then self.kx, self.kz, self.vx, self.vz, self.blank = t.x, t.z, t.vx or 0, t.vz or 0, false end
	local speed = Body.speed(u)
	local here = Ways.at(self.x, self.z)
	if self.cut ~= 0 and Ways.about(here, self.cut) < 5 then self.cut, self.think = 0, 0 end
	if now >= self.think then
		self.think = now + 0.15
		local d = math.sqrt((self.kx - self.x) ^ 2 + (self.kz - self.z) ^ 2)
		-- not where you are but where you will be: a moment ahead of you, or round the other side and there before you
		local ahead = math.clamp(d / math.max(20, speed) * 0.8, 0, 0.9)
		local x, z = self.kx + self.vx * ahead, self.kz + self.vz * ahead
		if d < 7 or not Place.clear(self.kx, self.kz, x, z, Place.girth - 0.1) then x, z = self.kx, self.kz end
		if d < 13 or sees and d < 20 or u < DIRECT then self.cut = 0
		elseif Ways.known(Ways.at(t.x, t.z)) or d < 30 then self.cut = Hunt.plan(self, t.id, self.kx, self.kz, self.vx, self.vz, math.max(speed, 14), SOONER, 1, now, self.random, SURE) end
		if self.cut ~= 0 then x, z = Ways.x[self.cut], Ways.z[self.cut] end
		self.goal = 0
		self:to(x, z, now, 0.15)
	end
	self:walk(dt, speed, u < 1 and 5 or 8)
	-- and if he can't get to you at all, he doesn't stand there and scream for ever
	self.idle = u > 1 and self.speed < 1 and self.idle + dt or 0
	if self.idle > IDLE then
		self.calm = now + CALM
		self:enter("back", now, "can't get there")
	end
end
-- he has lost you.  He works out where you could have got to by now, and goes and looks there, the likeliest first
function Still:seek(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	if t and self:sees(t) then self:wake(t.id, now, "sees them again") return end
	local o = self:another(people)
	if o then self:wake(o.id, now, "sees somebody") return end
	if now > self.looks then self:enter("back", now, "gives up") return end
	local here = Ways.at(self.x, self.z)
	if now >= self.think then
		self.think = now + 0.25
		self.mind = self.mind or Mind.new(self.random, here)
		local mind = self.mind
		if not self.blank then
			self.blank, self.muse = true, now
			mind:fix(self.kx, self.kz, self.vx, self.vz, 4, here)
			mind:think(now - self.saw, here)
		end
		-- somebody runs
		for _, p in people do
			if inside(p) and p.speed > Pace.loud and (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2 < EARS * EARS then mind:fix(p.x, p.z, p.vx or 0, p.vz or 0, 9, here) break end
		end
		mind:think(now - self.muse, here)
		self.muse = now
		mind:strike(here, function(m: number): boolean return m == here or Ways.about(here, m) < 120 and Ways.sees(here, m) end)
		local to = mind:best(here)
		self.goal = 0
		self:to(Ways.x[to], Ways.z[to], now, 0.25)
	end
	self:walk(dt, SEEKS, 5)
end
-- you are out.  He stands in the doorway, as far as he goes, and looks after you
function Still:outside(now: number, dt: number, people: { Person })
	local o = self:another(people)
	local t = find(people, self.who)
	if t and inside(t) and self:sees(t) then o = t end
	if o then self:wake((o :: Person).id, now, "sees somebody") return end
	local g = self.gate :: { number }
	self:to(g[1], g[2], now, 0.4)
	if self.edge == 0 and self:walk(dt, math.min(Body.RUN, math.max(self.speed, SEEKS)), 8) and now - self.since < 12 then return end
	self.edge += dt
	self.speed = 0
	self.yaw = wrap(self.yaw + wrap(g[3] - self.yaw) * (1 - math.exp(-dt * 5)))
	self.dir = self.yaw
	if self.edge > GATE then self:enter("back", now, "they are gone") end
end
-- and then it is over.  He walks off, slowly, and the moment nobody sees him any more he only stands there again
function Still:back(now: number, dt: number, people: { Person })
	self.calm = math.max(self.calm, self.since + CALM)
	if now - self.since > 1.5 and not open(self.x, self.z, people) or now - self.since > 30 then
		self.till, self.unseen = now + 1, 0
		self.speed = 0
		self:enter("stand", now, "stands there")
		return
	end
	if now > self.calm then
		for _, p in people do
			if inside(p) and (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2 < NEAR * NEAR and self:sees(p) then self:wake(p.id, now, "too near") return end
		end
	end
	if now >= self.goal then
		local all = spots()
		local best, pick = -math.huge, nil
		for _ = 1, 8 do
			local s = all[self.random:NextInteger(1, #all)]
			local d = math.sqrt((s.x - self.x) ^ 2 + (s.z - self.z) ^ 2)
			if d > 20 and d < 120 then
				local score = (open(s.x, s.z, people) and 0 or 2) - d / 80
				if score > best then best, pick = score, s end
			end
		end
		if pick then self:to(pick.x, pick.z, now, 40) end
	end
	if not self:walk(dt, Body.WALK, 2.2) then self.goal = 0 end
end

-- for the test menu: he stands at one end of a long hallway.  Says where the other end is, and which way he is from there
function Still:show(now: number): (number, number, number)
	local all, r = spots(), self.random
	local best, pick, way = -math.huge, all[1], all[1].ways[1]
	for _ = 1, 60 do
		local s = all[r:NextInteger(1, #all)]
		for _, w in s.ways do
			local far = math.min(w[2], 150) - math.abs(w[2] - 130) * 0.3 + r:NextNumber(0, 30)
			if far > best then best, pick, way = far, s, w end
		end
	end
	self.x, self.z, self.yaw, self.dir, self.speed = pick.x, pick.z, way[1], way[1], 0
	self.best, self.tries, self.till, self.unseen, self.close, self.calm = nil, 0, now + PLACED[2], 0, 0, now
	self:enter("stand", now, "test menu")
	local d = math.min(way[2], 135) - 4
	return pick.x - math.sin(way[1]) * d, pick.z - math.cos(way[1]) * d, wrap(way[1] + math.pi)
end

-- he has reached somebody.  x, z, yaw: where he stands now (Grip.spot)
function Still:catch(t: { x: number, z: number, id: number }, x: number, z: number, yaw: number, now: number)
	self.who, self.at = t.id, { px = t.x, pz = t.z, x = x, z = z, yaw = yaw, round = Grip.round(x, z, yaw) }
	self.x, self.z, self.yaw, self.dir, self.speed = x, z, yaw, yaw, 0
	self:enter("catch", now)
end

-- once a frame
function Still:update(now: number, dt: number, people: { Person })
	local m = self.mode
	if m == "run" or m == "seek" then
		-- he gets to know the rooms round you before he needs them, a little at a time
		Ways.warm(self.kx ~= 0 and self.kx or self.x, self.kz ~= 0 and self.kz or self.z, 0.0012, false, false, true)
	end
	if m == "stand" then self:stand(now, dt, people)
	elseif m == "run" then self:run(now, dt, people)
	elseif m == "seek" then self:seek(now, dt, people)
	elseif m == "edge" then self:outside(now, dt, people)
	elseif m == "back" then self:back(now, dt, people)
	elseif m == "catch" and now - self.since > Grip.OFF + 0.6 then
		-- he puts himself up again, and goes
		local a = self.at
		self.yaw = wrap(a.yaw + a.round)
		self.dir = self.yaw
		self.calm = now + CALM
		self:enter("back", now, "has had them")
	end
end
return Still
