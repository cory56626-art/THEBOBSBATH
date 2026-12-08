-- The server's world, in plain Luau (no Roblox types, so tests can run it headless with fake players):
--   bodies   every survivor and entity, players and bots alike (players are synced in from their characters)
--   noises   footsteps, shutters, voices, clicks, wheezes... what bots and entities hear
--   bots     fill the server to C.BOT_FILL people (one leaves when a player joins, C.BOT_MIN always stay); each has
--            a Mover and a BotBrain, or an EntityBrain while it is an entity
--   entities who may become one (at most one per C.ENTITY_PER survivors, one of each kind), the Pose's "can't move
--            while seen" rule, abilities, catches, and now and then a bot choosing to become one (only when no
--            entity is around, never while a player wants the slot)
-- The Roblox layer gives it hooks: say, photo, caught, teleport, lights, reveal, botAdded, botRemoved, botChanged.

local Sim = {}
Sim.__index = Sim

local NAME_A = { "pixel", "lunar", "toast", "mango", "static", "velvet", "noodle", "frost", "cosmic", "sunny", "minty",
	"shadow", "bubble", "turbo", "fuzzy", "ghost", "cherry", "dusty", "neon", "sleepy", "maple", "zippy", "quiet", "rusty" }
local NAME_B = { "fox", "bean", "wolf", "panda", "cat", "duck", "otter", "bee", "frog", "moth", "koala", "crow", "yeti",
	"gecko", "lemur", "badger", "squid", "pigeon", "llama", "newt" }
local NAME_FMT = { "%s%s", "%s_%s", "%s%s%d", "x%s%sx", "%s%s_%d", "The%s%s", "%s_%s%d" }

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function Sim.new(deps: any, opts: any?)
	local o = opts or {}
	local self = setmetatable({}, Sim)
	self.Grid, self.Nav, self.Mover, self.Rng = deps.Grid, deps.Nav, deps.Mover, deps.Rng
	self.BotBrain, self.EntityBrain = deps.BotBrain, deps.EntityBrain
	self.C = deps.C
	self.grid = deps.Grid.new(deps.level)
	self.nav = deps.Nav
	self.rng = deps.Rng.new(o.seed or 12345)
	self.hooks = o.hooks or {}
	self.now = 0
	self.bodies = {} :: { [any]: any }
	self.noises = {} :: { any }
	self.bots = {} :: { [number]: any }
	self.nextBot = 1
	self.usedNames = {} :: { [string]: boolean }
	self.popAt = 0
	self.botEntityAt = 0
	self.lastEntityEnd = 0
	self.thinkSlot = 0
	self.outages = {} :: { any }
	self.chatAt = 0
	self.fill = o.fill or self.C.BOT_FILL
	return self
end

-------------------------------------------------------------------------------- shared services (brains call these)

function Sim.emit(self: any, x: number, z: number, r: number, kind: string, src: any, data: any?)
	table.insert(self.noises, { x = x, z = z, r = r, kind = kind, src = src, t = self.now, data = data })
	if self.hooks.noise then
		self.hooks.noise(x, z, r, kind, src)
	end
end

function Sim.say(self: any, id: any, text: string)
	if self.now < self.chatAt then
		return
	end
	self.chatAt = self.now + 1.2
	local b = self.bodies[id]
	if b then
		self:emit(b.x, b.z, self.C.NOISE.voice, "voice", id)
	end
	if self.hooks.say then
		self.hooks.say(id, text)
	end
end

function Sim.photo(self: any, id: any, place: any)
	local b = self.bodies[id]
	if b then
		b.photos = (b.photos or 0) + 1
		self:emit(b.x, b.z, self.C.NOISE.shutter, "shutter", id)
	end
	if self.hooks.photo then
		self.hooks.photo(id, place)
	end
end

-------------------------------------------------------------------------------- bodies

