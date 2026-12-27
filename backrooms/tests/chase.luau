-- lune run tests/chase.luau : plays out long games with one runner of so-so skill and says how the chases go
local load = require("./load")
local Place, Brain = load("shared/Place"), load("server/Brain")
local function rng(seed)
	local s = seed
	local function n() s = (s * 1103515245 + 12345) % 2147483648; return s / 2147483648 end
	return { NextNumber = function(_, a, b) return a + (b - a) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end }
end
local Pace = load("shared/Pace")
local WALK, RUN = Pace.walk, tonumber(require("@lune/process").args[1] or Pace.run)
local caught, away, first, chases, stare, bumps, long = 0, 0, {}, 0, 0, 0, {}
local minutes = 0
local D0, fresh = 0, -1
local LOGIT = require("@lune/process").args[2] ~= nil
for game_ = 1, 12 do
	local R = rng(game_ * 77 + 3)
	local s = Place.spots[R:NextInteger(1, #Place.spots)]
	local b = Brain.new(s[1], s[2], 0, 0, R)
	local me = { id = 1, x = 0, z = 0, speed = 0 }
	local way, step, replan, calm, react = nil, 1, 0, 0, nil
	local function wake()
		for _ = 1, 60 do
			local q = Place.spots[R:NextInteger(1, #Place.spots)]
			if (q[1] - b.x) ^ 2 + (q[2] - b.z) ^ 2 > 70 ^ 2 and not Place.clear(q[1], q[2], b.x, b.z) then me.x, me.z = q[1], q[2] break end
		end
		way = nil
	end
	wake()
	local mode, born, runAt, dt = b.mode, 0, 0, 1 / 30
	for i = 1, 30 * 60 * 5 do
		local now = i * dt
		local ox, oz = b.x, b.z
		b:update(now, b.mode == "catch" and {} or { me })
		local moved = math.sqrt((b.x - ox) ^ 2 + (b.z - oz) ^ 2)
		assert(b.mode == "catch" or moved < 1.1, "he jumped " .. moved)
		assert(b.x == b.x and Place.clear(b.x, b.z, b.x, b.z, 0.6) or b.mode == "catch", "inside a wall")
		if b.mode ~= mode then
			if b.mode == "run" then chases += 1; runAt = now; D0 = math.sqrt((me.x - b.x) ^ 2 + (me.z - b.z) ^ 2); if born then table.insert(first, now - born); born = nil end end
			if mode == "run" then table.insert(long, now - runAt); if b.mode == "halt" then away += 1 end; if os.getenv or LOGIT then print(string.format("%s after %.1f s, started %.0f studs apart, me at speed %.1f", b.mode, now - runAt, D0, me.speed)) end end
			mode = b.mode
		end
		if b.mode == "catch" then
			if now - b.since > 8.3 and b.who == 1 then wake(); born = now; b.who = 0 end
		else
			local sees = Place.clear(me.x, me.z, b.x, b.z)
			local d = math.sqrt((me.x - b.x) ^ 2 + (me.z - b.z) ^ 2)
			local scared = (b.mode == "run" and (sees or d < 60)) or (b.mode == "notice" and sees)
			if scared then react = react or now + 0.45 else react = nil end
			local speed = WALK
			if scared and now > react then
				speed = (sees or d < 45 or b.mode == "notice") and RUN or WALK
				local ahead = false
				if way and way[step] then ahead = ((way[step][1] - me.x) * (b.x - me.x) + (way[step][2] - me.z) * (b.z - me.z)) / math.max(1, d) / math.max(1, math.sqrt((way[step][1] - me.x) ^ 2 + (way[step][2] - me.z) ^ 2)) > 0.35 end
				if not way or fresh ~= chases or (ahead and now > replan) then
					fresh = chases
					replan = now + 0.8
					local best, pick = -1e9, nil
					for _ = 1, 14 do
						local q = Place.spots[R:NextInteger(1, #Place.spots)]
						local md = math.sqrt((q[1] - me.x) ^ 2 + (q[2] - me.z) ^ 2)
						if md > 25 and md < 110 then
							local w, len = Place.way(me.x, me.z, q[1], q[2])
							if w then
								local toHim = (w[1][1] - me.x) * (b.x - me.x) + (w[1][2] - me.z) * (b.z - me.z)
								local away_ = -toHim / math.max(1, d) / math.max(1, math.sqrt((w[1][1] - me.x) ^ 2 + (w[1][2] - me.z) ^ 2))
								local score = away_ * 60 + (Place.clear(q[1], q[2], b.x, b.z) and -25 or 0) + #w * 4 + R:NextNumber(0, 15)
								local px, pz = me.x, me.z
								for k = 1, math.min(3, #w) do
									for q_ = 1, 4 do
										local ax, az = px + (w[k][1] - px) * q_ / 4, pz + (w[k][2] - pz) * q_ / 4
										if math.sqrt((ax - b.x) ^ 2 + (az - b.z) ^ 2) < d * 0.75 then score -= 25 end
									end
									px, pz = w[k][1], w[k][2]
								end
								if score > best then best, pick = score, w end
							end
						end
					end
					if pick then way, step = pick, 1 end
				end
			elseif not way then
				local q = Place.spots[R:NextInteger(1, #Place.spots)]
				way, step = Place.way(me.x, me.z, q[1], q[2]), 1
			end
			me.speed = 0
			if way then
				local p = way[step]
				local dx, dz = p[1] - me.x, p[2] - me.z
				local l = math.sqrt(dx * dx + dz * dz)
				if l < 1 then step += 1; if step > #way then way = nil end
				else me.x += dx / l * speed * dt; me.z += dz / l * speed * dt; me.speed = speed end
			end
			-- your screen sees him about 0.15 s late, so count the touch from where he was
			if b.mode == "run" and (me.x - b.x) ^ 2 + (me.z - b.z) ^ 2 < Brain.TOUCH ^ 2 then local fx, fz, fy = Place.face(me.x, me.z, b.x, b.z, b.yaw); b:catch(1, fx, fz, fy, now); caught += 1; assert(Place.clear(me.x, me.z, fx, fz), "he stands behind a wall") end
		end
		if b.mode == "notice" then stare += dt end
	end
	minutes += 5
end
table.sort(first); table.sort(long)
print(string.format("%d minutes played: %d chases, %d caught, %d got away (%.0f%%). chase usually %.0f s, longest %.0f s. first chase of a life after %.0f s usually (%.0f to %.0f). stares %.1f s before running", minutes, chases, caught, away, away / math.max(1, chases) * 100, long[#long // 2 + 1], long[#long], first[#first // 2 + 1], first[1], first[#first], stare / math.max(1, chases)))
