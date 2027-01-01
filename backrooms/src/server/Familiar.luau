--!strict
-- The Familiar: now and then somebody you know joins.  They walk up to you, duck up and down and flick their light the way people do when they mean well, and come along:
-- behind you, next to you, a little ahead.  They answer when you do it.  They sneak when you sneak, and when Remainder comes they run with you.  You can stand as near as you like.
-- It only waits.  After a minute or so it looks for the worst moment for you (Familiar:chance) and stops pretending (Tall): far too tall, and as fast as you.
-- It gives up after a while, is your friend again, and walks away as if nothing had happened.  There is never more than one, and it never turns on you while Remainder is here (Main).
local Storage = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Doors = require(Shared:WaitForChild("Doors"))
local Finds = require(Shared:WaitForChild("Finds"))
local Power = require(Shared:WaitForChild("Power"))
local Tall = require(Shared:WaitForChild("Tall"))

local Familiar = {}
Familiar.__index = Familiar
Familiar.FIRST = 300 -- seconds somebody has to have been here before it comes for them
Familiar.AGAIN = { 330, 560 } -- and from one visit to the next
Familiar.PATIENCE = { 40, 90 } -- seconds near you until it has had enough
local FROM, TO = 58, 118 -- how far from you it comes in, out of everybody's sight
local GAP = { 6, 13 } -- how far behind you it stays
local ROOM = 3.1 -- two people can't stand in the same place
local WORST, LESS = 2.3, 45 -- how bad your moment has to be (chance).  Every second it asks for less, and after so many of them it takes any
local AFTER = 14 -- seconds after Remainder has gone before it may turn on you
local CHASE = 25 -- seconds
local KNOWS = 1.8 -- it still knows where you are, so long after it has lost sight of you
local LOST = 6.5 -- and it gives up after that long without seeing you
local LOOKS = 0.62 -- radians off the middle of your picture: it is in it
local TWICE = 1.7 -- seconds: that often in that time, and it was meant for somebody
local ALONE = 12 -- seconds you are somewhere it doesn't go, and it leaves
-- it has nothing to do in these, and the pool rooms
local NOT: { [string]: boolean } = { pits = true, green = true, court = true }
-- yaw: which way they look.  torch, low: what they do with their hands and knees
export type Person = { id: number, x: number, z: number, speed: number, yaw: number, torch: boolean, low: boolean, wet: boolean, tired: number?, lit: number?, vx: number?, vz: number? }
export type Threat = { x: number, z: number, after: number } -- Remainder, and who he runs after (0: nobody)

local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end
local function toward(dx: number, dz: number): number return math.atan2(-dx, -dz) end
local function off(x: number, z: number): boolean
	if Place.wet(x, z) then return true end
	local f = Finds.at(x, z)
	return f ~= nil and NOT[f.name] == true
end
Familiar.off = off

function Familiar.new(random: any)
	return setmetatable({
		random = random, mode = "none", since = 0, count = 0, who = 0, x = 0, z = 0, yaw = 0, pitch = 0, speed = 0, low = false, torch = false, late = -math.huge, -- late: when the last one went
		way = nil :: { { number } }?, step = 1, goal = 0, stuck = 0,
		dir = 0, -- which way it goes; yaw is which way it looks
		patience = 0, away = 0, met = nil :: number?, gap = 10, going = true, seen = 0,
		role = "behind", part = 0, side = 1, glance = 0, glances = false, calm = 0, -- where it walks, until when, and what it looks at meanwhile
		fled = nil :: number?, threat = nil :: Threat?, feared = -math.huge, scared = 0, cheer = 0,
		gaze = 0, tip = 0, look = 0, stroll = 0, queue = {} :: { any }, hers = { low = false, torch = false, lows = {} :: { number }, torches = {} :: { number }, since = 0 }, dark = 0, lit = 1, gloom = 0,
		kx = 0, kz = 0, vx = nil :: number?, vz = 0, saw = 0, chases = 0, at = nil :: any, wears = 0, -- wears: whose body it has taken, 0 your friend's
	}, Familiar)
end

function Familiar:enter(mode: string, now: number)
	self.mode, self.since = mode, now
	self.count += 1
	self.way, self.goal = nil, 0
end

local function sight(a: any, b: any): boolean return Place.clear(a.x, a.z, b.x, b.z) end
local function hidden(x: number, z: number, people: { any }, near: number): boolean
	for _, p in people do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < near * near or Place.clear(x, z, p.x, p.z) then return false end
	end
	return true