local function newBody(id: any, isBot: boolean, name: string, x: number, z: number): any
	return {
		id = id, isBot = isBot, name = name, role = "survivor", entity = nil,
		x = x, z = z, y = 3, look = 0, vx = 0, vz = 0, speed = 0,
		crouch = false, sprint = false, light = false,
		protected = false, protectedUntil = 0, frozen = false, exhausted = false, sprinting = false,
		stamina = 0, cooldowns = {}, chasedAt = -100, entitySince = 0, catches = 0, caughtTimes = 0, photos = 0,
		stepAt = 0, gone = false, cam = nil, hush = false, lungeUntil = 0, catchAt = 0, mood = "explore",
		yaw = 0, attackAt = -100, clickAt = -100, blinkAt = -100,
	}
end

function Sim.addPlayer(self: any, id: any, name: string, x: number?, z: number?): any
	local sx, sz = x, z
	if not sx then
		sx, sz = self:farSpawn("entity")
	end
	local b = newBody(id, false, name, sx :: number, sz :: number)
	self.bodies[id] = b
	return b
end

function Sim.removePlayer(self: any, id: any)
	local b = self.bodies[id]
	if b then
		b.gone = true
		if b.role == "entity" then
			self.lastEntityEnd = self.now
		end
		self.bodies[id] = nil
	end
end

-- data from a player's character: x, z, y, look, vx, vz, crouch, sprint, light, cam
function Sim.updatePlayer(self: any, id: any, s: any)
	local b = self.bodies[id]
	if not b then
		return
	end
	b.x, b.z, b.y, b.look, b.yaw = s.x, s.z, s.y or 3, s.look, s.look
	b.vx, b.vz = s.vx or 0, s.vz or 0
	b.speed = math.sqrt(b.vx * b.vx + b.vz * b.vz)
	b.crouch, b.sprint, b.light = s.crouch == true, s.sprint == true, s.light == true
	if s.cam then
		b.cam = s.cam
	end
end

-- a spawn point far from (and out of sight of) the given role
function Sim.farSpawn(self: any, awayFrom: string): (number, number)
	local best, bestScore = nil, -math.huge
	for _, s in self.grid.spawns do
		local score = self.rng:next() * 20
		local nearest = math.huge
		for _, b in self.bodies do
			if b.role == awayFrom and not b.gone then
				local d = dist(s[1], s[2], b.x, b.z)
				nearest = math.min(nearest, d)
				if d < 120 and self.grid:los(s[1], s[2], b.x, b.z) then
					score -= 80
				end
			end
		end
		score += math.min(nearest, 160)
		if score > bestScore then
			best, bestScore = s, score
		end
	end
	local s = best or self.grid.spawns[1]
	return s[1] + self.rng:range(-3, 3), s[2] + self.rng:range(-3, 3)
end

-------------------------------------------------------------------------------- bots

function Sim.newName(self: any): string
	for _ = 1, 50 do
		local fmt = self.rng:pick(NAME_FMT)
		local a, b = self.rng:pick(NAME_A), self.rng:pick(NAME_B)
		if self.rng:chance(0.4) then
			a = string.upper(string.sub(a, 1, 1)) .. string.sub(a, 2)
			b = string.upper(string.sub(b, 1, 1)) .. string.sub(b, 2)
		end
		local n = string.format(fmt, a, b, self.rng:int(1, 999))
		if not self.usedNames[n] then
			self.usedNames[n] = true
			return n
		end
	end
	return "explorer" .. self.nextBot
end

function Sim.addBot(self: any, kind: string?): any
	local id = self.nextBot
	self.nextBot += 1
	if self.nextBot > 250 then
		self.nextBot = 1
	end
	local x, z = self:farSpawn("entity")
	local b = newBody(id, true, self:newName(), x, z)
	b.seed = self.rng:int(1, 1e6)
	b.personality = kind or self.rng:pick(self.BotBrain.KINDS)
	b.look = self.rng:range(-math.pi, math.pi)
	self.bodies[id] = b
	local mover = self.Mover.new(x, z, { yaw = b.look, radius = 1.2, turnRate = self.rng:range(6, 8.5) })
	local bot = { body = b, mover = mover, think = self.rng:range(0, 0.25) }
	bot.brain = self.BotBrain.new(self, b, mover, b.personality, self.Rng.new(b.seed))
	self.bots[id] = bot
	if self.hooks.botAdded then
		self.hooks.botAdded(b)
	end
	return b
