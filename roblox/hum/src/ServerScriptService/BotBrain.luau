-- The mind of a survivor bot: an explorer who acts like a real player.
--   senses   sight (a view cone; shorter in the dark, longer for anyone with a flashlight) and hearing (muffled by
--            walls), with a human reaction delay before anything sinks in
--   memory   cells visited and when, places found and photographed, threats (where, when, how sure), the last odd
--            noise, friends; memories fade and threats drift (people misremember)
--   feelings fear, stress and curiosity rise and fall; moods switch with a little hysteresis so they don't flicker:
--            explore, curious, photo, group/follow, scared (stare down the Pose), flee, hide, panic
--   mistakes wrong turns, pauses at junctions, looking back while running (and clipping walls), forgetting the
--            flashlight, not knowing an entity's rule, panicking into dead ends
-- Pure Luau. The world (Sim) is passed in; the brain only steers its own body and mover.

local BotBrain = {}
BotBrain.__index = BotBrain

BotBrain.PERSONALITIES = {
	brave = { courage = 0.85, social = 0.4, curious = 0.85, careful = 0.3, reckless = 0.25, knows = 0.8, stroll = 1 },
	cautious = { courage = 0.25, social = 0.6, curious = 0.35, careful = 0.95, reckless = 0.05, knows = 0.9, stroll = 0.85 },
	loner = { courage = 0.55, social = 0.08, curious = 0.75, careful = 0.5, reckless = 0.15, knows = 0.5, stroll = 0.95 },
	follower = { courage = 0.4, social = 0.95, curious = 0.45, careful = 0.5, reckless = 0.15, knows = 0.4, stroll = 0.95 },
}
BotBrain.KINDS = { "brave", "cautious", "loner", "follower" }

local LINES = {
	spot = { "RUN", "RUNNN", "its here!!", "behind u", "what is that", "omg omg", "go go go", "nope" },
	spotPose = { "dont look away from it", "keep looking at it!!", "that thing moved", "the statue thing is here" },
	hear = { "did u hear that?", "wat was that", "hello?", "who's there", "guys was that u" },
	group = { "wait up", "guys wait", "where is every1", "dont leave me", "stay together" },
	photo = { "got it", "found one", "ooh pic", "logbook +1", "this one's creepy" },
	idle = { "this place is so weird", "how big is this place", "the humming never stops", "lol", "anyone found the hole yet?",
		"i keep seeing the same room", "wheres the exit", "my logbook is almost full" },
	scared = { "i dont like this", "nope nope nope", "its so dark", "i wanna leave" },
	caught = { "noooo", "bruh", "it got me", "AAAA", "not again" },
	hi = { "hey", "hii", "hello", "yo" },
	follow = { "ok", "sure", "ok im coming", "lead the way" },
}
BotBrain.LINES = LINES

function BotBrain.new(world: any, body: any, mover: any, kind: string, rng: any)
	local p = BotBrain.PERSONALITIES[kind]
	local self = setmetatable({
		world = world, body = body, mover = mover, kind = kind, p = p, rng = rng,
		fear = 0.05, stress = 0, curiosity = 0.3,
		mood = "explore", moodSince = 0, moodLock = 0,
		reaction = rng:range(0.18, 0.55),
		visited = {} :: { [number]: number },
		threats = {} :: { [any]: any },
		photographed = {} :: { [string]: boolean },
		noise = nil :: any,
		pending = {} :: { any },
		friends = {} :: { [any]: number },
		leader = nil :: any,
		goalAt = -100, goalKind = "", repathAt = 0, holdUntil = 0, lookBackUntil = 0,
		stamina = 100, winded = false, sinceSprint = 9,
		chatAt = rng:range(8, 30), shoutedAt = -100,
		knows = { Pose = rng:chance(p.knows), Listener = rng:chance(p.knows), Pacer = true },
		photoTarget = nil :: any, photoReadyAt = 0, skipPlace = {} :: { [string]: number },
		hideUntil = 0, panicAt = 0,
		forgetLight = rng:chance(p.reckless),
		lastThink = 0,
	}, BotBrain)
	return self
