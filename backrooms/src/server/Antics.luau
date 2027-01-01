--!strict
-- What people do who aren't thinking about it.  The Familiar does all of it while it is still somebody you know (Familiar):
-- it goes exploring, and when you come along it goes on and looks round for you, and waits when you stop; it taps left and right while it waits, and shows you the way with its light;
-- it runs into a wall, walks into a corner that leads nowhere and comes out again, looks into a crawl space; it stops dead in the middle of a run because something else is
-- on its other screen; it jumps when the light goes out, and when it has lost you it looks up and down the hallway and doesn't know.
local Storage = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Nooks = require(Shared:WaitForChild("Nooks"))
local Scenes = require(Shared:WaitForChild("Scenes"))

local PHONE, GONE = { 38, 95 }, { 3, 5 } -- seconds from one time it isn't at its screen to the next, and how long it is away
local BUMPS = { 11, 32 } -- seconds from one wall it runs into to the next, at least
local LONG = 150 -- studs on foot: no further than that to the next thing it wants to see
local ALONG = 1.1 -- seconds you have to be walking after it before it takes you along
local QUIT = 1.5 -- seconds you can stand still or be out of sight before it notices that nobody is coming
local pi = math.pi
local function wrap(a: number): number return (a + pi) % (2 * pi) - pi end
local function toward(dx: number, dz: number): number return math.atan2(-dx, -dz) end

