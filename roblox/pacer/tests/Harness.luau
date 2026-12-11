-- Shared by sim.test.luau and trace.luau: the real level, scripted wanderers, and rounds against the Pacer.
local C = require("../src/ReplicatedStorage/PacerConfig")
local Level = require("../src/ReplicatedStorage/Level")
local Grid = require("../src/ReplicatedStorage/Grid")
local Nav = require("../src/ReplicatedStorage/Nav")
local Body = require("../src/ServerScriptService/Body")
local Belief = require("../src/ServerScriptService/Belief")
local Habits = require("../src/ServerScriptService/Habits")
local Brain = require("../src/ServerScriptService/Brain")

local H = {}
local data = Level.generate(C.SEED, C)
local g = Grid.new(data)
local nav = Nav.new(g)
local mods = { Body = Body, Belief = Belief, Habits = Habits }

local seed = 99
local function rand(): number
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

local function dist(ax, az, bx, bz)
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- a scripted wanderer: roams; when it sees the Pacer it runs (runner) or goes for a cabinet (hider)
local function newAgent(kind: string, x: number, z: number, home: any?)
	return {
		id = kind, kind = kind, x = x, z = z, vx = 0, vz = 0, alive = true, hidden = nil, safeUntil = 0,
		path = nil, pi = 1, speed = C.WALK, stamina = C.STAMINA, mode = "roam", hideUntil = 0, home = home,
		stepAt = 0, replanAt = 0, seenPacerAt = -100, moving = "walk",
	}
end

local ranges: { [number]: { number } } = {}
local function homeRange(cab: any): { number }
	if not ranges[cab.idx] then
		local fx, fz = g:centerIdx(cab.front)
		local list = {}
		for i, d in nav:field(fx, fz, 70) do
			if g:walkableIdx(i) then
				table.insert(list, i)
			end
		end
		table.sort(list)
		ranges[cab.idx] = list
	end
	return ranges[cab.idx]
end

local function follow(a: any, dt: number)
	if not a.path then
		a.vx, a.vz = 0, 0
		return
	end
	local wp = a.path[a.pi]
	if not wp then
		a.path = nil
		return
	end
	local dx, dz = wp[1] - a.x, wp[2] - a.z
	local d = math.sqrt(dx * dx + dz * dz)
	local step = a.speed * dt
	if d <= step then
		a.x, a.z = wp[1], wp[2]
		a.pi += 1
		if a.pi > #a.path then
			a.path = nil
		end
	else
		a.x += dx / d * step
		a.z += dz / d * step
	end
	a.vx, a.vz = dx / math.max(d, 1e-3) * a.speed, dz / math.max(d, 1e-3) * a.speed
end