end

-------------------------------------------------------------------------------- helpers

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function BotBrain.say(self: any, list: { string } | string, force: boolean?)
	local now = self.world.now
	if not force and now < self.chatAt then
		return
	end
	local text = if type(list) == "string" then list else self.rng:pick(list)
	self.chatAt = now + self.rng:range(7, 22)
	self.world:say(self.body.id, text)
end

-- can this bot see another body right now?
function BotBrain.canSee(self: any, other: any): boolean
	local b, C, grid = self.body, self.world.C, self.world.grid
	local dx, dz = other.x - b.x, other.z - b.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 4.5 then
		return grid:los(b.x, b.z, other.x, other.z) -- right next to you: you notice
	end
	local range = C.SEE_LIT
	if grid:darkAt(other.x, other.z) then
		range = if other.light then C.SEE_BEAM else C.SEE_DARK
		if b.light and d < 40 then
			range = math.max(range, 40) -- our own beam
		end
	end
	if d > range then
		return false
	end
	local fx, fz = -math.sin(b.look), -math.cos(b.look)
	if (dx * fx + dz * fz) / d < math.cos(C.FOV_BOT) then
		return false
	end
	return grid:los(b.x, b.z, other.x, other.z)
end

function BotBrain.noteThreat(self: any, other: any, conf: number, seen: boolean)
	local now = self.world.now
	local t = self.threats[other.id]
	if t and now - t.t < 4 then
		t.x, t.z, t.t, t.conf, t.seen = other.x, other.z, now, math.max(conf, t.conf * 0.9), seen
		t.kind = other.entity or t.kind
		return
	end
	-- something new: it takes a moment to register
	table.insert(self.pending, { at = now + self.reaction, fn = function()
		self.threats[other.id] = { x = other.x, z = other.z, t = self.world.now, conf = conf, seen = seen,
			kind = other.entity or "unknown", first = self.world.now }
	end })
end

-- the threat that matters most (recent, sure and close), and its distance
function BotBrain.topThreat(self: any): (any?, number)
	local b, now = self.body, self.world.now
	local best, bestScore, bestD = nil, -math.huge, math.huge
	for id, t in self.threats do
		local age = now - t.t
		if age > 25 then
			self.threats[id] = nil
		else
			local d = dist(b.x, b.z, t.x, t.z)
			local score = t.conf * (1 - age / 25) * 80 - d
			if score > bestScore then
				best, bestScore, bestD = t, score, d
			end
		end
	end
	return best, bestD
end

-------------------------------------------------------------------------------- perception

