-- THE PACER's mind. Pure Luau: the Roblox server and the local tests drive it through a `world` table.
--
-- It is smart but fair: it only ever knows what it sees (its filament sees in any light, within a cone, through
-- no walls) and hears (footsteps, cabinet doors). Everything else it works out:
--
--   belief    for every wanderer, a map of where they could be. Time spreads it out (they could have moved, most
--             likely towards the places they like); every cell it looks at and finds empty is ruled out; a noise
--             pulls it towards where the noise came from; seeing someone collapses it onto them.
--   habits    what it learned about each wanderer, saved between sessions: where it found them hiding, which
--             way they turn when chased, which rooms they hang around, whether they run or hide when spotted.
--             The habits weight the belief map, so it looks in your favourite places first.
--   cut-offs  when you break line of sight, it predicts the route you'll run (from your heading and your habits)
--             and, if it can get ahead of you another way, goes round and waits there, silent.
--
-- States (what you hear):
--   wander   loud, heavy footsteps. Sweeps the parts of the level it hasn't looked at lately.
--   stalk    a click, then the footsteps stop. It has a good idea where you are and creeps there.
--   chase    it sees you. 10 mph, then 20, 30, 34. Corners slow it; it can slam into walls.
--   hunt     it just lost you mid-chase: runs your predicted route, or round to cut you off.
--   ambush   at the cut-off point: silent, waiting for you to come round the corner.
--   search   loud again, quicker. Checks the likeliest places, and pulls open cabinets it suspects.
--   check    pulling a cabinet open.
--   kill     the strings have you.
--
-- world = { C, grid, nav, now, targets = { [id] = target }, noises = { noise }, openCabinet(idx) -> id?,
--           catch(id, reason) }
-- target = { id, x, z, vx, vz, alive, hidden = cabinet idx?, safeUntil, moving: "still"|"walk"|"sprint" }
-- noise  = { x, z, r, t, src = target id?, kind }

local Brain = {}
Brain.__index = Brain

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function yawTo(dx: number, dz: number): number
	return math.atan2(-dx, -dz)
end

function Brain.new(world: any, mods: any, x: number, z: number)
	local self = setmetatable({
		world = world, C = world.C, grid = world.grid, nav = world.nav, mods = mods,
		body = mods.Body.new(world.grid, world.nav, world.C, x, z),
		beliefs = {} :: { [any]: any }, weights = {} :: { [any]: any }, habits = {} :: { [any]: any },
		shared = mods.Habits.new(), carry = {} :: { [any]: number },
		contact = {} :: { [any]: any }, visible = {} :: { [any]: boolean },
		state = "wander", stateSince = world.now, focus = nil :: any,
		chaseT = 0, stage = 0, goal = nil :: any, plan = nil :: any,
		headYaw = 0, silent = false, nextThink = 0, nextBelief = 0, nextGoal = 0, repathAt = 0,
		lastNoiseT = world.now, lastClueAt = world.now, field = nil :: any, fieldAt = -100,
		events = {} :: { any }, visCells = {} :: { number }, lastSlamAt = -100, pauseUntil = 0,
		cutoffAt = -100, ambushUntil = 0, debug = {} :: any, rngState = 12345,
		killUntil = 0, checkUntil = 0, checkCab = nil :: any, lastKill = nil :: any,
	}, Brain)
	return self
end

function Brain.rand(self: any): number
	self.rngState = (self.rngState * 1103515245 + 12345) % 2147483648
	return self.rngState / 2147483648
end

function Brain.emit(self: any, kind: string, data: any?)
	local e = data or {}
	e.kind = kind
	table.insert(self.events, e)
end

function Brain.pullEvents(self: any): { any }
	local e = self.events
	self.events = {}
	return e
end

function Brain.setShared(self: any, shared: any)
	self.shared = shared
end