return function(Familiar: any, off: (number, number) -> boolean, sight: (any, any) -> boolean)
	-- a new visit
	function Familiar:fresh(now: number)
		local r = self.random
		self.phone, self.idle, self.taps, self.tap, self.sweep = now + r:NextNumber(24, 60), 0, {}, 0, nil
		self.bumped, self.ahead = now + r:NextNumber(8, 20), 0
		self.tail, self.lone, self.tour, self.trip, self.peek, self.been = 0, 0, nil, "go", 0, {}
		self.blind, self.hunt, self.sx, self.sz = 0, 0, nil, nil
		self.shock, self.bright, self.dazed, self.squint = 0, 1, 0, 0
	end

	-- THE OTHER SCREEN.  In the middle of a run it stops dead, light on, and nothing of it moves; a few seconds later it goes on as if nothing had been.  true: it isn't there just now
	function Familiar:afk(now: number, dt: number, free: boolean): boolean
		if now < self.idle then
			self.speed = self.speed < 0.5 and 0 or self.speed * math.exp(-dt * 24)
			if self.speed > 0 then self:stand(0) end
			return true
		end
		if free and now > self.phone and self.speed > 8 then
			local r = self.random
			self.phone = now + r:NextNumber(PHONE[1], PHONE[2])
			self.idle = now + r:NextNumber(GONE[1], GONE[2])
			self.till += self.idle - now
			self.swipe, self.rest, self.taps = nil, self.idle, {}
			return true
		end
		return false
	end

	-- A, D, A, D: a few taps to one side and the other, never the same twice
	function Familiar:wiggle(now: number)
		local r = self.random
		if #self.taps > 0 or self.low then return end
		local t, side, out = now + r:NextNumber(0, 0.3), r:NextNumber(0, 1) < 0.5 and -1 or 1, {}
		for _ = 1, r:NextInteger(3, 7) do
			local long = r:NextNumber(0.09, 0.3)
			table.insert(out, { from = t, to = t + long, side = side })
			t += long + (r:NextNumber(0, 1) < 0.3 and r:NextNumber(0.12, 0.45) or r:NextNumber(0, 0.06))
			if r:NextNumber(0, 1) < 0.88 then side = -side end
		end
		self.taps = out
	end
	-- true: its thumb is on the stick for that
	function Familiar:taps_(now: number, dt: number): boolean
		local q = self.taps[1]
		if not q then return false end
		if now >= q.to then table.remove(self.taps, 1) end
		if now >= q.from and now < q.to then
			local x, z = self.x + math.cos(self.yaw) * 2.2 * q.side, self.z - math.sin(self.yaw) * 2.2 * q.side
			if Place.walks(self.x, self.z, x, z) and not off(x, z) then
				self.dir = wrap(self.yaw - q.side * pi / 2)
				self.speed += (Pace.walk - self.speed) * (1 - math.exp(-dt * 13))
				self:move(dt)
				return true
			end
		end
		self:stand(dt)
		return true
	end

	-- there.  Its light goes back and forth across the doorway it means
	function Familiar:point(yaw: number)
		if not self.sweep then self.sweep = { yaw = yaw, n = self.random:NextInteger(3, 6), side = self.random:NextNumber(0, 1) < 0.5 and -1 or 1 } end
	end
	-- true: its eyes are busy with that
	function Familiar:points(now: number): boolean
		local s, r = self.sweep, self.random
		if not s then return false end
		if self.swipe then self:eyes(now, self.yaw, self.pitch, 9) return true end
		if s.n <= 0 then self.sweep = nil return false end
		s.n -= 1
		s.side = -s.side
		if not self.torch and #self.queue == 0 then self.torch, self.bulb = true, true end
		local dy = wrap(s.yaw + s.side * r:NextNumber(0.2, 0.42) - self.yaw)
		self:push_(now, dy, -0.05 - self.pitch + r:NextNumber(-0.05, 0.05), 0.13 + 0.14 * math.abs(dy) + r:NextNumber(0, 0.06))
		return true
	end

	-- the light goes out
	function Familiar:startled(now: number, dt: number): boolean
		if self.lit < 0.16 and self.bright > 0.42 and self.met then
			local r = self.random
			self.shock = now + r:NextNumber(1.3, 2.3)
			self.swipe, self.taps, self.sweep = nil, {}, nil
			self.rest = now + r:NextNumber(0.18, 0.4)
			-- and it takes a moment to find the button
			self.torch, self.bulb, self.gloom, self.slow, self.flip = false, true, 0, r:NextNumber(0.5, 1.5), now + 40
			self.bright = self.lit
		end
		self.bright += (self.lit - self.bright) * (1 - math.exp(-dt * 0.5))
		if now >= self.shock then
			if self.shock > 0 then
				-- it would rather be with you now
				self.shock = 0
				self:set("with", now, self.random:NextNumber(8, 16))
				self.near, self.lag = 3.6, 7
			end
			return false
		end
		self:stand(dt)
		if self.swipe then self:eyes(now, self.yaw, 0, 9)
		elseif now > self.rest then
			local r = self.random
			self:push_(now, (r:NextNumber(0, 1) < 0.5 and -1 or 1) * r:NextNumber(0.7, 2), r:NextNumber(-0.1, 0.1), r:NextNumber(0.14, 0.26))
		end
		return true
	end

	-- your light right in its face: it looks away, and then it does the same to you
	function Familiar:dazzled(now: number, dt: number, t: any, at: number, d: number, watched: boolean): boolean
		local r = self.random
		local hit = watched and t.torch and d < 13 and math.abs(wrap(at + pi - t.yaw)) < 0.16
		self.dazed = hit and self.dazed + dt or 0
		if self.dazed > 1.5 and now > self.squint then
			self.squint, self.dazed = now + r:NextNumber(9, 26), -2
			if r:NextNumber(0, 1) < 0.6 then
				self:wiggle(now + 0.2)
			else
				self.torch, self.bulb, self.gloom = true, true, 0
			end
			self.swipe = nil
			self:push_(now, (r:NextNumber(0, 1) < 0.5 and -1 or 1) * r:NextNumber(0.8, 1.4), r:NextNumber(-0.2, 0.05), 0.2)
			self.look, self.you, self.tip = now + 3, true, 0.06
			return true
		end
		return false
	end

	-- WHAT IT WANTS TO SEE.  A room with something odd in it, a crawl space, or just somewhere it hasn't been, and sooner away from where it has come from
	function Familiar:sights(t: any): any
		local r = self.random
		local list = {}
		local ux, uz = self.x - t.x, self.z - t.z
		local u = math.max(0.1, math.sqrt(ux * ux + uz * uz))
		local function offer(x: number, z: number, want: number, yaw: number?, hole: any)
			local dx, dz = x - self.x, z - self.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 15 or d > 92 or off(x, z) then return end
			for _, b in self.been do if (b[1] - x) ^ 2 + (b[2] - z) ^ 2 < 200 then return end end
			table.insert(list, { x = x, z = z, yaw = yaw, hole = hole, score = want + r:NextNumber(0, 1.6) - d * 0.012 + 0.7 * (dx * ux + dz * uz) / (d * u) })
		end
		for _, b in Nooks.all do
			local d = b.door_
			if math.abs(d[1] - self.x) < 92 and math.abs(d[2] - self.z) < 92 then offer(d[1] + d[3] * 3, d[2] + d[4] * 3, 0.5, toward(-d[3], -d[4]), b) end
		end
		for _, s in Scenes.at do
			if math.abs(s.x - self.x) < 92 and math.abs(s.z - self.z) < 92 then
				local cx, cz = -1, -1
				for _ = 1, s.turn do cx, cz = -cz, cx end
				local p = Place.spot(s.x // 12, s.z // 12)
				offer(p[1], p[2], 0.9, toward(cx, cz), nil)
			end
		end
		local free = Place.around(self.x, self.z, 24, 90)
		for _ = 1, 12 do
			local s = free[r:NextInteger(1, math.max(1, #free))]
			if s then offer(s[1], s[2], 0.1, nil, nil) end
		end
		table.sort(list, function(a, b) return a.score > b.score end)
		for i = 1, math.min(3, #list) do
			local s = list[i]
			local way, long = Place.way(self.x, self.z, s.x, s.z)
			if way and long < LONG then
				s.way = way
				table.insert(self.been, { s.x, s.z })
				if #self.been > 7 then table.remove(self.been, 1) end
				return s
			end
		end
		return nil
	end

	-- EXPLORING, AND YOU ALONG WITH IT
	function Familiar:lead(now: number, dt: number, t: any, d: number, at: number, sees: boolean, moving: boolean)
		local r = self.random
		local coming = sees and d < 27 and moving
		if self.trip == "see" then
			-- what have we here
			local s = self.tour
			if now > self.peek then
				self.low, self.tour, self.trip = false, nil, "go"
				return
			end
			if s and s.hole and not self.low and now > self.from + 0.5 and now < self.peek - 0.6 then self.low = true end
			if self.low and now > self.peek - 0.5 then self.low = false end
			if not self:taps_(now, dt) then self:stand(dt) end
			self:eyes(now, s and s.yaw or self.gaze, s and s.hole and -0.2 or 0.02, s and s.hole and 0.1 or 0.3)
			return
		end
		if self.trip == "go" then
			self.lone = (coming or sees and d < 9) and 0 or self.lone + dt
			if not self.tour then
				self.tour = self:sights(t)
				if not self.tour then self.till = 0 return end
				self.way, self.step = self.tour.way, 1
				self.hurry, self.peek, self.from = t.speed > Pace.loud, now + r:NextNumber(1, 3), now
				-- this way
				local p = self.way[1]
				if sees and r:NextNumber(0, 1) < 0.6 then self:point(toward(p[1] - self.x, p[2] - self.z)) end
			end
			if self.sweep then
				self:stand(dt)
				self:points(now)
				return
			end
			if self.lone > QUIT then
				self.trip, self.from, self.peek = "wait", now, now + r:NextNumber(0.5, 1.4)
				self.waits, self.back = now + r:NextNumber(4, 9), 0
				return
			end
			if t.speed > Pace.loud then self.hurry = true elseif t.speed > 3 and d < 9 then self.hurry = false end
			-- are you still there?
			if now > self.peek then
				self.glances = not self.glances
				self.peek = now + (self.glances and r:NextNumber(0.35, 0.95) or r:NextNumber(1.9, 5.5))
			end
			if not self:go(now, dt, self.hurry, self.glances and at or nil) then
				self.trip, self.from, self.glances = "see", now, false
				self.gaze = self.tour.yaw or self.yaw + r:NextNumber(-1.6, 1.6)
				self.peek = now + (self.tour.hole and r:NextNumber(1.8, 3.6) or r:NextNumber(0.9, 3.2))
				if r:NextNumber(0, 1) < 0.3 then self:wiggle(now + 0.4) end
			end
			return
		end
		-- it waits for you: looks at you, taps about, shows you where
		self.back = (coming and d < 24) and self.back + dt or 0
		if self.back > 0.45 then
			local s = self.tour
			self.trip, self.lone, self.taps, self.sweep, self.glances = "go", 0, {}, nil, false
			if s then
				local way, long = Place.way(self.x, self.z, s.x, s.z)
				if way and long < LONG * 1.4 then self.way, self.step = way, 1 else self.tour = nil end
			end
			return
		end
		if now > self.waits then
			-- then not.  Up to you
			self.trip, self.tour = "go", nil
			self:set("with", now, r:NextNumber(5, 11))
			self.going, self.near, self.lag = true, r:NextNumber(3.6, 5.5), 9
			return
		end
		if now > self.peek and #self.taps == 0 and not self.sweep then
			self.peek = now + r:NextNumber(1, 2.6)
			local n = r:NextNumber(0, 1)
			local p = self.way and self.way[self.step]
			if n < 0.45 then self:wiggle(now)
			elseif n < 0.8 and p and sees then self:point(toward(p[1] - self.x, p[2] - self.z)) end
		end
		if not self:taps_(now, dt) then self:stand(dt) end
		if not self:points(now) then self:eyes(now, at, 0.02, 0.12) end
	end

	-- A CORNER THAT LEADS NOWHERE.  It walks into it as if it knew where it was going
	function Familiar:pocket(): { { number } }?
		local r = self.random
		local list = Place.around(self.x, self.z, 14, 56)
		for _ = 1, 16 do
			local s = list[r:NextInteger(1, math.max(1, #list))]
			if not s or off(s[1], s[2]) then continue end
			local open, wall = 0, nil
			for a = 0, 3 do
				local dx, dz = math.round(math.sin(a * pi / 2)), math.round(math.cos(a * pi / 2))
				local far = Place.reach(s[1], s[2], dx, dz, 30)
				if far > 8.5 then open += 1 else wall = { dx, dz, far } end
			end
			if open > 2 or not wall then continue end
			local way, long = Place.way(self.x, self.z, s[1], s[2])
			if way and long < 95 then
				self.face_ = wall
				return way
			end
		end
		return nil
	end
	function Familiar:stray(now: number, dt: number)
		local r = self.random
		if self.trip == "go" then
			if self:go(now, dt, self.hurry) then return end
			self.trip, self.peek = "wall", now + r:NextNumber(0.25, 0.7)
		elseif self.trip == "wall" then
			-- right up to it
			local w = self.face_
			self.dir = toward(w[1], w[2])
			self.speed += (Pace.walk - self.speed) * (1 - math.exp(-dt * 13))
			self:eyes(now, self.dir, 0, 0.3)
			self:move(dt)
			if now > self.peek then self.trip, self.peek = "oh", now + r:NextNumber(0.4, 0.75) end
		elseif self.trip == "oh" then
			self:stand(dt)
			if now > self.peek then
				-- and round, and straight back past you
				self.swipe = nil
				local side = r:NextNumber(0, 1) < 0.5 and -1 or 1
				self:push_(now, side * r:NextNumber(1.5, 2), r:NextNumber(-0.1, 0.1), r:NextNumber(0.2, 0.32))
				self.swipe.more = true
				self:set("with", now, r:NextNumber(8, 15))
				self.going, self.near, self.hurry = true, r:NextNumber(3.4, 5), true
			end
		end
	end

	-- IT HAS LOST YOU.  To where it last saw you, a look one way, a look the other way, and then it takes a guess
	function Familiar:lost(now: number, dt: number, t: any, d: number, sees: boolean): boolean
		local r = self.random
		if sees then
			self.sx, self.sz, self.blind, self.hunt = t.x, t.z, 0, 0
			return false
		end
		self.blind += dt
		if self.hunt == 0 and self.blind > 0.7 and self.sx and d > 13 then
			self.hunt = r:NextNumber(0, 1) < 0.6 and 1 or 9
			if self.hunt == 1 then
				self.way, self.step = Place.way(self.x, self.z, self.sx, self.sz), 1
				if not self.way then self.hunt = 9 end
			end
		end
		if self.hunt == 1 then
			if not self:go(now, dt, true) then self.hunt, self.trip, self.rest = r:NextInteger(2, 4), "up", now + r:NextNumber(0.1, 0.4) end
			return true
		elseif self.hunt >= 2 and self.hunt <= 4 then
			self:stand(dt)
			if self.swipe then self:eyes(now, self.yaw, 0, 9)
			elseif now > self.rest then
				self.hunt = self.hunt == 2 and 9 or self.hunt - 1
				if self.hunt == 9 then self.goal = 0 return false end
				self.trip = self.trip == "up" and "down" or "up"
				self:push_(now, (self.trip == "up" and 1 or -1) * r:NextNumber(1.2, 2.3), r:NextNumber(-0.06, 0.06), r:NextNumber(0.24, 0.45))
				self.swipe.pause = r:NextNumber(0.3, 0.9)
			end
			return true
		end
		return false
	end
end
