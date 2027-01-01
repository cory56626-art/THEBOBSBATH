--!strict
--!native
-- Where he thinks you are.  He never gets told: he keeps 160 guesses of where you could be by now, and moves each of them the way a scared person would go.
-- What he sees strikes guesses out, seeing somebody pulls them all together, and he remembers which places people went to before.
local Ways = require(script.Parent:WaitForChild("Ways"))

local Mind = {}
Mind.__index = Mind
local N = 160
local X, Z = Ways.x, Ways.z
local WIDE = 14 -- squares: with no idea at all, he thinks of the places within this many of where he stands

-- h: the square he stands in
function Mind.new(random: any, h: number)
	local self = setmetatable({ random = random, at = table.create(N, 1), goal = table.create(N, 1), left = table.create(N, 0), hurry = table.create(N, 0), owed = table.create(N, 0), turn = 0, habit = {} :: { [number]: number }, clock = 0 }, Mind)
	self:blank(h)
	return self
end

-- no idea at all.  wide: how many squares round h it could be, if he has some idea
function Mind:blank(h: number, wide: number?)
	for i = 1, N do
		self.at[i] = Ways.some(self.random, h, wide or WIDE)
		self.goal[i] = Ways.some(self.random, h, wide or WIDE)
		self.left[i], self.hurry[i] = 0, 0
	end
end

-- where would somebody at m, moving vx, vz, run to, with him at h?
function Mind:flee(m: number, vx: number, vz: number, h: number): number
	local r = self.random
	local best, pick = -math.huge, m
	local moving = vx * vx + vz * vz > 9
	for _ = 1, 7 do
		local g = Ways.some(r, m, 13)
		local d = Ways.about(m, g)
		if d > 14 and d < 130 then
			local score = (Ways.about(h, g) - d) * 0.03 + (self.habit[g] or 0) * 0.9 - d * 0.006 + (Ways.sees(h, g) and -0.7 or 0) + r:NextNumber(0, 1.6)
			if moving then
				-- people keep going the way they were going
				local bn, bd = m, math.huge
				for _, n in Ways.near[m] do
					local q = Ways.about(g, n) + Ways.about(m, n)
					if q < bd then bd, bn = q, n end
				end
				local dx, dz = X[bn] - X[m], Z[bn] - Z[m]
				score += 1.3 * (dx * vx + dz * vz) / math.max(0.1, math.sqrt((dx * dx + dz * dz) * (vx * vx + vz * vz)))
			end
			if score > best then best, pick = score, g end
		end
	end
	return pick
end

-- he knows (nearly) where you are: every guess goes there.  loose: how far off he could be
function Mind:fix(x: number, z: number, vx: number, vz: number, loose: number, h: number)
	local r = self.random
	for i = 1, N do
		local m = Ways.at(x, z)
		if loose > 0 then
			for _ = 1, 4 do
				local a, d = r:NextNumber(0, 2 * math.pi), loose * math.sqrt(r:NextNumber(0, 1))
				local q = Ways.at(x + math.cos(a) * d, z + math.sin(a) * d)
				if Ways.far(Ways.at(x, z), q) < loose * 2 + 8 then m = q break end
			end
		end
		self.at[i], self.goal[i] = m, self:flee(m, vx, vz, h)
		self.left[i], self.owed[i] = r:NextNumber(0, 5), 0
		self.hurry[i] = r:NextNumber(1.5, 6) -- seconds they keep running before they walk
	end
end