end

function Sim.removeBot(self: any, id: number)
	local bot = self.bots[id]
	if not bot then
		return
	end
	bot.body.gone = true
	if bot.body.role == "entity" then
		self.lastEntityEnd = self.now
	end
	self.bodies[id] = nil
	self.bots[id] = nil
	self.usedNames[bot.body.name] = nil
	if self.hooks.botRemoved then
		self.hooks.botRemoved(bot.body)
	end
end

function Sim.playerCount(self: any): number
	local n = 0
	for _, b in self.bodies do
		if not b.isBot then
			n += 1
		end
	end
	return n
end

function Sim.population(self: any)
	if self.now < self.popAt then
		return
	end
	self.popAt = self.now + 1.5
	local C = self.C
	local players = self:playerCount()
	local want = math.clamp(self.fill - players, C.BOT_MIN, self.fill)
	local have = 0
	for _ in self.bots do
		have += 1
	end
	if have < want then
		self:addBot()
	elseif have > want then
		-- the bot nobody can see and who is furthest from players leaves
		local best, bestScore = nil, -math.huge
		for id, bot in self.bots do
			local b = bot.body
			if b.role == "survivor" then
				local score = 0
				for _, p in self.bodies do
					if not p.isBot then
						local d = dist(b.x, b.z, p.x, p.z)
						score += math.min(d, 150)
						if d < 100 and self.grid:los(b.x, b.z, p.x, p.z) then
							score -= 300
						end
					end
				end
				if score > bestScore then
					best, bestScore = id, score
				end
			end
		end
		if best then
			self:removeBot(best)
		end
	end
end

-------------------------------------------------------------------------------- entities

function Sim.counts(self: any): (number, number, { [string]: any })
	local total, entities, taken = 0, 0, {}
	for _, b in self.bodies do
		total += 1
		if b.role == "entity" then
			entities += 1
			taken[b.entity] = b
		end
	end
	return total, entities, taken
end

function Sim.cap(self: any): number
	local total = self:counts()
	return math.max(1, math.floor(total / (self.C.ENTITY_PER + 1)))
end

function Sim.setRole(self: any, b: any, role: string, kind: string?)
	local def = kind and self.C.ENTITIES[kind]
	b.role = role
	b.entity = if role == "entity" then kind else nil
	b.entitySince = self.now
	b.cooldowns = {}
	b.frozen, b.exhausted, b.sprinting, b.hush = false, false, false, false
	b.lungeUntil = 0
	b.stamina = if def and def.stamina then def.stamina else 0
	b.crouch, b.sprint, b.light = false, false, false
	if role == "survivor" then
		self.lastEntityEnd = self.now
	end
	local bot = self.bots[b.id]
	if bot then
		local m = bot.mover
		m:stop()
		if role == "entity" then
			m.radius = def.radius
			m.turnRate = 6
			m.accel = 40
			bot.ebrain = self.EntityBrain.new(self, b, m, kind, self.Rng.new(b.seed + 7))
			bot.until_ = self.now + self.rng:range(self.C.BOT_ENTITY_TIME[1], self.C.BOT_ENTITY_TIME[2])
		else
			m.radius = 1.2
			m.turnRate = 7
			m.accel = 28
			bot.ebrain = nil
			bot.brain:reset()
		end
		m.frozen = false
		if self.hooks.botChanged then
			self.hooks.botChanged(b)
		end
	end
end