-- a wanderer's habits arrived (loaded from the DataStore): rebuild where it expects them to be
function Brain.setHabits(self: any, id: any, habits: any)
	self.habits[id] = habits
	self.weights[id] = habits:weights(self.grid, self.shared)
	if not self.beliefs[id] then
		self.beliefs[id] = self.mods.Belief.new(self.grid, self.weights[id])
	end
end

function Brain.forget(self: any, id: any)
	self.beliefs[id], self.weights[id], self.habits[id], self.contact[id], self.visible[id] = nil, nil, nil, nil, nil
	if self.focus == id then
		self.focus = nil
	end
end

-- someone (re)spawned: it doesn't know where
function Brain.respawned(self: any, id: any)
	if self.beliefs[id] then
		self.beliefs[id]:reset(self.weights[id])
	end
	self.contact[id] = nil
end

function Brain.setState(self: any, s: string)
	if self.state ~= s then
		local was = self.state
		self.state = s
		self.stateSince = self.world.now
		self.goal = nil
		self.nextGoal = 0
		local silent = s == "stalk" or s == "ambush" or s == "check" or s == "kill"
		if silent and not self.silent and (s == "stalk" or s == "ambush") then
			self:emit("click") -- "If you hear a click and the footsteps stop, it's already looking for you."
		end
		self.silent = silent
		self:emit("state", { from = was, to = s })
	end
end

-- ------------------------------------------------------------------------------------------------- perception
function Brain.eyeYaw(self: any): number
	return self.body.look + self.headYaw
end

function Brain.canSee(self: any, t: any): boolean
	if not t.alive or t.hidden then
		return false
	end
	local b, C = self.body, self.C
	local dx, dz = t.x - b.x, t.z - b.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > C.SIGHT then
		return false
	end
	if d > C.NEAR_SENSE then
		local yaw = self:eyeYaw()
		local fx, fz = -math.sin(yaw), -math.cos(yaw)
		if (dx * fx + dz * fz) / d < math.cos(C.FOV) then
			return false
		end
	end
	return self.grid:los(b.x, b.z, t.x, t.z)
end

-- every floor cell it can see right now (for ruling cells out)
function Brain.computeVisible(self: any)
	local g, b, C = self.grid, self.body, self.C
	local cells = self.visCells
	table.clear(cells)
	local s = g.cell
	local r = math.ceil(C.SIGHT / s)
	local cx, cz = g:cellOf(b.x, b.z)
	local yaw = self:eyeYaw()
	local fx, fz = -math.sin(yaw), -math.cos(yaw)
	local cosF = math.cos(C.FOV)
	for x = math.max(0, cx - r), math.min(g.W - 1, cx + r) do
		for z = math.max(0, cz - r), math.min(g.H - 1, cz + r) do
			if g:walkable(x, z) then
				local wx, wz = (x + 0.5) * s, (z + 0.5) * s
				local dx, dz = wx - b.x, wz - b.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d <= C.SIGHT and (d <= C.NEAR_SENSE + s or (dx * fx + dz * fz) / d >= cosF)
					and g:los(b.x, b.z, wx, wz) then
					table.insert(cells, z * g.W + x + 1)
				end
			end
		end
	end
	return cells
end

function Brain.ensure(self: any, id: any)
	if not self.beliefs[id] then
		self.habits[id] = self.habits[id] or self.mods.Habits.new()
		self.weights[id] = self.habits[id]:weights(self.grid, self.shared)
		self.beliefs[id] = self.mods.Belief.new(self.grid, self.weights[id])
	end
	self.contact[id] = self.contact[id] or {
		seen = false, seenAt = -100, lostAt = -100, heardAt = -100, x = 0, z = 0, vx = 0, vz = 0, trail = {},
		firstAt = -100, firstPending = false, everSeen = false,
	}
	return self.contact[id]
end