function BotBrain.perceive(self: any)
	local w, b = self.world, self.body
	local now = w.now
	-- delayed reactions land
	for i = #self.pending, 1, -1 do
		local e = self.pending[i]
		if now >= e.at then
			table.remove(self.pending, i)
			e.fn()
		end
	end
	-- sight
	for _, other in w.bodies do
		if other ~= b and not other.gone then
			local dx, dz = other.x - b.x, other.z - b.z
			if dx * dx + dz * dz < 110 * 110 and self:canSee(other) then
				if other.role == "entity" then
					-- the Pose looks like a statue until you know what it is
					local conf = if other.entity == "Pose" and not self.knows.Pose and self.rng:chance(0.5) then 0.35 else 1
					self:noteThreat(other, conf, true)
					if other.entity == "Pose" and conf == 1 then
						self.knows.Pose = true
					end
				else
					self.friends[other.id] = math.min(1, (self.friends[other.id] or 0) + 0.02)
				end
			end
		end
	end
	-- hearing
	local grid, C = w.grid, w.C
	for _, n in w.noises do
		if n.t > self.lastThink - 0.05 and n.src ~= b.id then
			local d = dist(b.x, b.z, n.x, n.z)
			if d < n.r then
				local reach = if grid:los(b.x, b.z, n.x, n.z) then n.r else n.r * C.MUFFLE
				if d < reach then
					local src = w.bodies[n.src]
					if n.kind == "shout" and n.data then
						-- someone yelled RUN: believe them
						self.fear = math.min(1, self.fear + 0.25 * (1.2 - self.p.courage))
						self.threats[n.data.id or "rumour"] = { x = n.data.x, z = n.data.z, t = now, conf = 0.6, seen = false,
							kind = n.data.kind or "unknown", first = now }
					elseif src and src.role == "entity" or n.kind == "click" or n.kind == "wheeze" or n.kind == "creak"
						or n.kind == "thump" then
						local jx, jz = self.rng:range(-6, 6), self.rng:range(-6, 6)
						local key = n.src or "noise"
						local t = self.threats[key]
						if not t or not t.seen or now - t.t > 2 then
							self.threats[key] = { x = n.x + jx, z = n.z + jz, t = now, conf = 0.5, seen = false,
								kind = if src then src.entity or "unknown" else "unknown", first = now }
						end
					elseif not (src and src.role == "survivor" and self:canSee(src)) then
						-- an unexplained sound
						self.noise = { x = n.x, z = n.z, t = now, kind = n.kind }
						self.curiosity = math.min(1, self.curiosity + 0.18 * self.p.curious)
						if self.fear < 0.3 and self.rng:chance(0.25) then
							self:say(LINES.hear)
						end
					end
				end
			end
		end
	end
	-- remember where we've been
	local cx, cz = grid:cellOf(b.x, b.z)
	self.visited[grid:index(cx, cz)] = now
end

-------------------------------------------------------------------------------- feelings and mood

function BotBrain.feel(self: any, dt: number, threat: any?, td: number)
	local now, p = self.world.now, self.p
	local target = 0.05
	if threat then
		local age = now - threat.t
		if threat.seen and age < 1 then
			target = math.clamp(1.25 - td / 60, 0.3, 1) * (1.2 - p.courage * 0.55) * threat.conf
		else
			target = 0.55 * math.max(0, 1 - age / 14) * (1.1 - p.courage * 0.5) * threat.conf
		end
	end
	local rate = if target > self.fear then 3 else 0.22
	self.fear += (target - self.fear) * math.min(1, dt * rate)
	self.stress += (self.fear - self.stress) * math.min(1, dt * 0.35)
	self.curiosity = math.max(0, self.curiosity - dt * 0.03)
end

function BotBrain.setMood(self: any, mood: string, lock: number?)
	if self.mood ~= mood then
		self.mood = mood
		self.moodSince = self.world.now
		self.goalAt = -100 -- pick a fresh goal
		self.moodLock = self.world.now + (lock or 1.0)
	end
end

function BotBrain.nearestFriend(self: any, maxD: number, preferPlayers: boolean?): (any?, number)
	local b = self.body
	local best, bestD = nil, maxD
	for _, o in self.world.bodies do
		if o ~= b and o.role == "survivor" and not o.gone then
			local d = dist(b.x, b.z, o.x, o.z)
			if preferPlayers and not o.isBot then
				d *= 0.6
			end
			if d < bestD then
				best, bestD = o, d
			end
		end
	end
	return best, bestD
end