-- can this player become this entity now? (true) or (false, reason)
function Sim.canBecome(self: any, id: any, kind: string): (boolean, string?)
	local b = self.bodies[id]
	if not b then
		return false, "not here"
	end
	if not self.C.ENTITIES[kind] then
		return false, "no such entity"
	end
	if b.role == "entity" then
		return false, "you already are one"
	end
	if self.now - b.chasedAt < self.C.CHASED_LOCK then
		return false, "not while you're being chased"
	end
	local _, entities, taken = self:counts()
	local holder = taken[kind]
	if holder and not holder.isBot then
		return false, holder.name .. " is " .. self.C.ENTITIES[kind].name
	end
	if entities >= self:cap() then
		-- a bot entity gives up its slot for a player
		for _, e in self.bodies do
			if e.role == "entity" and e.isBot then
				return true
			end
		end
		return false, "too many entities right now"
	end
	return true
end

function Sim.becomeEntity(self: any, id: any, kind: string): (boolean, string?, number?, number?)
	local ok, why = self:canBecome(id, kind)
	if not ok then
		return false, why
	end
	local _, entities, taken = self:counts()
	local holder = taken[kind]
	if holder and holder.isBot then
		self:setRole(holder, "survivor")
		entities -= 1
	end
	if entities >= self:cap() then
		for _, e in self.bodies do
			if e.role == "entity" and e.isBot then
				self:setRole(e, "survivor")
				break
			end
		end
	end
	local b = self.bodies[id]
	self:setRole(b, "entity", kind)
	local x, z = self:farSpawn("survivor")
	b.x, b.z = x, z
	return true, nil, x, z
end

function Sim.returnToSurvivor(self: any, id: any): (boolean, string?, number?, number?)
	local b = self.bodies[id]
	if not b or b.role ~= "entity" then
		return false, "you're not an entity"
	end
	local left = self.C.ENTITY_RETURN_AFTER - (self.now - b.entitySince)
	if left > 0 and not b.isBot then
		return false, ("you can turn back in %d s"):format(math.ceil(left))
	end
	self:setRole(b, "survivor")
	local x, z = self:farSpawn("entity")
	b.x, b.z = x, z
	b.protected, b.protectedUntil = true, self.now + self.C.CATCH_PROTECT
	return true, nil, x, z
end

function Sim.cooldownLeft(self: any, b: any, ability: string): number
	return math.max(0, (b.cooldowns[ability] or 0) - self.now)
end

-- run an entity ability for a player or a bot; returns ok, reason
function Sim.useAbility(self: any, b: any, ability: string, on: boolean?): (boolean, string?)
	if b.role ~= "entity" then
		return false, "not an entity"
	end
	local def = self.C.ENTITIES[b.entity]
	local spec
	for _, a in def.abilities do
		if a.id == ability then
			spec = a
		end
	end
	if not spec and not (b.entity == "Pacer" and ability == "Walk") then
		return false, "not your ability"
	end
	if ability == "Sprint" or ability == "Walk" then
		local want = ability == "Sprint" and on ~= false
		b.sprinting = want and not b.exhausted
		return true
	end
	if ability == "Hush" then
		b.hush = if on == nil then not b.hush else on
		return true
	end
	if self:cooldownLeft(b, ability) > 0 then
		return false, "cooling down"
	end
	local grid = self.grid
	if ability == "Blink" then
		if b.frozen then
			return false, "you're being watched"
		end
		local fx, fz = -math.sin(b.look), -math.cos(b.look)
		local bestD = 0
		for d = 11, 3, -1 do
			local tx, tz = b.x + fx * d, b.z + fz * d
			local cx, cz = grid:cellOf(tx, tz)
			if grid:inside(cx, cz) and grid:walkable(cx, cz) and grid:clearPath(b.x, b.z, tx, tz, def.radius) then
				bestD = d
				break
			end
		end
		if bestD < 3 then
			return false, "no room"
		end
		local tx, tz = b.x + fx * bestD, b.z + fz * bestD
		b.x, b.z = tx, tz
		local bot = self.bots[b.id]
		if bot then
			bot.mover.x, bot.mover.z = tx, tz
			bot.mover:stop()
		elseif self.hooks.teleport then
			self.hooks.teleport(b.id, tx, tz)
		end
		b.blinkAt = self.now
		self:emit(tx, tz, self.C.NOISE.creak, "creak", b.id)
	elseif ability == "Lights" then
		self:outage(b.x, b.z, 3, 7)
	elseif ability == "Click" then
		b.clickAt = self.now
		self:emit(b.x, b.z, self.C.NOISE.click, "click", b.id)
		local found = {}
		for _, o in self.bodies do
			if o.role == "survivor" and not o.gone and dist(b.x, b.z, o.x, o.z) < 34 then
				table.insert(found, { id = o.id, x = o.x, z = o.z })
				-- the AI hears what the click finds
				table.insert(self.noises, { x = o.x, z = o.z, r = 40, kind = "echo", src = o.id, t = self.now })
			end
		end
		if self.hooks.reveal and not b.isBot then
			self.hooks.reveal(b.id, found)
		end
	elseif ability == "Lunge" then
		b.lungeUntil = self.now + 1.0
		self:emit(b.x, b.z, self.C.NOISE.thump, "thump", b.id)
	elseif ability == "Wind" then
		b.stamina = def.stamina * 0.8
		b.exhausted = false
	end
	b.cooldowns[ability] = self.now + spec.cooldown
	return true
