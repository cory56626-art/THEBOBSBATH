--!strict
-- What Remainder does.  He is just there: he walks, he stands, he sees you, he looks at you, he runs.
-- No Roblox objects in here, only numbers, so whole chases can be played out in a test.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Beat = require(Shared:WaitForChild("Shared"):WaitForChild("Beat"))
local Pace = require(Shared:WaitForChild("Shared"):WaitForChild("Pace"))

export type Person = { id: number, x: number, z: number, speed: number }

local Brain = {}
Brain.__index = Brain

local SEES = 120 -- studs, down a long hallway
local SIDE = math.rad(112) -- how far round he can see without turning
local HEARS = 45 -- somebody running, even behind a wall
local SURE = 1.7 -- for the first seconds of a chase he always knows where you are
local CLOSE = 16 -- while he chases, he hears you running this close even when he can't see you.  Walk, and he loses you
local TOUCH = 3.4 -- middle of him to middle of you
local KNOWS = 0.6 -- seconds he still knows where you went after you turn a corner

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function toward(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end
Brain.wrap, Brain.toward, Brain.TOUCH = wrap, toward, TOUCH

function Brain.new(x: number, z: number, yaw: number, now: number, random: any)
	local self = setmetatable({
		x = x, z = z, yaw = yaw, mode = "stand", since = now, who = 0, turn = 0, count = 1,
		wait = now + 4, way = nil :: any, step = 1, look = 0, plan = 0, spotted = 0, seenAt = -99, lx = 0, lz = 0, stopAt = nil :: number?,
		heard = 0, near = 0, quiet = now, random = random, stuck = 0, sx = x, sz = z,
	}, Brain)
	return self
end

function Brain:enter(mode: string, at: number)
	if self.mode == "run" or self.mode == "catch" then self.quiet = at end
	self.mode, self.since, self.stopAt = mode, at, nil
	self.count += 1
end

function Brain:sees(p: Person): boolean
	local dx, dz = p.x - self.x, p.z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > SEES then return false end
	local facing = self.yaw + (self.mode == "notice" and self.turn or 0)
	if d > 9 and self.mode ~= "run" and math.abs(wrap(toward(dx, dz) - facing)) > SIDE then return false end
	return Place.clear(self.x, self.z, p.x, p.z)
end

function Brain:nearest(people: { Person }): (Person?, number)
	local best, who = math.huge, nil
	for _, p in people do
		if self:sees(p) then
			local d = (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2
			if d < best then best, who = d, p end
		end
	end
	return who, math.sqrt(best)
end

-- somewhere to wander to, usually not far from somebody
function Brain:wander(now: number, people: { Person })
	local r = self.random
	local p = #people > 0 and people[r:NextInteger(1, #people)] or nil
	local best, spot = math.huge, Place.spots[1]
	-- the longer it has been quiet, the closer he comes
	local quiet = now - self.quiet
	local want = p and math.max(4, r:NextNumber(24, 56) - quiet * 0.8) or 60
	for _ = 1, 14 do
		local s = Place.spots[r:NextInteger(1, #Place.spots)]
		local d = p and math.sqrt((s[1] - p.x) ^ 2 + (s[2] - p.z) ^ 2) or 60
		local own = math.sqrt((s[1] - self.x) ^ 2 + (s[2] - self.z) ^ 2)
		local score = math.abs(d - want) + (own < 15 and 60 or 0)
		if score < best then best, spot = score, s end
	end
	self.way, self.step = Place.way(self.x, self.z, spot[1], spot[2]), 1
	self.wait = now + r:NextNumber(12, 26)
end

-- one stride along the way.  He always moves the way he faces, so his feet never slide sideways.
function Brain:go(kind: string, now: number, dt: number, rate: number, low: number)
	local way = self.way
	if not way then return end
	local far = Beat.covers(kind, now - self.since, dt)
	local p = way[self.step]
	local reach = kind == "run" and 2.4 or 1.2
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
	self.who, self.spotted, self.near = id, 0, 0
	self:enter("catch", now)
end
Brain.HOLDS = 8.4 -- from the touch until the tape is over

function Brain:step_(now: number, dt: number, people: { Person })
	local mode, t = self.mode, now - self.since
	if mode == "catch" then
		if t > Brain.HOLDS then
			self.who = 0
			self.wait = now + 2.5
			self:enter("stand", now)
		end
		return
	end

	-- eyes, ten times a second
	local seen, d
	if now >= self.look then
		self.look = now + 0.1
		seen, d = self:nearest(people)
		if seen then
			if mode ~= "run" or seen.id == self.who or now - self.seenAt > 0.8 or d < 12 then
				self.spotted, self.seenAt, self.lx, self.lz = seen.id, now, seen.x, seen.z
				if mode == "run" then self.who = seen.id end
			end
		end
		-- ears: somebody running close by, on the other side of a wall
		if not seen and (mode == "walk" or mode == "stand") and now > self.heard then
			for _, p in people do
				if p.speed > Pace.loud and (p.x - self.x) ^ 2 + (p.z - self.z) ^ 2 < HEARS * HEARS then
					self.heard = now + 4
					self.way, self.step = Place.way(self.x, self.z, p.x, p.z), 1
					self.wait = math.max(self.wait, now + 9)
					if mode == "stand" and t > 1 then self:enter("walk", now) end
					break
				end
			end
		end
	end
	local him: Person? = nil
	for _, p in people do
		if p.id == self.spotted then him = p end
	end

	if mode == "walk" then
		self:go("walk", now, dt, math.rad(80), 0.10)
		if self.spotted ~= 0 and him then
			local near = (him.x - self.x) ^ 2 + (him.z - self.z) ^ 2 < 9 * 9
			if near then
				self.who = self.spotted
				self:enter("run", now)
				return
			end
			self.stopAt = self.stopAt or self.since + Beat.nextStop("walk", t)
		elseif self:left() < 3 or now > self.wait then
			self.stopAt = self.stopAt or self.since + Beat.nextStop("walk", t)
		end
		if self.stopAt and now >= self.stopAt then
			self.wait = now + self.random:NextNumber(3.5, 8)
			self:enter("rest", self.stopAt)
		end
	elseif mode == "rest" or mode == "stand" then
		if mode == "rest" then
			-- the last bit of the step carries him forward
			local far = Beat.settles("rest", t, dt)
			self.x, self.z = Place.push(self.x - math.sin(self.yaw) * far, self.z - math.cos(self.yaw) * far, Place.girth - 0.15)
		end
		if self.spotted ~= 0 and him then
			if t > (mode == "rest" and 1.15 or 0.35) then
				self.who = self.spotted
				self.turn = math.clamp(wrap(toward(self.lx - self.x, self.lz - self.z) - self.yaw), -SIDE, SIDE)
				self:enter("notice", now)
				self.bolt = nil
			end
		elseif mode == "rest" and t > 3 then
			self:enter("stand", now)
		elseif now > self.wait then
			self:wander(now, people)
			self:enter("walk", now)
		end
	elseif mode == "notice" then
		-- he looks at you.  Run, and he gives you one second.  Stand there, and he takes three.  Walk up to him, and he doesn't wait.
		if him and him.speed > Pace.loud then self.bolt = self.bolt or now end
		local close = him and (him.x - self.x) ^ 2 + (him.z - self.z) ^ 2 < 11 * 11
		if t > 3.4 or (self.bolt and now - self.bolt > 1.0 and t > 1.5) or (t > 0.8 and close) then
			self:enter("run", now)
			self.plan, self.stuck = 0, now
		end
		if not him then self:enter("stand", now); self.wait = now + 3 end
	elseif mode == "run" then
		if self.spotted ~= 0 and self.spotted ~= self.who then self.who = self.spotted end
		local prey: Person? = nil
		for _, p in people do
			if p.id == self.who then prey = p end
		end
		local blind = now - self.seenAt
		if prey and (blind < KNOWS or t < SURE or (prey.speed > Pace.loud and (prey.x - self.x) ^ 2 + (prey.z - self.z) ^ 2 < CLOSE * CLOSE)) then
			self.lx, self.lz = prey.x, prey.z
		end
		if now >= self.plan then
			self.plan = now + 0.2
			self.way, self.step = Place.way(self.x, self.z, self.lx, self.lz), 1
		end
		if self.stopAt == nil then
			local gone = (self.lx - self.x) ^ 2 + (self.lz - self.z) ^ 2 < 4.5 * 4.5
			if not prey or (t > SURE and ((blind > KNOWS and gone) or blind > 9)) then self.stopAt = self.since + Beat.nextStop("run", t) end
		elseif prey and blind < 0.3 then
			self.stopAt = nil
		end
		self:go("run", now, dt, math.rad(250), 0.25)
		-- a safety net: your own screen decides the touch, but standing inside him counts too
		if prey and (prey.x - self.x) ^ 2 + (prey.z - self.z) ^ 2 < 2.6 * 2.6 then
			self.near += dt
			if self.near > 0.35 then
				local fx, fz, fyaw = Place.face(prey.x, prey.z, self.x, self.z, self.yaw)
				self:catch(prey.id, fx, fz, fyaw, now)
				return
			end
		else
			self.near = 0
		end
		if self.stopAt and now >= self.stopAt then
			self.spotted, self.who = 0, 0
			self.wait = now + self.random:NextNumber(5, 8)
			self:enter("halt", self.stopAt)
		end
	elseif mode == "halt" then
		local far = Beat.settles("halt", t, dt)
		self.x, self.z = Place.push(self.x - math.sin(self.yaw) * far, self.z - math.cos(self.yaw) * far, Place.girth - 0.15)
		if t < 1.2 then self.spotted = 0 end
		if t > 3 or (t > 1.6 and self.spotted ~= 0) then self:enter("stand", now) end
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