function BotBrain.choose(self: any, threat: any?, td: number)
	local now, p, rng = self.world.now, self.p, self.rng
	local seen = threat and threat.seen and now - threat.t < 0.8
	local emergency = seen and td < 30
	if now < self.moodLock and not emergency then
		return
	end
	if seen and threat.kind == "Pose" and self.knows.Pose and td > 5 and self.mood ~= "panic" then
		self:setMood("stare", 0.8)
		self:say(LINES.spotPose)
	elseif seen and self.fear > 0.72 and self.stress > 0.55 and rng:chance(p.reckless * 0.6) then
		self:setMood("panic", rng:range(2, 4))
		self:say({ "AAAAA", "AAAAAAAA", "HELP" }, true)
	elseif seen and (td < 50 or self.fear > 0.5) then
		if self.mood ~= "flee" and now - self.shoutedAt > 8 and rng:chance(0.35 + p.social * 0.5) then
			self.shoutedAt = now
			self.world:emit(self.body.x, self.body.z, self.world.C.NOISE.shout, "shout", self.body.id,
				{ x = threat.x, z = threat.z, kind = threat.kind })
			self:say(LINES.spot, true)
		end
		self:setMood("flee", 1.2)
	elseif threat and now - threat.t < 12 and self.fear > 0.32 then
		if p.careful > 0.7 or (td < 35 and rng:chance(0.5)) then
			self:setMood("hide", 2)
		elseif p.social > 0.7 and self:nearestFriend(70) then
			self:setMood("group", 2)
		elseif td < 30 then
			self:setMood("flee", 1.5)
		else
			self:setMood("hide", 2)
		end
	elseif self.fear > 0.28 and p.social > 0.3 and self:nearestFriend(60) then
		self:setMood("group", 3)
		if rng:chance(0.3) then
			self:say(LINES.scared)
		end
	elseif self.noise and now - self.noise.t < 12 and self.curiosity > math.max(0.3, self.fear + 0.1) then
		self:setMood("curious", 3)
	elseif self.leader and self.world.bodies[self.leader] and now - (self.leaderSince or 0) < 120 then
		self:setMood("follow", 3)
	elseif self:photoCandidate() then
		self:setMood("photo", 2)
	elseif p.social > 0.8 and self:nearestFriend(55, true) then
		self:setMood("group", 4)
	else
		self:setMood("explore", 2)
	end
end

-------------------------------------------------------------------------------- goals

function BotBrain.photoCandidate(self: any): any?
	local b, grid = self.body, self.world.grid
	if self.photoTarget and not self.photographed[self.photoTarget.id] then
		return self.photoTarget
	end
	for _, pl in grid.places do
		if not self.photographed[pl.id] and self.world.now >= (self.skipPlace[pl.id] or 0) then
			local d = dist(b.x, b.z, pl.x, pl.z)
			if d < pl.maxD + 10 and grid:los(b.x, b.z, pl.x, pl.z) then
				self.photoTarget = pl
				return pl
			end
		end
	end
	return nil
end

function BotBrain.go(self: any, x: number, z: number, kind: string, cost: ((number, number) -> number)?)
	local w = self.world
	local path = w.nav.find(w.grid, self.body.x, self.body.z, x, z, { radius = self.mover.radius, cost = cost, maxNodes = 2500 })
	self.mover:setPath(path)
	self.goalAt = w.now
	self.goalKind = kind
	self.repathAt = w.now + self.rng:range(0.5, 1.0)
	return path ~= nil
end