function Brain.perceive(self: any)
	local w, now, g = self.world, self.world.now, self.grid
	for id, t in w.targets do
		local c = self:ensure(id)
		local sees = t.alive and now >= (t.safeUntil or 0) and self:canSee(t)
		if sees then
			if not c.seen then
				-- found again after losing them: remember where they were
				if c.everSeen and now - c.lostAt > 3 and now - c.lostAt < 90 then
					self.habits[id]:recordHide(g:idxAt(t.x, t.z), 1)
				end
				c.everSeen = true
			end
			c.seen = true
			c.seenAt = now
			c.x, c.z, c.vx, c.vz = t.x, t.z, t.vx or 0, t.vz or 0
			self.lastClueAt = now
			self:watchTurns(id, t, c)
			self.habits[id]:recordHaunt(g:roomOf(g:idxAt(t.x, t.z)), 0.1)
		elseif c.seen then
			c.seen = false
			c.lostAt = now
		end
		self.visible[id] = sees
		if not t.alive then
			c.seen = false
		end
	end
	-- noises since the last look
	local C = self.C
	local b = self.body
	local newest = self.lastNoiseT
	for _, n in w.noises do
		if n.t > self.lastNoiseT then
			newest = math.max(newest, n.t)
			local t = n.src and w.targets[n.src]
			if t and t.alive and not self.visible[n.src] then
				local d = dist(b.x, b.z, n.x, n.z)
				local los = g:los(b.x, b.z, n.x, n.z)
				local reach = n.r * (if los then 1 else C.MUFFLE)
				if d < reach then
					local c = self:ensure(n.src)
					local sigma = math.max(C.CELL * 1.1, d * 0.12) * (if los then 1 else 1.6)
					if n.kind == "door" then
						sigma = math.max(C.CELL * 0.8, d * 0.06)
					end
					self.beliefs[n.src]:heard(n.x, n.z, sigma)
					c.heardAt = now
					c.heardKind = n.kind
					self.lastClueAt = now
					self:emit("heard", { x = n.x, z = n.z, kind = n.kind })
				end
			end
		end
	end
	self.lastNoiseT = newest
end