-- time passes: every guess moves on.  If there is too much to work out at once, the rest of them catch up next time
local ENOUGH = 0.002 -- seconds
function Mind:think(dt: number, h: number)
	local r = self.random
	local owed = self.owed
	for i = 1, N do owed[i] += dt end
	local began = os.clock()
	for q = 1, N do
		if q % 4 == 0 and os.clock() - began > ENOUGH then break end
		local i = self.turn % N + 1
		self.turn = i
		dt = owed[i]
		owed[i] = 0
		local m, g = self.at[i], self.goal[i]
		local go = self.left[i] + (self.hurry[i] > 0 and 22 or 9) * dt
		self.hurry[i] -= dt
		for _ = 1, 4 + math.min(8, dt * 4 // 1) do
			if m == g then
				-- there: stay a while, or go somewhere else
				if r:NextNumber(0, 1) < 0.5 * dt then g = self:flee(m, 0, 0, h) else go = 0 break end
			end
			local bn, bd = m, math.huge
			for _, n in Ways.near[m] do
				local q = Ways.about(g, n) + Ways.about(m, n) * 0.5 + r:NextNumber(0, 1.5)
				if q < bd then bd, bn = q, n end
			end
			local step = math.max(4, Ways.about(m, bn))
			if go < step then break end
			go -= step
			m = bn
		end
		self.at[i], self.goal[i], self.left[i] = m, g, go
	end
end

-- he looks round from h and you aren't in any of the places he can see
function Mind:strike(h: number, seen: (number) -> boolean)
	local r = self.random
	local alive, gone = {}, {}
	for i = 1, N do
		if seen(self.at[i]) then table.insert(gone, i) else table.insert(alive, i) end
	end
	if #gone == 0 then return end
	for _, i in gone do
		if #alive > 3 then
			local k = alive[r:NextInteger(1, #alive)]
			self.at[i], self.left[i], self.hurry[i] = self.at[k], r:NextNumber(0, 5), self.hurry[k]
			self.goal[i] = r:NextNumber(0, 1) < 0.5 and self.goal[k] or self:flee(self.at[k], 0, 0, h)
		else
			-- wrong about everything: you could be anywhere he can't see, most likely where people like to go
			local best, pick = -1, self.at[i]
			for _ = 1, 5 do
				local m = Ways.some(r, h, WIDE)
				local s = (seen(m) and 0 or 1) + (self.habit[m] or 0) * 0.5 + r:NextNumber(0, 0.6)
				if s > best then best, pick = s, m end
			end
			self.at[i], self.goal[i], self.left[i], self.hurry[i] = pick, self:flee(pick, 0, 0, h), 0, 0
		end
	end
end

-- the best place to look next: sees the most guesses, soonest, counting where they are going as well as where they are.  And how sure he is
function Mind:best(h: number, now: number?): (number, number)
	local r = self.random
	local function worth(c: number): (number, number)
		local n = 0
		for i = 1, N, 2 do
			local m, g = self.at[i], self.goal[i]
			if m == c or (Ways.about(c, m) < 40 and Ways.sees(c, m)) then n += 1 end
			if g == c or (Ways.about(c, g) < 40 and Ways.sees(c, g)) then n += 0.45 end
		end
		return n / (Ways.about(h, c) / 14 + 1.4), n / (N / 2) / 1.45
	end
	local pick, best, sure = h, -1, 0
	if now and now ~= h then
		local w, s = worth(now)
		pick, best, sure = now, w * 1.35, s -- he doesn't keep changing his mind
	end
	for _ = 1, 16 do
		local i = r:NextInteger(1, N)
		local c = r:NextNumber(0, 1) < 0.65 and self.at[i] or self.goal[i]
		if c ~= h then
			local w, s = worth(c)
			if w > best then pick, best, sure = c, w, s end
		end
	end
	return pick, sure
end

-- the middle of all the places you could be in
function Mind:middle(): (number, number)
	local x, z = 0, 0
	for i = 1, N do x += X[self.at[i]] z += Z[self.at[i]] end
	return x / N, z / N
end
-- somewhere you will come past, and don't see him before you are there
function Mind:trap(h: number): number?
	local r = self.random
	local best, pick = 4, nil
	for _ = 1, 16 do
		local c = self.goal[r:NextInteger(1, N)]
		if c == h or Ways.about(h, c) > 95 then continue end
		local come, seen = 0, 0
		for q = 1, N, 3 do
			if self.goal[q] == c or Ways.about(c, self.goal[q]) < 26 then come += 1 end
			if self.at[q] ~= c and Ways.about(c, self.at[q]) < 60 and Ways.sees(c, self.at[q]) then seen += 1 end
		end
		local v = come - 0.6 * seen - Ways.about(h, c) * 0.06
		if v > best then best, pick = v, c end
	end
	return pick
end

-- somebody was here: people do the same things again
function Mind:learn(x: number, z: number)
	local m = Ways.at(x, z)
	local habit = self.habit
	for k, v in habit do habit[k] = v > 0.03 and v * 0.93 or nil end
	habit[m] = math.min(2, (habit[m] or 0) + 0.8)
	for _, n in Ways.near[m] do habit[n] = math.min(2, (habit[n] or 0) + 0.4) end
end

return Mind