local function runRound(world: any, brain: any, a: any, maxT: number, trace: any?): any
	local stats = { caught = false, t = maxT, chases = 0, cutoffs = 0, checks = 0, stalks = 0, ambushes = 0,
		reason = nil, sawThroughWall = 0 }
	local dt = 1 / 20
	local p = brain.body
	world.targets = { [a.id] = a }
	world.noises = {}
	world.catch = function(id, reason)
		stats.caught = true
		stats.reason = reason
		a.alive = false
	end
	world.openCabinet = function(idx)
		if a.hidden == idx then
			return a.id
		end
		return nil
	end
	local wasVisible = false
	for step = 1, math.floor(maxT / dt) do
		world.now += dt
		local now = world.now
		-- the wanderer
		local sees = a.alive and not a.hidden and dist(a.x, a.z, p.x, p.z) < 75 and g:los(a.x, a.z, p.x, p.z)
		if sees then
			a.seenPacerAt = now
		end
		if a.hidden then
			a.vx, a.vz = 0, 0
			if now >= a.hideUntil and now - a.seenPacerAt > 6 then
				a.hidden = nil
				table.insert(world.noises, { x = a.x, z = a.z, r = C.NOISE.door, t = now, src = a.id, kind = "door" })
				a.mode = "roam"
			end
		else
			if sees and a.mode == "roam" then
				a.mode = if a.kind == "runner" then "flee" else "hide"
				a.replanAt = 0
			end
			if a.mode == "flee" and now >= a.replanAt then
				a.replanAt = now + 1.5
				local best, bs = nil, -math.huge
				for _ = 1, 40 do
					local i = g.floors[1 + math.floor(rand() * #g.floors)]
					local cx, cz = g:centerIdx(i)
					local s = dist(cx, cz, p.x, p.z) - dist(cx, cz, a.x, a.z) * 0.8
					if s > bs then
						best, bs = i, s
					end
				end
				local cx, cz = g:centerIdx(best)
				a.path, a.pi = nav:path(a.x, a.z, cx, cz, { radius = 1 }), 1
				if now - a.seenPacerAt > 8 then
					a.mode = "roam"
				end
			elseif a.mode == "hide" and not a.path then
				local cab = a.home
				if not cab then
					local field = nav:field(a.x, a.z, 80)
					local bd = math.huge
					for _, c in data.cabinets do
						if field[c.idx] and field[c.idx] < bd then
							cab, bd = c, field[c.idx]
						end
					end
				end
				if cab then
					local fx, fz = g:centerIdx(cab.front)
					a.path, a.pi = nav:path(a.x, a.z, fx, fz, { radius = 1 }), 1
					a.target = cab
				end
				if not a.path then
					a.mode = "flee"
				end
			elseif a.mode == "roam" and not a.path then
				local i = g.floors[1 + math.floor(rand() * #g.floors)]
				if a.home then
					-- a creature of habit keeps to its own patch, round its cabinet
					local near = homeRange(a.home)
					i = near[1 + math.floor(rand() * #near)]
				end
				local cx, cz = g:centerIdx(i)
				a.path, a.pi = nav:path(a.x, a.z, cx, cz, { radius = 1 }), 1
			end
			local sprint = (a.mode == "flee" or a.mode == "hide") and a.stamina > 0
			a.speed = if sprint then C.SPRINT else C.WALK
			a.stamina = if sprint then a.stamina - C.STAMINA_DRAIN * dt else math.min(C.STAMINA, a.stamina + C.STAMINA_REGEN * dt)
			follow(a, dt)
			if a.mode == "hide" and not a.path and a.target then
				a.hidden = a.target.idx
				a.hideUntil = now + 20
				a.target = nil
				table.insert(world.noises, { x = a.x, z = a.z, r = C.NOISE.door, t = now, src = a.id, kind = "door" })
			end
			if now >= a.stepAt and (a.vx ~= 0 or a.vz ~= 0) then
				a.stepAt = now + (if sprint then 0.33 else 0.5)
				table.insert(world.noises, { x = a.x, z = a.z, r = if sprint then C.NOISE.sprint else C.NOISE.walk,
					t = now, src = a.id, kind = if sprint then "sprint" else "walk" })
			end
		end
		while #world.noises > 40 do
			table.remove(world.noises, 1)
		end
		-- the Pacer
		local before = brain.state
		local bx, bz, thinkAt = p.x, p.z, brain.nextThink
		brain:update(dt)
		for _, e in brain:pullEvents() do
			if trace then
				trace(world.now - world.roundStart, e, brain, a)
			end
			if e.kind == "state" then
				if e.to == "chase" then
					stats.chases += 1
				elseif e.to == "stalk" then
					stats.stalks += 1
				elseif e.to == "ambush" then
					stats.ambushes += 1
				end
			elseif e.kind == "cutoff" then
				stats.cutoffs += 1
			elseif e.kind == "check" then
				stats.checks += 1
			end
		end
		-- fairness: whenever it counts someone as seen, there must be a clear line between them
		if brain.nextThink ~= thinkAt and brain.visible[a.id] and not g:los(bx, bz, a.x, a.z) then
			stats.sawThroughWall += 1
		end
		wasVisible = brain.visible[a.id]
		if stats.caught then
			stats.t = now - (world.roundStart or 0)
			break
		end
		local _ = before
	end
	return stats
end

local function far(fromIdx: number, minD: number): number
	local fx, fz = g:centerIdx(fromIdx)
	for _ = 1, 200 do
		local i = g.floors[1 + math.floor(rand() * #g.floors)]
		local cx, cz = g:centerIdx(i)
		if dist(cx, cz, fx, fz) > minD then
			return i
		end
	end
	return g.floors[1]
end

-- a series of rounds against the same Pacer (habits carry over between rounds, like sessions)
local function series(kind: string, rounds: number, learn: boolean, home: any?, start: number?, trace: any?): { any }
	local world = { C = C, grid = g, nav = nav, now = 0, targets = {}, noises = {} }
	local out = {}
	local habits = Habits.new()
	for r = 1, rounds do
		local s = start or g.floors[1 + math.floor(rand() * #g.floors)]
		local ax, az = g:centerIdx(s)
		local pi = far(s, 150)
		local px, pz = g:centerIdx(pi)
		local brain = Brain.new(world, mods, px, pz)
		if not learn then
			habits = Habits.new()
		end
		habits:newSession(C.HABIT_DECAY)
		local a = newAgent(kind, ax, az, home)
		brain:setHabits(a.id, habits)
		world.roundStart = world.now
		local st = runRound(world, brain, a, 150, trace)
		st.fav = habits:favourite()
		table.insert(out, st)
	end
	return out
end

local function summary(name: string, res: { any })
	local caught, total, chases, cut, checks, stalks, amb, wall = 0, 0, 0, 0, 0, 0, 0, 0
	local times = {}
	for _, s in res do
		if s.caught then
			caught += 1
		end
		total += s.t
		chases += s.chases
		cut += s.cutoffs
		checks += s.checks
		stalks += s.stalks
		amb += s.ambushes
		wall += s.sawThroughWall
		table.insert(times, ("%.0f%s"):format(s.t, if s.caught then "" else "+"))
	end
	print(("%-28s caught %d/%d  avg %.0fs  chases %d  cut-offs %d  ambushes %d  stalks %d  cabinet checks %d  [%s]")
		:format(name, caught, #res, total / #res, chases, cut, amb, stalks, checks, table.concat(times, " ")))
	return caught, total / #res, wall
end


H.C, H.data, H.g, H.nav, H.Habits, H.Brain, H.mods = C, data, g, nav, Habits, Brain, mods
H.newAgent, H.runRound, H.series, H.summary, H.far, H.dist = newAgent, runRound, series, summary, far, dist
H.setSeed = function(s: number)
	seed = s
end
return H