-- learning which way someone turns when they run from it (only from what it watches them do)
function Brain.watchTurns(self: any, id: any, t: any, c: any)
	if self.state ~= "chase" and self.state ~= "hunt" then
		return
	end
	local g = self.grid
	local i = g:idxAt(t.x, t.z)
	local trail = c.trail
	if trail[#trail] ~= i then
		table.insert(trail, i)
		if #trail > 3 then
			table.remove(trail, 1)
		end
		if #trail == 3 then
			local ax, az = g:xz(trail[1])
			local jx, jz = g:xz(trail[2])
			local bx, bz = g:xz(trail[3])
			local inx, inz = jx - ax, jz - az
			local outx, outz = bx - jx, bz - jz
			-- only proper choices: 4-neighbour steps through a junction, moving away from the Pacer
			if math.abs(inx) + math.abs(inz) == 1 and math.abs(outx) + math.abs(outz) == 1 and g:exits(jx, jz) >= 3 then
				local cross = inx * outz - inz * outx
				local dot = inx * outx + inz * outz
				local kind = if cross > 0 then "r" elseif cross < 0 then "l" elseif dot > 0 then "s" else nil
				if kind then
					self.habits[id]:recordTurn(kind)
				end
			end
		end
	end
end

-- ------------------------------------------------------------------------------------------------- belief upkeep
function Brain.updateBeliefs(self: any, dt: number)
	local w, C, b, now, g = self.world, self.C, self.body, self.world.now, self.grid
	local cells = self:computeVisible()
	for id, t in w.targets do
		local c = self:ensure(id)
		local bel = self.beliefs[id]
		if not t.alive then
			continue
		end
		if self.visible[id] then
			bel:seen(g:idxAt(t.x, t.z))
		else
			local chased = now - c.seenAt < 12
			local v = if chased then C.SPRINT * 0.85 else C.WALK * 1.1
			self.carry[id] = (self.carry[id] or 0) + v * dt / C.CELL
			local steps = math.floor(self.carry[id])
			self.carry[id] -= steps
			if steps > 0 then
				local flee = nil
				if chased then
					local px, pz = b.x, b.z
					flee = function(from: number, to: number): number
						local fx, fz = g:centerIdx(from)
						local tx, tz = g:centerIdx(to)
						return if dist(tx, tz, px, pz) > dist(fx, fz, px, pz) then 1.7 else 0.45
					end
				end
				bel:predict(math.min(steps, 4), self.weights[id], if chased then 0.6 else 1.4, flee)
			end
			if not bel:clear(cells, C.SEEN_KEEP) then
				bel:reset(self.weights[id])
				bel:clear(cells, C.SEEN_KEEP)
			end
		end
		if self.habits[id].dirty and now - (c.weightsAt or 0) > 20 then
			c.weightsAt = now
			self.weights[id] = self.habits[id]:weights(g, self.shared)
		end
	end
end

-- walking distances from the Pacer (recomputed at most twice a second)
function Brain.distField(self: any)
	local now = self.world.now
	if not self.field or now - self.fieldAt > 0.5 then
		self.field = self.nav:field(self.body.x, self.body.z)
		self.fieldAt = now
	end
	return self.field
end

-- the place to look next for a wanderer: likely, and not too far to walk
function Brain.bestCell(self: any, bel: any, speed: number, k: number?): (number?, number)
	local field = self:distField()
	local best, bs = nil, -1
	for _, e in bel:top(k or 90) do
		local i, p = e[1], e[2]
		local d = field[i]
		if d then
			local s = p / (1 + d / speed / 6)
			if s > bs then
				best, bs = i, s
			end
		end
	end
	return best, bs
end

-- ------------------------------------------------------------------------------------------------- prediction
-- The route someone running from it will most likely take: along their heading, choosing at each junction the
-- way they usually turn, away from the Pacer, towards the places they like to hide.
function Brain.predictRoute(self: any, id: any): ({ number }, number?)
	local g, b, c, h = self.grid, self.body, self.contact[id], self.habits[id]
	local sx, sz = g:cellOf(c.x, c.z)
	local hx, hz = c.vx, c.vz
	if hx * hx + hz * hz < 4 then
		hx, hz = c.x - b.x, c.z - b.z
	end
	local dx, dz
	if math.abs(hx) > math.abs(hz) then
		dx, dz = if hx > 0 then 1 else -1, 0
	else
		dx, dz = 0, if hz > 0 then 1 else -1
	end
	local pl, pr, ps = h:turnOdds()
	local hideFirst = h:hideFirstOdds()
	local route = {}
	local x, z = sx, sz
	local seen = {}
	local destCab = nil
	for _ = 1, 45 do
		seen[g:idx(x, z)] = true
		-- a cabinet they like, right here: that's where they're going
		for _, cab in g.frontOf[g:idx(x, z)] or {} do
			local n = h:hideCount(cab.idx) + 0.3 * self.shared:hideCount(cab.idx)
			if n >= 1 and hideFirst > 0.4 then
				destCab = cab.idx
			end
		end
		if destCab then
			break
		end
		local best, bs = nil, -1
		for _, opt in { { dx, dz, ps }, { dz, -dx, pl }, { -dz, dx, pr } } do
			-- (dz, -dx) is a left turn and (-dz, dx) a right turn when facing (dx, dz) in Roblox's x/z
			local nx, nz = x + opt[1], z + opt[2]
			if g:walkable(nx, nz) and not seen[g:idx(nx, nz)] then
				local cx, cz = g:center(x, z)
				local nwx, nwz = g:center(nx, nz)
				local away = if dist(nwx, nwz, b.x, b.z) > dist(cx, cz, b.x, b.z) then 1.4 else 0.6
				local s = opt[3] * away
				if s > bs then
					best, bs = opt, s
				end
			end
		end
		if not best then
			break
		end
		x, z = x + best[1], z + best[2]
		dx, dz = best[1], best[2]
		table.insert(route, g:idx(x, z))
	end
	return route, destCab
end

-- Somewhere along their route it can reach first by another way: go there and wait.
function Brain.planIntercept(self: any, id: any): any
	local g, C, c = self.grid, self.C, self.contact[id]
	local route, destCab = self:predictRoute(id)
	local field = self.nav:field(self.body.x, self.body.z)
	self.field, self.fieldAt = field, self.world.now
	local speed = math.max(self:stageSpeed(), C.STAGES[2] * C.MPH)
	local lost = self.world.now - c.lostAt
	local lkp = g:idxAt(c.x, c.z)
	local viaThem = field[lkp] or math.huge
	local plan = { route = route, cab = destCab, kind = "follow", cell = route[#route] }
	if destCab then
		plan.kind, plan.cell = "cabinet", destCab
		return plan
	end
	for k, cell in route do
		local tThem = k * C.CELL / C.SPRINT - lost -- seconds until they get there
		local d = field[cell]
		if d and tThem > 0.3 then
			local tMe = d / speed
			-- a real cut-off: it gets there first, by a way that doesn't run through them
			if tMe + 0.35 < tThem and d < viaThem + k * C.CELL * 0.8 and k >= 3 then
				plan.kind, plan.cell, plan.at = "cutoff", cell, k
				-- face back along their route: that's where they'll come from
				local prev = route[math.max(1, k - 1)]
				local px, pz = g:centerIdx(prev)
				local qx, qz = g:centerIdx(cell)
				plan.faceYaw = yawTo(px - qx, pz - qz)
				return plan
			end
		end
	end
	-- no way round: chase along their route, a little ahead of where they probably are
	local ahead = math.clamp(math.floor(lost * C.SPRINT / C.CELL) + 5, 1, math.max(1, #route))
	plan.cell = route[ahead] or lkp
	return plan
end

-- ------------------------------------------------------------------------------------------------- speed
function Brain.stageOf(self: any, t: number): number
	local C = self.C
	local s = 1
	for k, at in C.STAGE_AT do
		if t >= at then
			s = k
		end
	end
	return s
end

function Brain.stageSpeed(self: any): number
	if self.stage <= 0 then
		return self.C.STAGES[1] * self.C.MPH
	end
	return self.C.STAGES[self.stage] * self.C.MPH
end

-- ------------------------------------------------------------------------------------------------- acting
function Brain.goCell(self: any, i: number, kind: string?)
	local g = self.grid
	local cab = g.cabinetAt[i]
	local tx, tz
	if cab then
		tx, tz = g:centerIdx(cab.front)
	else
		tx, tz = g:centerIdx(i)
	end
	self.goal = { idx = i, x = tx, z = tz, cab = cab, kind = kind }
	if not self.body:moveTo(tx, tz) then
		self.goal = nil
		return false
	end
	return true
end

function Brain.catch(self: any, id: any, t: any, via: string)
	local g, now = self.grid, self.world.now
	local h = self.habits[id]
	local cell = if t.hidden then t.hidden else g:idxAt(t.x, t.z)
	local n = h:hideCount(cell)
	local reason
	if t.hidden and n >= 1.5 then
		reason = { code = "habit", n = math.floor(n + 0.5) }
	elseif t.hidden then
		reason = { code = if (self.contact[id].heardKind == "door") then "door" else "cabinet" }
	elseif now - self.cutoffAt < 6 then
		local pl, pr = h:turnOdds()
		if pl > 0.5 or pr > 0.5 then
			reason = { code = "turn", dir = if pl > pr then "left" else "right" }
		else
			reason = { code = "cutoff" }
		end
	elseif via == "stalk" or via == "ambush" then
		reason = { code = "stalk" }
	else
		reason = { code = "chase", mph = if self.stage > 0 then self.C.STAGES[self.stage] else 10 }
	end
	h.caught += 1
	h:recordHide(cell, if t.hidden then 1 else 0.5)
	self.lastKill = { id = id, reason = reason, at = now }
	self:setState("kill")
	self.killUntil = now + self.C.KILL_TIME
	self.body:halt()
	self.focus = nil
	self:emit("kill", { id = id, reason = reason, x = t.x, z = t.z, cab = t.hidden })
	if self.world.catch then
		self.world.catch(id, reason)
	end
	self.beliefs[id]:reset(self.weights[id])
	self.contact[id].seen = false
end

function Brain.startCheck(self: any, cab: any)
	local g = self.grid
	self:setState("check")
	self.checkCab = cab
	self.checkUntil = self.world.now + self.C.CHECK_TIME
	self.body:halt()
	local cx, cz = g:centerIdx(cab.idx)
	self.body:face(yawTo(cx - self.body.x, cz - self.body.z))
	self:emit("check", { cab = cab.idx })
end

-- the wanderer it is after now: one it can see, else the one it knows most about
function Brain.pickFocus(self: any): any
	local w, b = self.world, self.body
	local best, bd = nil, math.huge
	for id, t in w.targets do
		if self.visible[id] then
			local d = dist(b.x, b.z, t.x, t.z) - (if id == self.focus then 12 else 0)
			if d < bd then
				best, bd = id, d
			end
		end
	end
	if best then
		return best, true
	end
	local bestMass, bestId = 0, nil
	for id, bel in self.beliefs do
		local t = w.targets[id]
		if t and t.alive then
			local _, mass = bel:peak(3)
			if id == self.focus then
				mass *= 1.5
			end
			if mass > bestMass then
				bestMass, bestId = mass, id
			end
		end
	end
	return bestId, false
end

function Brain.think(self: any, dt: number)
	local w, C, b, g, now = self.world, self.C, self.body, self.grid, self.world.now
	self:perceive()

	-- catching: anyone in reach who isn't hidden (touch counts, even unseen)
	if self.state ~= "kill" then
		for id, t in w.targets do
			if t.alive and not t.hidden and now >= (t.safeUntil or 0) and dist(b.x, b.z, t.x, t.z) < C.CATCH then
				self:catch(id, t, self.state)
				return
			end
		end
	end

	if self.state == "kill" then
		if now >= self.killUntil then
			self:setState("search")
			self.lastClueAt = now
		end
		return
	end

	if self.state == "check" then
		if now >= self.checkUntil then
			local cab = self.checkCab
			local who = w.openCabinet and w.openCabinet(cab.idx)
			if who and w.targets[who] and w.targets[who].alive then
				self:catch(who, w.targets[who], "check")
				return
			end
			for _, bel in self.beliefs do
				bel.p[cab.idx] = 0
				if bel:normalize() == 0 then
					bel:reset()
				end
			end
			self:emit("checked", { cab = cab.idx })
			self.body:face(nil)
			self:setState("search")
		end
		return
	end

	local focus, sees = self:pickFocus()
	self.focus = focus

	-- the first moments after it spots you: do you run, or hide?
	for id, c in self.contact do
		if c.firstPending and now - c.firstAt > 1.6 then
			c.firstPending = false
			local t = w.targets[id]
			if t and t.alive then
				self.habits[id]:recordFirst(if t.hidden then "hide" else "run")
			end
		end
	end

	if sees then
		local t = w.targets[focus]
		local c = self.contact[focus]
		if self.state ~= "chase" then
			if self.state ~= "hunt" and self.state ~= "ambush" then
				self.chaseT = 0
				c.firstAt, c.firstPending = now, true
				self:emit("spotted", { id = focus })
			end
			self:setState("chase")
		end
		self.chaseT += dt
		self.stage = self:stageOf(self.chaseT)
		-- run at them, a little ahead of where they're going
		local d = dist(b.x, b.z, t.x, t.z)
		local lead = math.min(0.45, d / math.max(self:stageSpeed(), 10))
		local ax, az = t.x + (t.vx or 0) * lead, t.z + (t.vz or 0) * lead
		if not g:walkable(g:cellOf(ax, az)) then
			ax, az = t.x, t.z
		end
		if g:clearPath(b.x, b.z, ax, az, C.RADIUS) then
			b:direct(ax, az)
		elseif now >= self.repathAt or b.arrived or b.stuck then
			b:moveTo(ax, az)
			self.repathAt = now + 0.25
		end
		b.want = self:stageSpeed()
		self.headYaw = math.clamp(wrap(yawTo(t.x - b.x, t.z - b.z) - b.look), -1.1, 1.1)
		return
	end

	-- not seeing anyone
	if self.state == "chase" then
		-- just lost them: predict, and cut them off if it can
		self:setState("hunt")
		if focus and self.contact[focus] then
			self.plan = self:planIntercept(focus)
			if self.plan.cab then
				self:goCell(self.plan.cab, "cabinet")
			elseif self.plan.cell then
				self:goCell(self.plan.cell, self.plan.kind)
				if self.plan.kind == "cutoff" then
					self.cutoffAt = now
					self:emit("cutoff", { cell = self.plan.cell })
				end
			end
		end
	end

	if self.state == "hunt" then
		local c = focus and self.contact[focus]
		local lost = if c then now - c.lostAt else 99
		-- still in pursuit: it keeps building speed for a few seconds, then winds down
		self.chaseT = if lost < 4 then self.chaseT + dt else math.max(0, self.chaseT - dt * 1.4)
		self.stage = if self.chaseT > 0 then self:stageOf(self.chaseT) else 1
		b.want = self:stageSpeed()
		self.headYaw = math.sin(now * 2.3) * 0.6
		-- they went into a cabinet (the weight has pooled inside one): pull it open
		if focus and not (self.goal and self.goal.cab) then
			local peak = self.beliefs[focus]:peak(0)
			if peak and g.cabinetAt[peak] and self.beliefs[focus]:at(peak) > 0.5 then
				self:goCell(peak, "cabinet")
			end
		end
		-- a fresh noise beats the prediction
		if c and now - c.heardAt < 0.4 and focus then
			local peak = self.beliefs[focus]:peak(2)
			if peak then
				self:goCell(peak, "heard")
			end
		end
		if self.goal and (b.arrived or b.stuck) then
			if self.goal.cab then
				self:startCheck(self.goal.cab)
				return
			elseif self.goal.kind == "cutoff" then
				self:setState("ambush")
				self.ambushUntil = now + 3.2
				b:halt()
				b:face(self.plan and self.plan.faceYaw)
				return
			end
			self:setState("search")
		elseif not self.goal or lost > 8 then
			self:setState("search")
		end
		return
	end

	if self.state == "ambush" then
		b.want = 0
		self.headYaw = math.sin(now * 0.9) * 0.35
		if now >= self.ambushUntil then
			b:face(nil)
			self:setState("search")
		end
		return
	end

	-- stalk / search / wander, all driven by the belief maps
	local bel = focus and self.beliefs[focus]
	local peak, mass = nil, 0
	if bel then
		peak, mass = bel:peak(3)
	end
	local field = self:distField()
	local peakDist = if peak then field[peak] or math.huge else math.huge

	if self.state == "wander" or self.state == "search" then
		-- it has a good idea where someone is, and it's close: go quiet
		if peak and mass > 0.42 and peakDist < 95 and now - self.stateSince > 0.8 then
			self:setState("stalk")
		elseif self.state == "wander" and peak and mass > 0.22 and now - self.lastClueAt < 2 and peakDist < 140 then
			-- it heard something it can place well enough: it goes to look
			self:setState("search")
		end
	elseif self.state == "stalk" then
		if mass < 0.18 or now - self.stateSince > 24 then
			self:setState("search")
		end
	end

	if self.state == "stalk" then
		b.want = C.STALK_SPEED
		self.headYaw = math.sin(now * 0.7) * 0.25
		if peak and (not self.goal or self.goal.idx ~= peak) and now >= self.nextGoal then
			self.nextGoal = now + 0.8
			self:goCell(peak, "stalk")
		end
		if self.goal and (b.arrived or b.stuck) then
			if self.goal.cab and bel and bel:at(self.goal.cab.idx) > 0.15 then
				self:startCheck(self.goal.cab)
				return
			end
			self.goal = nil
		end
		return
	end

	if self.state == "search" then
		b.want = C.SEARCH_SPEED
		self.headYaw = math.sin(now * 1.6) * 1.0
		if now - math.max(self.lastClueAt, self.stateSince) > C.GIVE_UP then
			if focus and self.habits[focus] then
				self.habits[focus].escaped += 1
			end
			self:setState("wander")
			return
		end
		if bel and (not self.goal or b.arrived or b.stuck or now >= self.nextGoal) then
			if self.goal and self.goal.cab and (b.arrived or b.stuck) and bel:at(self.goal.cab.idx) > 0.04 then
				self:startCheck(self.goal.cab)
				return
			end
			self.nextGoal = now + 2.5
			local cell = self:bestCell(bel, C.SEARCH_SPEED)
			if cell and (not self.goal or self.goal.idx ~= cell or b.arrived) then
				self:goCell(cell, "search")
			end
		elseif not bel then
			self:setState("wander")
		end
		return
	end

	-- wander: sweep the places it hasn't looked at lately (where everyone's belief is still spread)
	b.want = if now < self.pauseUntil then 0 else C.WANDER_SPEED
	self.headYaw = if now < self.pauseUntil then math.sin(now * 1.3) * 1.2 else math.sin(now * 0.5) * 0.5
	if now >= self.pauseUntil and (not self.goal or b.arrived or b.stuck or now >= self.nextGoal) then
		if self.goal and b.arrived and self:rand() < 0.25 then
			-- stops dead and listens
			self.pauseUntil = now + 2 + self:rand() * 2.5
			self.goal = nil
			b:halt()
			return
		end
		self.nextGoal = now + 25
		local bestI, bestS = nil, -1
		for _ = 1, 50 do
			local i = g.floors[1 + math.floor(self:rand() * #g.floors)]
			local d = field[i]
			if d and d > 30 then
				local p = 0
				for _, bl in self.beliefs do
					p += bl:at(i)
				end
				local s = (p + 1e-5) * (0.6 + self:rand()) / (1 + d / 140)
				if s > bestS then
					bestI, bestS = i, s
				end
			end
		end
		if bestI then
			self:goCell(bestI, "wander")
		end
	end
end

-- called every sim step (20 Hz or so)
function Brain.update(self: any, dt: number)
	local now = self.world.now
	if now >= self.nextBelief then
		local bdt = 1 / self.C.BELIEF_HZ
		self.nextBelief = now + bdt
		self:updateBeliefs(bdt)
	end
	if now >= self.nextThink then
		self.nextThink = now + 0.1
		self:think(0.1)
	end
	if self.state ~= "chase" and self.state ~= "hunt" then
		self.stage = 0
	end
	local slam = self.body:step(dt)
	if slam > 0 and now - self.lastSlamAt > 0.6 then
		self.lastSlamAt = now
		self:emit("slam", { speed = slam, x = self.body.x, z = self.body.z })
	end
end

-- what it's thinking, for the owner's MIND view and the tests
function Brain.snapshot(self: any): any
	local top = {}
	local bel = self.focus and self.beliefs[self.focus]
	if bel then
		for _, e in bel:top(48) do
			table.insert(top, { e[1], math.floor(e[2] * 1000 + 0.5) / 1000 })
		end
	end
	return {
		state = self.state, stage = self.stage, focus = self.focus, goal = self.goal and self.goal.idx,
		goalKind = self.goal and self.goal.kind, route = self.plan and self.plan.route, top = top,
	}
end

return Brain
