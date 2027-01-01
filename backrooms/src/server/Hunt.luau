--!strict
--!native
-- Running somebody down with your head instead of your legs.  Whoever runs after you plays the next seconds out before he does anything: where you will be if you go on like this,
-- how you usually turn, whether you are running round in a circle, which crawl space you are making for, and where he has to go to be there first.
-- It is the same for all of them (Brain, Familiar); only how fast they are is different.  Numbers only, so whole chases can be played out in a test.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Shared"):WaitForChild("Pace"))
local Nooks = require(Shared:WaitForChild("Shared"):WaitForChild("Nooks"))
local Ways = require(script.Parent:WaitForChild("Ways"))
local Hunt = { stats = { laps = 0, holes = 0, cuts = 0 } }
local AHEAD, TICK = 4.2, 0.22 -- seconds
Hunt.AHEAD = AHEAD
local pi = math.pi
local function wrap(a: number): number return (a + pi) % (2 * pi) - pi end

-- HOW YOU RUN.  He remembers it as long as you are here: whether you turn left or right when you could do either
export type Style = { left: number, right: number, trail: { { number } }, heading: number?, looked: number }
local styles: { [number]: Style } = {}
function Hunt.of(id: number): Style
	local s = styles[id]
	if not s then
		s = { left = 0, right = 0, trail = {}, heading = nil, looked = 0 }
		styles[id] = s
	end
	return s
end
function Hunt.forget(id: number) styles[id] = nil end
-- -1: always left.  1: always right.  Nothing much until he has seen it a few times
function Hunt.bias(s: Style): number return (s.right - s.left) / (s.right + s.left + 3) end
-- a new chase: what you did in the last one is no circle
function Hunt.fresh(id: number)
	local s = Hunt.of(id)
	table.clear(s.trail)
	s.heading = nil