end

-- the lights go out in a square of cells around a point for a while (Lights Out, and the building's brownouts)
function Sim.outage(self: any, x: number, z: number, rCells: number, seconds: number)
	local grid = self.grid
	local cx, cz = grid:cellOf(x, z)
	local cells = {}
	for gx = cx - rCells, cx + rCells do
		for gz = cz - rCells, cz + rCells do
			if grid:inside(gx, gz) then
				local idx = grid:index(gx, gz)
				grid.outages[idx] = true
				table.insert(cells, idx)
			end
		end
	end
	table.insert(self.outages, { cells = cells, ends = self.now + seconds })
	if self.hooks.lights then
		self.hooks.lights(x, z, rCells, seconds)
	end
end

-- what the brains call
function Sim.ability(self: any, b: any, ability: string, on: boolean?): (boolean, string?)
	return self:useAbility(b, ability, on)
end

-- the speed an entity may move at right now
function Sim.entitySpeed(self: any, b: any): number
	local def = self.C.ENTITIES[b.entity]
	if b.entity == "Pose" then
		return if b.frozen then 0 else def.speed
	elseif b.entity == "Listener" then
		if self.now < b.lungeUntil then
			return 30
		end
		return if b.hush then 8 else def.speed
	elseif b.entity == "Pacer" then
		if b.exhausted then
			return 6
		end
		return if b.sprinting then def.sprint else def.speed
	end
	return def.speed
end

-- is anyone looking at this body? (players: their camera; bots: their eyes)
function Sim.watched(self: any, e: any): boolean
	local grid, C = self.grid, self.C
	local dark = grid:darkAt(e.x, e.z)
	for _, s in self.bodies do
		if s.role == "survivor" and not s.gone then
			local ex, ez, lx, lz, fov
			if s.cam and self.now - s.cam.t < 1.2 then
				ex, ez, lx, lz, fov = s.cam.x, s.cam.z, s.cam.lx, s.cam.lz, C.FOV_PLAYER
			else
				ex, ez, lx, lz = s.x, s.z, -math.sin(s.look), -math.cos(s.look)
				fov = if s.isBot then C.FOV_BOT else C.FOV_PLAYER
			end
			local dx, dz = e.x - ex, e.z - ez
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 125 then
				local inRange
				if dark then
					inRange = d < C.SEE_DARK or (s.light and d < 45)
				else
					inRange = d < 115
				end
				if inRange then
					local ll = math.sqrt(lx * lx + lz * lz)
					if d < 2 or (ll > 1e-3 and (dx * lx + dz * lz) / (d * ll) > math.cos(fov)) then
						if grid:los(ex, ez, e.x, e.z) then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

function Sim.caught(self: any, s: any, e: any)
	e.catchAt = self.now + 2
	e.attackAt = self.now
	e.catches += 1
	s.caughtTimes += 1
	s.protected, s.protectedUntil = true, self.now + self.C.CATCH_PROTECT
	local x, z = self:farSpawn("entity")
	s.x, s.z = x, z
	local bot = self.bots[s.id]
	if bot then
		bot.mover.x, bot.mover.z = x, z
		bot.brain:reset()
		bot.brain:say(self.BotBrain.LINES.caught, true)
	end
	if self.hooks.caught then
		self.hooks.caught(s.id, e.id, x, z)
	end
end

function Sim.entities(self: any, dt: number)
	local now, C, grid = self.now, self.C, self.grid
	local anyEntity = false
	for _, e in self.bodies do
		if e.role == "entity" then
			anyEntity = true
			local def = C.ENTITIES[e.entity]
			if e.entity == "Pose" then
				e.frozen = self:watched(e)
			elseif e.entity == "Pacer" then
				if e.sprinting and e.speed > def.speed + 2 then
					e.stamina = math.max(0, e.stamina - dt)
					if e.stamina <= 0 then
						e.exhausted, e.sprinting = true, false
						e.exhaustedUntil = now + def.exhausted
					end
				elseif not e.sprinting then
					e.stamina = math.min(def.stamina, e.stamina + dt * def.stamina / 6)
				end
				if e.exhausted then
					if now >= (e.exhaustedUntil or 0) then
						e.exhausted = false
					elseif now >= (e.wheezeAt or 0) then
						e.wheezeAt = now + 0.9
						self:emit(e.x, e.z, C.NOISE.wheeze, "wheeze", e.id)
					end
				end
			end
			-- chased / caught
			local range = def.catchRange
			for _, s in self.bodies do
				if s.role == "survivor" and not s.gone then
					local d = dist(e.x, e.z, s.x, s.z)
					if d < 30 and grid:los(e.x, e.z, s.x, s.z) then
						s.chasedAt = now
					end
					if d < range and not s.protected and now >= e.catchAt and not (e.entity == "Pose" and e.frozen)
						and grid:los(e.x, e.z, s.x, s.z) then
						self:caught(s, e)
					end
				end
			end
		end
	end
	-- lights come back on
	local expired = false
	for i = #self.outages, 1, -1 do
		if now >= self.outages[i].ends then
			table.remove(self.outages, i)
			expired = true
		end
	end
	if expired then
		table.clear(grid.outages)
		for _, o in self.outages do
			for _, idx in o.cells do
				grid.outages[idx] = true
			end
		end
	end
	-- a bot may decide to become an entity when none is around (and give it up later)
	if now >= self.botEntityAt then
		self.botEntityAt = now + 5
		local players = self:playerCount()
		if not anyEntity and players > 0 and now - self.lastEntityEnd > C.BOT_ENTITY_AFTER and self.rng:chance(0.3) then
			local best, bestScore = nil, -math.huge
			for _, bot in self.bots do
				local b = bot.body
				if b.role == "survivor" then
					local score = self.rng:next() * 30
					for _, p in self.bodies do
						if not p.isBot then
							local d = dist(b.x, b.z, p.x, p.z)
							score += math.min(d, 150)
							if d < 120 and grid:los(b.x, b.z, p.x, p.z) then
								score -= 500
							end
						end
					end
					if score > bestScore then
						best, bestScore = b, score
					end
				end
			end
			if best and bestScore > 60 then
				self:setRole(best, "entity", self.rng:pick(C.ENTITY_ORDER))
			end
		end
		for _, bot in self.bots do
			if bot.body.role == "entity" and bot.until_ and now > bot.until_ and bot.ebrain.state ~= "chase" then
				self:setRole(bot.body, "survivor")
			end
		end
	end
end

function Sim.footsteps(self: any)
	local now, C, grid = self.now, self.C, self.grid
	for _, b in self.bodies do
		if now >= b.stepAt and b.speed > 2 then
			b.stepAt = now + 0.35
			local r, kind = 0, "walk"
			if b.role == "survivor" then
				if b.crouch then
					r = C.NOISE.crouch
				elseif b.speed > C.WALK + 2 then
					r, kind = C.NOISE.run, "run"
				else
					r = C.NOISE.walk
				end
				if grid:wetAt(b.x, b.z) then
					r *= C.NOISE.wetMul
					kind = "splash"
				end
			elseif b.entity == "Pose" then
				for _, s in self.bodies do
					if s.role == "survivor" and dist(b.x, b.z, s.x, s.z) < 25 then
						r, kind = C.NOISE.creak, "creak"
						break
					end
				end
			elseif b.entity == "Listener" then
				r, kind = if b.hush then 0 else 14, "step"
			elseif b.entity == "Pacer" then
				r, kind = if b.speed > 20 then C.NOISE.thump else 26, "thump"
			end
			if r > 0 then
				self:emit(b.x, b.z, r, kind, b.id)
			end
		end
	end
end

-------------------------------------------------------------------------------- tick

function Sim.tick(self: any, dt: number)
	self.now += dt
	local now = self.now
	-- forget old sounds
	for i = #self.noises, 1, -1 do
		if now - self.noises[i].t > 3 then
			table.remove(self.noises, i)
		end
	end
	for _, b in self.bodies do
		if b.protected and now >= b.protectedUntil then
			b.protected = false
		end
	end
	self:population()
	self:entities(dt)
	-- bots: think in turns (each about 4 times a second), move every tick
	for _, bot in self.bots do
		local b, m = bot.body, bot.mover
		bot.think -= dt
		if bot.think <= 0 then
			bot.think += 0.25
			if bot.ebrain then
				bot.ebrain:think(0.25)
			else
				bot.brain:think(0.25)
			end
		end
		if bot.ebrain then
			local cap = self:entitySpeed(b)
			if b.entity == "Pacer" and (b.sprinting or b.exhausted) then
				m.want = cap
			else
				m.want = math.min(m.want, cap)
			end
			m.frozen = b.frozen
			if b.frozen then
				m.speed = 0
			end
		else
			bot.brain:tick(dt)
		end
		m:step(self.grid, dt)
		b.x, b.z, b.look, b.yaw = m.x, m.z, m.look, m.yaw
		b.vx, b.vz = m.vx, m.vz
		b.speed = math.sqrt(m.vx * m.vx + m.vz * m.vz)
	end
	-- gentle separation so bots don't stand inside each other
	for _, a in self.bots do
		for _, c in self.bots do
			if a ~= c then
				local dx, dz = a.mover.x - c.mover.x, a.mover.z - c.mover.z
				local d2 = dx * dx + dz * dz
				if d2 < 4 and d2 > 1e-4 then
					local d = math.sqrt(d2)
					local push = (2 - d) * 0.25
					a.mover.x, a.mover.z = self.grid:collide(a.mover.x + dx / d * push, a.mover.z + dz / d * push, a.mover.radius)
				end
			end
		end
	end
	self:footsteps()
end

-- someone said something in chat near bots
function Sim.chatted(self: any, id: any, text: string)
	local s = self.bodies[id]
	if not s then
		return
	end
	local best, bestD = nil, 40
	for _, bot in self.bots do
		local b = bot.body
		if b.role == "survivor" then
			local d = dist(b.x, b.z, s.x, s.z)
			local named = string.find(string.lower(text), string.lower(string.sub(b.name, 1, 5)), 1, true)
			if named then
				d = 0
			end
			if d < bestD and (named or self.grid:los(b.x, b.z, s.x, s.z)) then
				best, bestD = bot, d
			end
		end
	end
	if best then
		best.brain:heard(s, text)
	end
end

return Sim
