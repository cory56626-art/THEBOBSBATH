-- AI for an entity no player is controlling (a bot who chose to become one).
--   wander       roam, drifting towards where survivors tend to be
--   investigate  walk to a sound it heard
--   chase        a survivor in sight: straight at them (aiming where they're going) while there is line of sight;
--                otherwise follow a path to their last known position, repathing every 0.5-1 s
--   search       check the hiding spots around the last known position, then give up
-- Each entity has its own rules:
--   Pose      can't move while anyone looks at it (the Sim freezes it); prefers routes out of its prey's view;
--             blinks forward when close and unseen; kills the lights around lit prey
--   Listener  sees only a few studs; hunts by ear; clicks (sonar) when it's quiet; lunges at close sounds
--   Pacer     sprints at prey until winded, then wheezes (loudly) while it recovers
-- Pure Luau. Abilities go through world:ability(body, id), which applies the same rules a player would get.

local EntityBrain = {}
EntityBrain.__index = EntityBrain

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function EntityBrain.new(world: any, body: any, mover: any, kind: string, rng: any)
	return setmetatable({
		world = world, body = body, mover = mover, kind = kind, rng = rng,
		def = world.C.ENTITIES[kind],
		state = "wander", stateSince = world.now,
		target = nil :: any, lkp = nil :: any, heard = nil :: any,
		repathAt = 0, goalAt = -100, searchList = {} :: { any }, searchUntil = 0,
		lastThink = world.now, clickAt = world.now + rng:range(3, 6), holdUntil = 0,
	}, EntityBrain)
end

function EntityBrain.setState(self: any, s: string)
	if self.state ~= s then
		self.state = s
		self.stateSince = self.world.now
		self.goalAt = -100
	end
end

function EntityBrain.sightRange(self: any, other: any): number
	local C, grid = self.world.C, self.world.grid
	if self.kind == "Listener" then
		return self.def.sight
	end
	if grid:darkAt(other.x, other.z) then
		return if other.light then C.SEE_BEAM else C.SEE_DARK
	end
	return C.SEE_LIT
end

function EntityBrain.canSee(self: any, other: any): boolean
	local b, grid = self.body, self.world.grid
	local dx, dz = other.x - b.x, other.z - b.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > self:sightRange(other) then
		return false
	end
	if d > 5 then
		local fx, fz = -math.sin(b.look), -math.cos(b.look)
		if (dx * fx + dz * fz) / d < math.cos(math.rad(70)) then
			return false
		end
	end
	return grid:los(b.x, b.z, other.x, other.z)
end

-- the walking cost of a cell for the Pose: stay out of the prey's view
function EntityBrain.sneakCost(self: any, prey: any): (number, number) -> number
	local grid = self.world.grid
	local fx, fz = -math.sin(prey.look or 0), -math.cos(prey.look or 0)
	return function(x: number, z: number): number
		local wx, wz = grid:center(x, z)
		local dx, dz = wx - prey.x, wz - prey.z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 70 and d > 0.1 and (dx * fx + dz * fz) / d > 0.5 and grid:los(prey.x, prey.z, wx, wz) then
			return 5
		end
		return 0
	end
end

function EntityBrain.go(self: any, x: number, z: number, cost: ((number, number) -> number)?)
	local w = self.world
	local path = w.nav.find(w.grid, self.body.x, self.body.z, x, z, { radius = self.mover.radius, cost = cost, maxNodes = 2500 })
	self.mover:setPath(path)
	self.goalAt = w.now
	self.repathAt = w.now + self.rng:range(0.5, 1.0)
	return path ~= nil
end

function EntityBrain.perceive(self: any)
	local w, b, C = self.world, self.body, self.world.C
	local best, bestD = nil, math.huge
	for _, o in w.bodies do
		if o.role == "survivor" and not o.gone and not o.protected then
			local d = dist(b.x, b.z, o.x, o.z)
			if d < bestD and self:canSee(o) then
				best, bestD = o, d
			end
		end
	end
	if best then
		self.target = best
		self.lkp = { x = best.x, z = best.z, t = w.now, vx = best.vx or 0, vz = best.vz or 0 }
		self:setState("chase")
		return
	end
	-- hearing (the Listener hears much further)
	local mul = if self.kind == "Listener" then 1.7 else 1.0
	for _, n in w.noises do
		if n.t > self.lastThink - 0.05 and n.src ~= b.id then
			local src = w.bodies[n.src]
			if not (src and src.role == "entity") then
				local d = dist(b.x, b.z, n.x, n.z)
				local reach = n.r * mul * (if w.grid:los(b.x, b.z, n.x, n.z) then 1 else C.MUFFLE)
				if d < reach and (not self.heard or n.t >= self.heard.t) then
					self.heard = { x = n.x, z = n.z, t = n.t, d = d, src = n.src }
				end
			end
		end
	end
	if self.heard and w.now - self.heard.t < 0.6 then
		local h = self.heard
		if self.state ~= "chase" or (self.lkp and w.now - self.lkp.t > 2) then
			self.lkp = { x = h.x, z = h.z, t = h.t, vx = 0, vz = 0 }
			if self.kind == "Listener" then
				self.target = w.bodies[h.src]
				self:setState("chase")
			elseif self.state ~= "chase" then
				self:setState("investigate")
			end
		end
	end
end

function EntityBrain.think(self: any, dt: number)
	local w, b, m, rng = self.world, self.body, self.mover, self.rng
	local now = w.now
	self:perceive()
	local def = self.def
	local speed = def.speed
	m:face(nil, nil)

	if now < self.holdUntil then
		m.want = 0
		self.lastThink = now
		return
	end

	if self.state == "chase" then
		local t = self.target
		local visible = t and not t.gone and not t.protected and self:canSee(t)
		if visible then
			local d = dist(b.x, b.z, t.x, t.z)
			-- aim a little ahead of where they're running
			local lead = math.min(0.6, d / 40)
			local ax, az = t.x + (t.vx or 0) * lead, t.z + (t.vz or 0) * lead
			if w.grid:clearPath(b.x, b.z, ax, az, m.radius) then
				m:direct(ax, az)
			elseif now >= self.repathAt or m.arrived or m.stuck then
				self:go(ax, az, if self.kind == "Pose" then self:sneakCost(t) else nil)
			end
			-- abilities
			if self.kind == "Pose" and not b.frozen and d < 16 and d > 6 then
				w:ability(b, "Blink")
			elseif self.kind == "Pose" and d < 35 and not w.grid:darkAt(t.x, t.z) then
				w:ability(b, "Lights")
			elseif self.kind == "Listener" and d < 15 then
				w:ability(b, "Lunge")
			elseif self.kind == "Pacer" then
				w:ability(b, "Sprint")
				if b.exhausted and d < 30 then
					w:ability(b, "Wind")
				end
			end
		else
			local l = self.lkp
			if not l then
				self:setState("wander")
			else
				if now >= self.repathAt or m.arrived or m.stuck or self.goalAt < 0 then
					-- where they were going when we lost them
					local age = math.min(1.5, now - l.t)
					self:go(l.x + l.vx * age * 0.5, l.z + l.vz * age * 0.5)
				end
				if dist(b.x, b.z, l.x, l.z) < 4 or now - l.t > 10 then
					self:setState("search")
					self.searchList = {}
					self.searchUntil = now + rng:range(9, 15)
				end
			end
		end
		m.want = speed
	elseif self.state == "investigate" then
		local h = self.heard
		if h and (self.goalAt < 0 or now >= self.repathAt and m.stuck) then
			self:go(h.x, h.z)
		end
		m.want = speed * 0.85
		if m.arrived or (h and dist(b.x, b.z, h.x, h.z) < 4) then
			self.holdUntil = now + rng:range(0.8, 1.8)
			m:face(b.x + rng:range(-10, 10), b.z + rng:range(-10, 10))
			self:setState("search")
			self.searchList = {}
			self.searchUntil = now + rng:range(6, 10)
		end
	elseif self.state == "search" then
		if #self.searchList == 0 then
			-- likely hiding spots around where they vanished
			local grid = w.grid
			local l = self.lkp or { x = b.x, z = b.z }
			local cx, cz = grid:cellOf(l.x, l.z)
			if grid:inside(cx, cz) then
				local list = w.nav.flood(grid, cx, cz, 5)
				for _ = 1, 8 do
					local c = list[rng:int(1, #list)]
					local x, z = c % grid.W, c // grid.W
					if grid:wallCount(x, z) >= 2 or grid:dark(x, z) then
						local wx, wz = grid:center(x, z)
						table.insert(self.searchList, { wx, wz })
					end
					if #self.searchList >= 4 then
						break
					end
				end
			end
			if #self.searchList == 0 then
				table.insert(self.searchList, { b.x + rng:range(-20, 20), b.z + rng:range(-20, 20) })
			end
		end
		if m.arrived or m.stuck or self.goalAt < 0 then
			local p = table.remove(self.searchList, 1)
			if p then
				self:go(p[1], p[2])
			end
		end
		m.want = speed * 0.8
		if now > self.searchUntil then
			self.lkp = nil
			self:setState("wander")
		end
	else -- wander
		if m.arrived or m.stuck or now - self.goalAt > 20 then
			-- drift towards survivors: entities have a nose for people
			local targets = {}
			for _, o in w.bodies do
				if o.role == "survivor" and not o.gone then
					table.insert(targets, o)
				end
			end
			local x, z
			if #targets > 0 and rng:chance(0.55) then
				local o = rng:pick(targets)
				x, z = o.x + rng:range(-35, 35), o.z + rng:range(-35, 35)
			else
				x, z = b.x + rng:range(-70, 70), b.z + rng:range(-70, 70)
			end
			self:go(x, z)
		end
		m.want = speed * 0.7
		if self.kind == "Listener" and now > self.clickAt then
			self.clickAt = now + rng:range(4, 7)
			w:ability(b, "Click")
		end
	end
	if self.kind == "Pacer" and self.state ~= "chase" then
		w:ability(b, "Walk")
	end
	self.lastThink = now
end

return EntityBrain