end
-- while he sees you, ten times a second or so
function Hunt.watch(id: number, x: number, z: number, vx: number, vz: number, now: number)
	local s = Hunt.of(id)
	if now - s.looked < 0.12 then return end
	s.looked = now
	local trail = s.trail
	local last = trail[#trail]
	table.insert(trail, { now, x, z, last and last[4] + math.sqrt((x - last[2]) ^ 2 + (z - last[3]) ^ 2) or 0 })
	while #trail > 0 and now - trail[1][1] > 12 do table.remove(trail, 1) end
	if vx * vx + vz * vz < 36 then return end
	local h = math.atan2(vx, -vz) -- to the right is more
	local was = s.heading
	if not was then s.heading = h return end
	local turn = wrap(h - was)
	if math.abs(turn) > 0.9 then
		-- you went round a corner.  Was there any choice?
		if math.abs(turn) < 2.4 then
			local sx, sz = math.sin(was - (turn > 0 and 1 or -1) * pi / 2), -math.cos(was - (turn > 0 and 1 or -1) * pi / 2)
			local from = trail[math.max(1, #trail - 3)]
			if Place.reach(from[2], from[3], sx, sz, 16) > 12 or Place.reach(x, z, sx, sz, 16) > 12 then
				if turn > 0 then s.right += 1 else s.left += 1 end
				if s.right + s.left > 14 then s.right *= 0.8 s.left *= 0.8 end
			end
		end
		s.heading = h
	else
		s.heading = was + turn * 0.25
	end
end
-- are you running round and round something?  Then he knows where you will be: where you were a lap ago.  The squares you will come through, one a third of a second
function Hunt.lap(id: number, now: number): { number }?
	local trail = Hunt.of(id).trail
	local n = #trail
	local last = trail[n]
	if not last or now - last[1] > 1.2 then return nil end
	for i = n - 1, 1, -1 do
		local p = trail[i]
		local gone = last[4] - p[4]
		if gone > 150 then return nil end
		if gone < 30 or (p[2] - last[2]) ^ 2 + (p[3] - last[3]) ^ 2 > 7 * 7 then continue end
		-- and the same way round
		local a, b = trail[math.min(n, i + 3)], trail[math.max(1, n - 3)]
		if (a[2] - p[2]) * (last[2] - b[2]) + (a[3] - p[3]) * (last[3] - b[3]) <= 0 then return nil end
		-- a real way round, not a few steps to and fro
		local wide = 0
		for q = i, n do wide = math.max(wide, (trail[q][2] - p[2]) ^ 2 + (trail[q][3] - p[3]) ^ 2) end
		if wide < 9 * 9 then return nil end
		local out, at = {}, p[1]
		for q = i, n do
			if trail[q][1] >= at then
				table.insert(out, Ways.at(trail[q][2], trail[q][3]))
				at = trail[q][1] + 0.33
			end
		end
		return #out > 3 and out or nil
	end
	return nil
end
-- the crawl space you are making for: near you, and more or less the way you run.  Its box
function Hunt.hole(x: number, z: number, vx: number, vz: number): any
	local v = math.sqrt(vx * vx + vz * vz)
	local best, pick = math.huge, nil
	for _, b in Nooks.all do
		local d = b.door_
		local dx, dz = d[1] + d[3] * 2 - x, d[2] + d[4] * 2 - z
		local far = math.sqrt(dx * dx + dz * dz)
		if far > 52 or far > 8 and v > 4 and (dx * vx + dz * vz) / (far * v) < 0.2 then continue end
		if far < best then best, pick = far, b end
	end
	return pick
end

-- what there is to know about this moment.  speed: his.  bias: Hunt.bias.  lap, hole: as above (the square in front of the hole)
export type Case = { me: number, you: number, vx: number, vz: number, speed: number, bias: number, lap: { number }?, hole: number? }
-- plays the next few seconds out: he runs to square c first and then at you.  how: 1 the way scared people run, looks: how much you mind him; 2 round the circle; 3 to the crawl space.
-- Gives how long it takes until he has you (more than AHEAD: he doesn't)
local function play(k: Case, c: number, how: number, looks: number, late: number): number
	local at, to, own, left, yours, you = 0, c, k.me, -late, 0, k.you
	local px, pz, bias, fast = k.vx, k.vz, k.bias * 5, k.speed * TICK
	local X, Z, near, far = Ways.x, Ways.z, Ways.near, Ways.about -- (about: where he doesn't know the way yet he guesses.  Working it out now would stop the whole game for a moment)
	local lap, hole = k.lap, k.hole
	while at < AHEAD do
		at += TICK
		-- you: on the way you were going, away from him
		if how == 2 and lap then
			you = lap[(at / 0.33) // 1 % #lap + 1]
		else
			yours += Pace.run * TICK
			for _ = 1, 2 do
				local best, pick, long = -math.huge, you, 6
				if how == 3 and hole then
					if you == hole then return AHEAD + 2.5 end -- in there he can't have you
					for _, n in near[you] do
						local v = -far(hole, n)
						if v > best then best, pick, long = v, n, math.sqrt((X[n] - X[you]) ^ 2 + (Z[n] - Z[you]) ^ 2) end
					end
				else
					local l = math.sqrt(px * px + pz * pz) + 0.01
					for _, n in near[you] do
						local dx, dz = X[n] - X[you], Z[n] - Z[you]
						local e = math.sqrt(dx * dx + dz * dz) * l
						local v = far(own, n) * looks + (9 * (dx * px + dz * pz) + bias * (px * dz - pz * dx)) / e
						if v > best then best, pick, long = v, n, e / l end
					end
				end
				if yours < long then break end
				yours -= long
				px, pz = X[pick] - X[you], Z[pick] - Z[you]
				you = pick
			end
		end
		-- him
		left += fast
		for _ = 1, 2 do
			if own == to then to = you end
			if far(own, you) <= 7 then return at + far(own, you) / 60 end
			local best, pick, long = math.huge, own, 6
			for _, n in near[own] do
				local v = far(to, n)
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
Hunt.play = play

-- where you will be in one, two and three seconds if you go on like this, away from him
function Hunt.flight(k: Case): { number }
	local out = {}
	if k.lap then
		for s = 1, 3 do out[s] = k.lap[(s / 0.33) // 1 % #k.lap + 1] end
		return out
	end
	local you, px, pz, yours = k.you, k.vx, k.vz, 0
	local bias = k.bias * 5
	local X, Z = Ways.x, Ways.z
	for s = 1, 3 do
		yours += Pace.run
		for _ = 1, 6 do
			local best, pick, long = -math.huge, you, 6
			local l = math.sqrt(px * px + pz * pz) + 0.01
			for _, n in Ways.near[you] do
				local dx, dz = X[n] - X[you], Z[n] - Z[you]
				local e = math.sqrt(dx * dx + dz * dz)
				local v = Ways.about(k.me, n) * 0.7 + (9 * (dx * px + dz * pz) + bias * (px * dz - pz * dx)) / (e * l)
				if v > best then best, pick, long = v, n, e end
			end
			if yours < long then break end
			yours -= long
			px, pz = X[pick] - X[you], Z[pick] - Z[you]
			you = pick
		end
		out[s] = you
	end
	return out
end

-- where to go: 0 straight at you, or the square that gets him to you sooner.  sure: and only if he has you within so many seconds then.  who: him (x, z, yaw, cut: what he had made up his mind to do).  p: you, as he last saw you
function Hunt.plan(who: any, id: number, x: number, z: number, vx: number, vz: number, speed: number, sooner: number, slow: number, now: number, random: any, sure: number?): number
	local me, you = Ways.at(who.x, who.z), Ways.at(x, z)
	local hole = Hunt.hole(x, z, vx, vz)
	local front = nil
	if hole then
		local d = hole.door_
		front = Ways.at(d[1] + d[3] * 2.6, d[2] + d[4] * 2.6)
		if Ways.about(you, front) > 75 then front = nil end
	end
	local k: Case = { me = me, you = you, vx = vx, vz = vz, speed = speed, bias = Hunt.bias(Hunt.of(id)), lap = Hunt.lap(id, now), hole = front }
	local function worth(c: number): number
		local turn = math.abs(wrap(math.atan2(-(Ways.x[c] - who.x), -(Ways.z[c] - who.z)) - who.yaw))
		local late = math.max(0, turn - 0.6) * slow
		if k.lap then return 0.75 * play(k, c, 2, 1, late) + 0.25 * play(k, c, 1, 0.5, late) end
		local v = (play(k, c, 1, 0.5, late) + play(k, c, 1, 1.4, late)) / 2
		return front and 0.8 * v + 0.2 * play(k, c, 3, 1, late) or v
	end
	local pick, best = 0, worth(you) - sooner
	if who.cut ~= 0 and who.cut ~= me and Ways.about(me, who.cut) > 5 then
		-- he made up his mind; he only drops it for something clearly better
		local v = worth(who.cut) - sooner - 0.4
		if v < best and v < (sure or math.huge) + 0.5 then best, pick = v, who.cut end
	end
	-- first of all where you are running to: the next corner, and the way out after that, and the hole you want to get into
	local ahead = Hunt.flight(k)
	local lap = k.lap
	if lap then
		table.insert(ahead, lap[#lap // 2 + 1])
		table.insert(ahead, lap[#lap * 3 // 4 + 1])
	elseif front then table.insert(ahead, front) end
	for i = 1, 8 do
		local c = ahead[i] or Ways.some(random, you, 8)
		if Ways.about(you, c) < 60 and Ways.about(me, c) < 70 and c ~= me then
			local v = worth(c)
			if v < best and v < (sure or math.huge) then best, pick = v, c end
		end
	end
	if pick ~= 0 and pick ~= who.cut then
		Hunt.stats.cuts += 1
		if lap then Hunt.stats.laps += 1 elseif pick == front then Hunt.stats.holes += 1 end
	end
	return pick
end
return Hunt