-- a spot to photograph a place from: in range, in sight of it, walkable; near where the bot already is
function BotBrain.photoSpot(self: any, pl: any): (number?, number?)
	local b, grid = self.body, self.world.grid
	local function good(x: number, z: number): boolean
		local cx, cz = grid:cellOf(x, z)
		if not (grid:inside(cx, cz) and grid:walkable(cx, cz)) then
			return false
		end
		local d = dist(x, z, pl.x, pl.z)
		return d >= pl.minD and d <= pl.maxD - 1 and grid:los(x, z, pl.x, pl.z)
	end
	-- straight back along the line from the place to the bot
	local dx, dz = b.x - pl.x, b.z - pl.z
	local d = math.max(0.1, math.sqrt(dx * dx + dz * dz))
	local want = math.clamp(d, pl.minD + 1, math.min(pl.maxD - 2, pl.minD + 10))
	local gx, gz = pl.x + dx / d * want, pl.z + dz / d * want
	if good(gx, gz) then
		return gx, gz
	end
	-- otherwise the nearest good cell around the place
	local px, pz = grid:cellOf(pl.x, pl.z)
	if not grid:inside(px, pz) then
		return nil
	end
	local list = self.world.nav.flood(grid, px, pz, math.ceil(pl.maxD / grid.CELL) + 2)
	local best, bestD = nil, math.huge
	for _, c in list do
		local x, z = grid:center(c % grid.W, c // grid.W)
		if good(x, z) then
			local db = dist(x, z, b.x, b.z) + self.rng:range(0, 6)
			if db < bestD then
				best, bestD = { x, z }, db
			end
		end
	end
	if best then
		return best[1], best[2]
	end
	return nil
end

-- a scored pick among cells reachable within a number of steps
function BotBrain.pickCell(self: any, minSteps: number, maxSteps: number, score: (number, number, number) -> number,
	samples: number?): (number?, number?)
	local w, b = self.world, self.body
	local grid = w.grid
	local sx, sz = grid:cellOf(b.x, b.z)
	if not grid:inside(sx, sz) then
		return nil, nil
	end
	local list, steps = w.nav.flood(grid, sx, sz, maxSteps)
	local best, bestS = nil, -math.huge
	local n = samples or 24
	for _ = 1, n do
		local c = list[self.rng:int(1, #list)]
		local st = steps[c]
		if st >= minSteps then
			local s = score(c % grid.W, c // grid.W, st)
			if s > bestS then
				best, bestS = c, s
			end
		end
	end
	if not best then
		return nil, nil
	end
	local x, z = grid:center(best % grid.W, best // grid.W)
	return x + self.rng:range(-2, 2), z + self.rng:range(-2, 2)
end

function BotBrain.dangerCost(self: any): (number, number) -> number
	local grid = self.world.grid
	local threats = {}
	for _, t in self.threats do
		if self.world.now - t.t < 15 then
			table.insert(threats, t)
		end
	end
	local careful = self.p.careful
	return function(x: number, z: number): number
		local c = 0
		if #threats > 0 then
			local wx, wz = grid:center(x, z)
			for _, t in threats do
				local d = dist(wx, wz, t.x, t.z)
				if d < 28 then
					c += (28 - d) * 0.25 * t.conf
				end
			end
		end
		if careful > 0.7 and grid:dark(x, z) then
			c += 0.6
		end
		return c
	end
end

function BotBrain.act(self: any, threat: any?, td: number)
	local w, b, m, rng, p, C = self.world, self.body, self.mover, self.rng, self.p, self.world.C
	local now, grid = w.now, w.grid
	local mood = self.mood
	local age = now - self.goalAt
	b.crouch = false
	m:face(nil, nil)
	local walk = C.WALK * p.stroll
	local wantSprint = false

	if now < self.holdUntil then
		-- pausing (looking around, taking a photo, catching breath)
		m.want = 0
		return
	end

	if mood == "explore" then
		if m.arrived or age > 25 or m.stuck then
			if m.arrived and rng:chance(0.22) then
				self.holdUntil = now + rng:range(0.5, 1.8) -- hesitate at the junction, look around
				m:face(b.x + rng:range(-10, 10), b.z + rng:range(-10, 10))
				return
			end
			local social = p.social
			local x, z
			if rng:chance(0.06) then
				x, z = self:pickCell(2, 6, function() return rng:next() end, 4) -- a wrong turn
			else
				x, z = self:pickCell(6, 26, function(cx, cz, st)
					local last = self.visited[grid:index(cx, cz)]
					local novelty = if last then math.min(1, (now - last) / 240) else 1.3
					local s = novelty * 2 + rng:next() * 0.8 + st * 0.02
					if grid:dark(cx, cz) then
						s -= p.careful * 1.2 - (if p.courage > 0.7 then 0.4 else 0)
					end
					local wx, wz = grid:center(cx, cz)
					for _, o in w.bodies do
						if o ~= b and o.role == "survivor" then
							local d = dist(wx, wz, o.x, o.z)
							if d < 40 then
								s += (social - 0.4) * (40 - d) / 40
							end
						end
					end
					for _, pl in grid.places do
						if not self.photographed[pl.id] and dist(wx, wz, pl.x, pl.z) < 30 then
							s += 0.5 * p.curious
						end
					end
					return s
				end)
			end
			if x then
				self:go(x, z, "explore", self:dangerCost())
			end
		end
		m.want = walk
		if self.rng:chance(0.01) then
			self:say(LINES.idle)
		end
	elseif mood == "curious" then
		local n = self.noise
		if n and (self.goalKind ~= "curious" or m.stuck) then
			self:go(n.x + rng:range(-3, 3), n.z + rng:range(-3, 3), "curious")
		end
		m.want = walk * 0.85
		b.crouch = p.careful > 0.7
		if m.arrived and self.goalKind == "curious" then
			self.holdUntil = now + rng:range(1, 2.5)
			m:face(b.x + rng:range(-10, 10), b.z + rng:range(-10, 10))
			self.curiosity *= 0.4
			self.noise = nil
			self:setMood("explore", 1)
		end
	elseif mood == "photo" then
		local pl = self.photoTarget
		if not pl or self.photographed[pl.id] then
			self.photoTarget = nil
			self:setMood("explore", 0.5)
			return
		end
		-- give up on a shot that's taking too long (come back to it later)
		if now - self.moodSince > 25 then
			self.skipPlace[pl.id] = now + rng:range(60, 120)
			self.photoTarget = nil
			self:setMood("explore", 1)
			return
		end
		if self.goalKind ~= "photo" or m.stuck or (m.arrived and age > 3) then
			-- stand at a good distance with a clear view
			local gx, gz = self:photoSpot(pl)
			if not gx then
				self.skipPlace[pl.id] = now + rng:range(60, 120)
				self.photoTarget = nil
				self:setMood("explore", 1)
				return
			end
			self:go(gx :: number, gz :: number, "photo")
		end
		m.want = walk
		local d = dist(b.x, b.z, pl.x, pl.z)
		if (m.arrived or d < pl.maxD - 2) and d > pl.minD - 1 and grid:los(b.x, b.z, pl.x, pl.z) then
			m:stop()
			m:face(pl.x, pl.z)
			if self.photoReadyAt == 0 then
				self.photoReadyAt = now + rng:range(0.6, 1.4)
			elseif now >= self.photoReadyAt then
				self.photoReadyAt = 0
				self.photographed[pl.id] = true
				w:photo(b.id, pl)
				if rng:chance(0.4) then
					self:say(LINES.photo)
				end
				self.holdUntil = now + rng:range(0.4, 1.0)
				self:setMood("explore", 1)
			end
		end
	elseif mood == "group" or mood == "follow" then
		local f = if mood == "follow" and self.leader then w.bodies[self.leader] else self:nearestFriend(90, p.social > 0.7)
		if not f then
			self.leader = nil
			self:setMood("explore", 0.5)
			return
		end
		local d = dist(b.x, b.z, f.x, f.z)
		if d > 7 then
			if age > 1.2 or m.arrived or m.stuck then
				local bx, bz = f.x + math.sin(f.look or 0) * 4, f.z + math.cos(f.look or 0) * 4
				self:go(bx, bz, "group")
			end
			m.want = if d > 25 then C.SPRINT else walk
			wantSprint = d > 25
		else
			m:stop()
			m:face(f.x, f.z)
			if mood == "group" and self.fear < 0.15 and now - self.moodSince > 20 then
				self:setMood("explore", 2)
			end
		end
		if d > 40 and rng:chance(0.05) then
			self:say(LINES.group)
		end
	elseif mood == "stare" and threat then
		-- keep eyes on the Pose and back away
		m:face(threat.x, threat.z)
		if age > 1.5 or m.arrived or self.goalKind ~= "stare" then
			local x, z = self:pickCell(3, 9, function(cx, cz)
				local wx, wz = grid:center(cx, cz)
				local away = dist(wx, wz, threat.x, threat.z)
				local keep = if grid:los(wx, wz, threat.x, threat.z) then 6 else -4
				return away + keep + rng:next() * 3
			end)
			if x then
				self:go(x, z, "stare")
			end
		end
		m.want = walk * 0.55
		if not threat.seen or now - threat.t > 1.5 then
			self:setMood("flee", 1.5) -- lost sight of it: now run
		end
	elseif (mood == "flee" or mood == "stare") and threat then
		if age > 1.2 or m.arrived or m.stuck or self.goalKind ~= "flee" then
			local tx, tz = threat.x, threat.z
			local x, z = self:pickCell(6, 30, function(cx, cz, st)
				local wx, wz = grid:center(cx, cz)
				local away = dist(wx, wz, tx, tz)
				local hidden = if grid:los(wx, wz, tx, tz) then 0 else 22
				-- don't run past it
				local ax, az = wx - b.x, wz - b.z
				local bx2, bz2 = tx - b.x, tz - b.z
				local toward = (ax * bx2 + az * bz2) / math.max(1, math.sqrt(ax * ax + az * az) * math.sqrt(bx2 * bx2 + bz2 * bz2))
				return away + hidden - toward * 30 - st * 0.3 + rng:next() * 4
			end, 30)
			if x then
				self:go(x, z, "flee", self:dangerCost())
			end
		end
		wantSprint = true
		m.want = C.SPRINT
		-- glance back (a very human mistake: you slow down and drift)
		if now > self.lookBackUntil and rng:chance(0.06) then
			self.lookBackUntil = now + rng:range(0.3, 0.6)
		end
		if now < self.lookBackUntil then
			m:face(threat.x, threat.z)
			m.want = C.SPRINT * 0.7
		end
		if (not threat.seen or now - threat.t > 3) and td > 35 then
			self:setMood(if p.careful > 0.5 then "hide" else "explore", 2)
		end
	elseif mood == "hide" then
		if self.goalKind ~= "hide" or m.stuck then
			local tx, tz = if threat then threat.x else b.x, if threat then threat.z else b.z
			local x, z = self:pickCell(3, 22, function(cx, cz, st)
				local wx, wz = grid:center(cx, cz)
				local s = grid:wallCount(cx, cz) * 6 + (if grid:dark(cx, cz) then 7 else 0)
				s += if grid:los(wx, wz, tx, tz) then -30 else 0
				s += dist(wx, wz, tx, tz) * 0.4 - st * 0.4
				for _, o in w.bodies do
					if o.role == "entity" and dist(wx, wz, o.x, o.z) < 25 then
						s -= 40
					end
				end
				return s + rng:next() * 3
			end, 30)
			if x then
				self:go(x, z, "hide", self:dangerCost())
				self.hideUntil = 0
			end
		end
		m.want = if threat and td < 25 then C.SPRINT else walk
		wantSprint = threat ~= nil and td < 25
		if m.arrived and self.goalKind == "hide" then
			if self.hideUntil == 0 then
				self.hideUntil = now + rng:range(6, 14)
			end
			b.crouch = true
			m.want = 0
			if threat then
				m:face(threat.x, threat.z) -- peek
			end
			if now > self.hideUntil then
				self:setMood("explore", 2)
			end
		end
	elseif mood == "panic" then
		if age > rng:range(0.8, 1.8) or m.arrived or m.stuck then
			local x, z = self:pickCell(2, 8, function() return rng:next() end, 6)
			if x then
				self:go(x, z, "panic")
			end
		end
		wantSprint = true
		m.want = C.SPRINT
		if now - self.moodSince > 3 then
			self:setMood("flee", 1)
		end
	else
		self:setMood("explore", 0.5)
	end

	-- stamina: sprinting drains it, and a winded bot has to slow down like anyone else
	if wantSprint and not self.winded and self.stamina > 0 then
		b.sprint = true
	else
		b.sprint = false
		if m.want > walk then
			m.want = if self.winded then C.WINDED else walk
		end
	end
	if b.crouch then
		m.want = math.min(m.want, C.CROUCH)
	end
end

-------------------------------------------------------------------------------- public

-- slow decisions (call ~4 times a second)
function BotBrain.think(self: any, dt: number)
	local w = self.world
	self:perceive()
	local threat, td = self:topThreat()
	self:feel(dt, threat, td)
	self:choose(threat, td)
	self:act(threat, td)
	-- repath towards a moving goal now and then (every 0.5-1 s)
	if w.now >= self.repathAt and self.mover.path and not self.mover.arrived and (self.goalKind == "group"
		or self.goalKind == "flee") then
		self.goalAt = -100
	end
	-- flashlight: on in the dark, off while hiding; reckless bots sometimes forget it
	local b = self.body
	local dark = w.grid:darkAt(b.x, b.z)
	if self.mood == "hide" and self.mover.arrived then
		b.light = false
	elseif dark and not (self.forgetLight and self.rng:chance(0.5)) then
		b.light = true
	elseif not dark then
		b.light = false
	end
	self.lastThink = w.now
	b.mood = self.mood
end

-- every simulation tick: stamina
function BotBrain.tick(self: any, dt: number)
	local C = self.world.C
	local b = self.body
	if b.sprint and self.mover:speedNow() > C.WALK + 1 then
		self.stamina = math.max(0, self.stamina - C.STAMINA_DRAIN * dt)
		self.sinceSprint = 0
		if self.stamina <= 0 then
			self.winded = true
			b.sprint = false
			if self.rng:chance(0.3) then
				self:say({ "cant breathe", "im so tired", "huff" })
			end
		end
	else
		self.sinceSprint += dt
		if self.sinceSprint > C.REGEN_DELAY then
			self.stamina = math.min(100, self.stamina + C.STAMINA_REGEN * dt)
		end
		if self.winded and self.stamina >= C.RECOVER_AT then
			self.winded = false
		end
	end
	if self.winded and self.mover.want > C.WINDED then
		self.mover.want = C.WINDED
	end
end

-- after being caught and waking somewhere else
function BotBrain.reset(self: any)
	self.threats = {}
	self.fear = 0.45
	self.stress = 0.4
	self.noise = nil
	self.pending = {}
	self.mover:stop()
	self:setMood("explore", 2)
	self.holdUntil = self.world.now + self.rng:range(1.5, 3)
end

-- someone spoke to this bot in chat
function BotBrain.heard(self: any, speaker: any, text: string)
	local t = string.lower(text)
	if string.find(t, "follow") or string.find(t, "come with") or string.find(t, "come here") then
		self.leader = speaker.id
		self.leaderSince = self.world.now
		self:say(LINES.follow, true)
		self:setMood("follow", 2)
	elseif string.find(t, "stop following") or string.find(t, "go away") then
		self.leader = nil
		self:say({ "ok", "fine", "k" }, true)
		self:setMood("explore", 1)
	elseif string.find(t, "^hi") or string.find(t, "^hello") or string.find(t, "^hey") or string.find(t, "^yo") then
		self:say(LINES.hi, true)
	elseif string.find(t, "run") or string.find(t, "its here") or string.find(t, "behind") then
		self.fear = math.min(1, self.fear + 0.3)
		self.threats.rumour = { x = speaker.x + self.rng:range(-15, 15), z = speaker.z + self.rng:range(-15, 15),
			t = self.world.now, conf = 0.5, seen = false, kind = "unknown", first = self.world.now }
	end
end

return BotBrain