end

-- it comes in, somewhere behind a few walls.  false: there is nowhere to come from just now
function Familiar:come(now: number, t: Person, people: { Person }): boolean
	if off(t.x, t.z) then return false end
	local list = Place.around(t.x, t.z, FROM, TO)
	for _ = 1, 30 do
		local s = list[self.random:NextInteger(1, math.max(1, #list))]
		if not s or off(s[1], s[2]) or not hidden(s[1], s[2], people, FROM - 6) then continue end
		local way, long = Place.way(s[1], s[2], t.x, t.z)
		if not way or long > 260 then continue end
		self.x, self.z = s[1], s[2]
		self:enter("here", now)
		self.way, self.step, self.goal = way, 1, now + 2
		self.who, self.yaw, self.pitch, self.speed = t.id, toward(way[1][1] - s[1], way[1][2] - s[2]), 0, 0
		self.dir = self.yaw
		self.low, self.torch, self.patience, self.away, self.met = false, false, self.random:NextNumber(Familiar.PATIENCE[1], Familiar.PATIENCE[2]), 0, nil
		self.gap, self.going, self.seen, self.chases, self.wears = self.random:NextNumber(GAP[1], GAP[2]), true, 0, 0, 0
		self.look, self.stroll, self.gloom, self.dark, self.stuck, self.at = 0, 0, 0, 0, 0, nil
		self.role, self.part, self.glance, self.scared, self.cheer, self.calm, self.feared = "behind", 0, 0, 0, now + 30, 0, -math.huge
		self.queue, self.hers = {}, { low = t.low, torch = t.torch, lows = {}, torches = {}, since = now }
		return true
	end
	return false
end
-- not here any more
function Familiar:gone(now: number)
	if self.mode == "none" then return end
	self:enter("none", now)
	self.late = now
end

-- a stretch of the way.  eyes: what it looks at meanwhile, if not where it goes.  false: it is there
function Familiar:walk(dt: number, speed: number, rate: number, eyes: number?): boolean
	local way = self.way
	local p = way and way[self.step]
	while p and self.step < #(way :: any) and (p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2 < 1.5 * 1.5 do
		self.step += 1
		p = (way :: any)[self.step]
	end
	local d = p and math.sqrt((p[1] - self.x) ^ 2 + (p[2] - self.z) ^ 2) or 0
	if not p or d < 0.9 then
		self:stand(dt)
		return false
	end
	local err = wrap(toward(p[1] - self.x, p[2] - self.z) - self.dir)
	if self.speed < 1.5 then self.dir, err = self.dir + err, 0 end -- from standing, off in any direction
	self.dir = wrap(self.dir + math.clamp(err * (1 - math.exp(-dt * rate * 1.3)), -rate * dt * 1.4, rate * dt * 1.4))
	local to = eyes or self.dir
	self.yaw = wrap(self.yaw + math.clamp(wrap(to - self.yaw) * (1 - math.exp(-dt * rate)), -rate * dt, rate * dt))
	self.pitch += (-0.04 - self.pitch) * (1 - math.exp(-dt * 3))
	local want = speed * math.clamp(math.cos(err) * 1.2, 0.15, 1)
	self.speed += (want - self.speed) * (1 - math.exp(-dt * 7))
	local sx, sz = -math.sin(self.dir), -math.cos(self.dir)
	local far = 2.6 + self.speed * 0.06
	local b = Place.gate(self.x, self.z, self.x + sx * far, self.z + sz * far)
	if b then Doors.set(b.door, (self.mode == "chase" and Doors.GONE or Doors.OPEN) * -Doors.side(b, self.x, self.z), 1) end
	local ox, oz = self.x, self.z
	self.x, self.z = Place.dry(Place.push(self.x + sx * self.speed * dt, self.z + sz * self.speed * dt, Place.girth - 0.15))
	-- as far as it goes: it waits for you there
	if off(self.x, self.z) and not off(ox, oz) then
		self.x, self.z, self.speed = ox, oz, 0
		return true
	end
	-- caught on something: think again
	local moved = math.sqrt((self.x - ox) ^ 2 + (self.z - oz) ^ 2)
	self.stuck = moved < self.speed * dt * 0.3 and self.stuck + dt or 0
	if self.stuck > 0.6 then self.goal, self.stuck = 0, 0 end
	return true
end
function Familiar:stand(dt: number)
	self.speed = self.speed < 0.3 and 0 or self.speed * math.exp(-dt * 11)
	if self.speed > 0 then
		self.x, self.z = Place.dry(Place.push(self.x - math.sin(self.dir) * self.speed * dt, self.z - math.cos(self.dir) * self.speed * dt, Place.girth - 0.15))
	end
end
-- turn your head there, the way a thumb does it
function Familiar:face(dt: number, yaw: number, pitch: number, rate: number)
	self.yaw = wrap(self.yaw + wrap(yaw - self.yaw) * (1 - math.exp(-dt * rate)))
	self.pitch += (pitch - self.pitch) * (1 - math.exp(-dt * rate * 0.7))
end
function Familiar:to(x: number, z: number, now: number, every: number)
	if now < self.goal then return end
	self.goal = now + every
	local way = Place.way(self.x, self.z, x, z)
	self.way, self.step = way, 1
end

local function find(people: { Person }, id: number): Person?
	for _, p in people do if p.id == id then return p end end
	return nil
end
function Familiar:turn(p: Person, now: number)
	self.who, self.low, self.torch = p.id, false, false
	self.kx, self.kz, self.saw = p.x, p.z, now
	self.chases += 1
	self:enter("turn", now)
end

-- I come in peace: up and down, or the light on and off, as fast as a thumb can do it
function Familiar:wave(now: number, what: string)
	local r = self.random
	if #self.queue > 0 then return end
	local t, n = now, r:NextInteger(2, 4)
	local lit = self.torch
	if what ~= "torch" then
		for i = 1, 2 * n do
			table.insert(self.queue, { at = t, low = i % 2 == 1 })
			t += r:NextNumber(0.13, 0.2)
		end
	end
	if what ~= "low" then
		for i = 1, 2 * r:NextInteger(2, 4) do
			table.insert(self.queue, { at = t, torch = (i % 2 == 1) ~= lit })
			t += r:NextNumber(0.09, 0.15)
		end
	end
	self.cheer = t + r:NextNumber(14, 34)
end
-- what you do with your knees and your light, and its answer
function Familiar:answer(now: number, t: Person, sees: boolean)
	local h, r = self.hers, self.random
	local function often(list: { number }): boolean
		table.insert(list, now)
		while list[1] and now - list[1] > TWICE do table.remove(list, 1) end
		return #list >= 3
	end
	if t.low ~= h.low then
		h.low, h.since = t.low, now
		if often(h.lows) and sees then
			table.clear(h.lows)
			table.clear(self.queue)
			self:wave(now + r:NextNumber(0.35, 0.8), "low")
		end
	end
	if t.torch ~= h.torch then
		h.torch = t.torch
		if often(h.torches) and sees then
			table.clear(h.torches)
			table.clear(self.queue)
			self:wave(now + r:NextNumber(0.35, 0.8), "torch")
		elseif sees and #self.queue == 0 then
			table.insert(self.queue, { at = now + r:NextNumber(0.9, 1.9), torch = t.torch })
		end
	end
	-- you stay down: so does it
	if #self.queue == 0 and self.met and now - h.since > 1 and t.low ~= self.low and (sees or not t.low) then self.low = t.low end
	while self.queue[1] and now >= self.queue[1].at do
		local q = table.remove(self.queue, 1)
		if q.low ~= nil then self.low = q.low end
		if q.torch ~= nil then self.torch, self.gloom = q.torch, 0 end
	end
end

-- how bad this moment is for you: out of breath, alone, in the dark, with nowhere to go, and it right there
function Familiar:chance(t: Person, people: { Person }, d: number): number
	local alone, ways = 1, 0
	for _, p in people do
		if p.id ~= t.id and (p.x - t.x) ^ 2 + (p.z - t.z) ^ 2 < 80 * 80 then alone = 0 end
	end
	for i = 0, 7 do
		local a = i * math.pi / 4
		if Place.reach(t.x, t.z, math.sin(a), math.cos(a), 16) > 15 then ways += 1 end
	end
	return 1.2 * (t.tired or 0) + 0.7 * alone + ((t.lit or 1) < 0.3 and 0.5 or 0) + 0.8 * math.clamp((5 - ways) / 4, 0, 1) + 0.6 * math.clamp((26 - d) / 18, 0, 1) + (self.seen > 0.5 and 0.35 or 0)
end

-- still your friend
function Familiar:here(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	self.away = (not t or off(t.x, t.z)) and self.away + dt or 0
	if self.away > ALONE or not t and self.away > 3 then self:enter("leave", now) return end
	if not t then self:stand(dt) return end
	local r, he = self.random, self.threat
	local dx, dz = t.x - self.x, t.z - self.z
	local d = math.max(0.01, math.sqrt(dx * dx + dz * dz))
	local sees = d < 90 and sight(self, t)
	local watched = sees and math.abs(wrap(toward(-dx, -dz) - t.yaw)) < LOOKS
	self.seen = watched and self.seen + dt or 0
	local at = toward(dx, dz)

	-- Remainder.  He takes no notice of it at all, and that is the only thing it can't do anything about
	if he then
		self.feared = now
		local hx, hz = he.x - self.x, he.z - self.z
		local near = hx * hx + hz * hz < 75 * 75 and sight(self, he)
		if near or he.after == t.id then
			if self.scared == 0 then self.stroll, self.goal = 0, 0 end
			self.scared, self.fled = self.scared + dt, now
		elseif now - (self.fled or 0) > 2.5 then
			self.scared = 0
		end
		if self.scared > 0 then
			table.clear(self.queue)
			self.low = t.low and he.after == 0 and self.scared > 1
			if self.scared < 0.22 then
				-- what is that
				self:stand(dt)
				self:face(dt, toward(hx, hz), 0.1, 11)
				return
			end
			-- and now and then a look over its shoulder
			if now > self.glance then self.glance, self.glances = now + (self.glances and r:NextNumber(1.3, 2.6) or 0.45), not self.glances end
			local eyes = self.glances and near and toward(hx, hz) or nil
			local v = math.max(0.01, t.speed)
			if t.speed > 6 or he.after == t.id and d > 9 then
				-- with you, half a step to the side
				local ux, uz = (t.vx or 0) / v, (t.vz or 0) / v
				local x, z = t.x + ux * 5 - uz * 4 * self.side, t.z + uz * 5 + ux * 4 * self.side
				if t.speed < 6 or not Place.walks(t.x, t.z, x, z) then x, z = t.x, t.z end
				self.goal, self.stroll = math.min(self.goal, now + 0.25), 0
				self:to(x, z, now, 0.25)
				self:walk(dt, math.clamp(t.speed + (d - 5) * 0.7, Pace.walk, Pace.run + Pace.RUSH), 9, eyes)
			else
				-- you just stand there: away from him, and it wants you to come
				if now > self.stroll then
					local best, pick = -math.huge, nil
					local list = Place.around(t.x, t.z, 6, 40)
					for _ = 1, 16 do
						local s = list[r:NextInteger(1, math.max(1, #list))]
						if not s or off(s[1], s[2]) then continue end
						local score = math.sqrt((s[1] - he.x) ^ 2 + (s[2] - he.z) ^ 2) + (Place.clear(s[1], s[2], he.x, he.z) and 0 or 30)
						if score > best then best, pick = score, s end
					end
					if pick then
						self.goal, self.stroll = 0, now + 3
						self:to(pick[1], pick[2], now, 99)
					end
				end
				if not self:walk(dt, Pace.run, 9, eyes) then
					self:face(dt, at, 0, 8)
					if sees and now > self.cheer - 12 then self:wave(now, "torch") end
					self:answer(now, t, sees)
				end
			end
			return
		end
	else
		self.scared = 0
	end

	if d < 62 then self.patience -= dt end
	if not he and now - self.feared > AFTER and sees and d < 30 and self.patience < 0 and not off(t.x, t.z) and #self.queue == 0 then
		if now > self.calm then
			self.calm = now + 0.4
			if self:chance(t, people, d) > WORST * (1 + self.patience / LESS) then self:turn(t, now) return end
		end
	end
	if self.patience < -120 then self:enter("leave", now) return end

	self:answer(now, t, sees)
	-- it can't see in the dark any better than you, or so it looks
	if now > self.dark then self.dark, self.lit = now + 0.4, Power.level(self.x, self.z) end
	self.gloom = (self.lit < 0.3) ~= self.torch and self.gloom + dt or 0
	if #self.queue == 0 and self.gloom > (self.torch and 7 or 1.6) and not (self.torch and t.torch) then self.torch, self.gloom = not self.torch, 0 end

	-- hello
	if not self.met and sees and d < 22 then
		self.met, self.going = now, false
		self:wave(now + 0.6, "both")
	end
	if self.met and now - self.met < 2.6 then
		self:stand(dt)
		self:face(dt, at, 0, 8)
		return
	end
	-- two people can't stand in the same place: it makes room
	if d < ROOM then
		local x, z = Place.dry(Place.push(t.x - dx / d * ROOM, t.z - dz / d * ROOM, Place.girth - 0.15))
		local far = math.sqrt((x - self.x) ^ 2 + (z - self.z) ^ 2)
		local k = math.min(1, 15 * dt / math.max(0.01, far))
		self.x, self.z = self.x + (x - self.x) * k, self.z + (z - self.z) * k
	end

	-- WHERE IT WALKS: behind you, next to you, or a little ahead, and after a while somewhere else
	if now > self.part then
		self.part = now + r:NextNumber(7, 18)
		local n = r:NextNumber(0, 1)
		self.role, self.side = n < 0.45 and "behind" or n < 0.8 and "beside" or "ahead", r:NextNumber(0, 1) < 0.5 and -1 or 1
		self.gap = r:NextNumber(GAP[1], GAP[2])
	end
	if now > self.glance then
		self.glances = not self.glances
		self.glance = now + (self.glances and r:NextNumber(0.6, 1.7) or r:NextNumber(1.5, 5))
	end
	local v = math.max(0.01, t.speed)
	local moving = t.speed > 3
	local x, z, near = t.x, t.z, self.gap
	if moving and self.role ~= "behind" and sees then
		local ux, uz = (t.vx or 0) / v, (t.vz or 0) / v
		local a, b = 3, 5.2 * self.side
		if self.role == "ahead" then a, b = 13, 1.5 * self.side end
		local px, pz = t.x + ux * a - uz * b, t.z + uz * a + ux * b
		if Place.walks(t.x, t.z, px, pz) then x, z, near = px, pz, 1.6 end
	elseif not moving then
		near = math.min(near, 8)
	end
	local far = math.sqrt((x - self.x) ^ 2 + (z - self.z) ^ 2)
	if self.going then
		if far < near and (sees or near < 2) then
			self.going, self.stroll, self.look = false, now + r:NextNumber(3, 8), 0
		end
	elseif not sees or far > near + (moving and 2 or 5) then
		self.going, self.goal = true, 0
	end
	if self.going then
		self:to(x, z, now, moving and 0.35 or 0.7)
		-- as fast as you, and a little faster until it has caught up
		local speed = d > 45 and Pace.run or self.low and Pace.crouch or math.clamp(math.max(t.speed, Pace.walk) + (far - near) * 0.5, Pace.walk, Pace.run)
		if speed < 17 and not self.low then speed = math.min(speed, 14) end
		self:walk(dt, speed, 8, self.glances and sees and d < 30 and at or nil)
		return
	end
	-- you have stopped.  Now and then it is glad to see you
	if sees and d < 20 and now > self.cheer then self:wave(now, ({ "low", "torch", "both" })[r:NextInteger(1, 3)]) end
	if #self.queue > 0 then
		self:stand(dt)
		self:face(dt, at, 0, 8)
		return
	end
	-- a few steps, and a look around
	if self.stroll < 0 then
		if not self:walk(dt, self.low and Pace.crouch or Pace.walk, 7) then self.stroll, self.look = now + r:NextNumber(3, 9), 0 end
		return
	end
	if now > self.stroll then
		-- anywhere round you, not always the same two places
		local a, far_ = r:NextNumber(0, 2 * math.pi), r:NextNumber(4.5, 13)
		local s = { t.x + math.sin(a) * far_, t.z + math.cos(a) * far_ }
		self.stroll = now + 0.3
		if not off(s[1], s[2]) and Place.walks(self.x, self.z, s[1], s[2]) and (s[1] - self.x) ^ 2 + (s[2] - self.z) ^ 2 > 9 then self.way, self.step, self.stroll = { s }, 1, -1 end
		return
	end
	self:stand(dt)
	if now > self.look then
		self.look = now + r:NextNumber(0.7, 2.8)
		local n = r:NextNumber(0, 1)
		-- you, what you are looking at, or anything
		self.gaze = n < 0.45 and at or n < 0.7 and t.yaw or self.yaw + r:NextNumber(-1.9, 1.9)
		self.tip = r:NextNumber(-0.22, 0.12)
	end
	self:face(dt, self.seen > 0.5 and self.glances and at or self.gaze, self.tip, 6)
end

function Familiar:chase(now: number, dt: number, people: { Person })
	local t = find(people, self.who)
	if not t or off(t.x, t.z) or now - self.since > CHASE then self:enter("leave", now) return end
	if sight(self, t) then self.saw = now end
	if now - self.saw < KNOWS then
		-- not where you are but where you will be, and it cuts the corner
		local d = math.sqrt((t.x - self.x) ^ 2 + (t.z - self.z) ^ 2)
		local ahead = math.clamp(d / 34, 0, 0.9)
		self.kx, self.kz = t.x + (t.vx or 0) * ahead, t.z + (t.vz or 0) * ahead
		if d < 7 or not Place.walks(t.x, t.z, self.kx, self.kz) then self.kx, self.kz = t.x, t.z end
		self.vx, self.vz = t.vx or 0, t.vz or 0
	elseif self.vx then
		-- out of sight: you went on the way you were going
		local v = math.sqrt(self.vx ^ 2 + self.vz ^ 2)
		if v > 4 then
			local far = math.max(0, Place.reach(self.kx, self.kz, self.vx / v, self.vz / v, 34) - 2.5)
			self.kx, self.kz = self.kx + self.vx / v * far, self.kz + self.vz / v * far
		end
		self.vx = nil
	end
	if now - self.saw > LOST then self:enter("leave", now) return end
	-- straight at you where there is nothing in between
	if Place.walks(self.x, self.z, self.kx, self.kz) then
		self.way, self.step = { { self.kx, self.kz } }, 1
	else
		self:to(self.kx, self.kz, now, 0.3)
	end
	if not self:walk(dt, Tall.RUN, 9) and now - self.saw > KNOWS then
		-- you aren't here
		self:face(dt, self.yaw + 1.6, 0, 2)
	end
end
-- it has reached them.  x, z, yaw: where it stands now (Tall.spot)
function Familiar:catch(t: { x: number, z: number, id: number }, x: number, z: number, yaw: number, now: number)
	self.who, self.at = t.id, { px = t.x, pz = t.z, x = x, z = z, yaw = yaw }
	self.x, self.z, self.yaw, self.speed, self.pitch = x, z, yaw, 0, 0
	self:enter("catch", now)
end

-- as if nothing had happened
function Familiar:leave(now: number, dt: number, people: { Person })
	local u = now - self.since
	if self.chases > 0 and self.wears == 0 and u < Tall.BACK + 0.7 then self:stand(dt) return end
	if u > (self.wears ~= 0 and 14 or 4) and hidden(self.x, self.z, people, 30) or u > 60 then self:gone(now) return end
	if self.goal == 0 or not self.way or self.step >= #self.way and (self.way[#self.way][1] - self.x) ^ 2 + (self.way[#self.way][2] - self.z) ^ 2 < 2 then
		-- somewhere nobody can see
		local list, best, pick = Place.around(self.x, self.z, 24, 90), -math.huge, nil
		for _ = 1, 14 do
			local s = list[self.random:NextInteger(1, math.max(1, #list))]
			if not s or off(s[1], s[2]) then continue end
			local score = (hidden(s[1], s[2], people, 40) and 2 or 0) + self.random:NextNumber(0, 1)
			if score > best then best, pick = score, s end
		end
		if pick then
			self.goal = 0
			self:to(pick[1], pick[2], now, 999)
		end
	end
	if now > self.dark then self.dark, self.torch = now + 0.7, Power.level(self.x, self.z) < 0.3 end
	self:walk(dt, u > 20 and Pace.run or Pace.walk, 7)
end

-- once a frame.  he: Remainder, when he is anywhere
function Familiar:update(now: number, dt: number, people: { Person }, he: Threat?)
	self.threat = he
	local m = self.mode
	if m == "here" then self:here(now, dt, people)
	elseif m == "turn" then
		self:stand(dt)
		local t = find(people, self.who)
		if t then
			self:face(dt, toward(t.x - self.x, t.z - self.z), 0, 6)
			self.kx, self.kz, self.saw = t.x, t.z, now
		end
		if now - self.since > Tall.TURN then self:enter("chase", now) end
	elseif m == "chase" then self:chase(now, dt, people)
	elseif m == "catch" then
		local a, u = self.at, now - self.since
		local far = Tall.gone(u)
		self.x, self.z = a.x + math.sin(a.yaw) * far, a.z + math.cos(a.yaw) * far
		if u > Tall.GO - 0.4 then self.yaw = wrap(a.yaw + math.pi) end
		self.dir = self.yaw
		if u > Tall.OFF then
			-- it is you now
			self.wears, self.speed = self.who, Tall.STROLL
			self:enter("leave", now)
		end
	elseif m == "leave" then self:leave(now, dt, people)
	end
end
return Familiar
