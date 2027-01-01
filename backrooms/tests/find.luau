-- lune run tests/find.luau : somebody walks through the place and never looks out for him.  How long until he has seen them?
local load = require("./load")
local Place, Brain, Roam = load("shared/Place"), load("server/Brain"), load("server/Roam")
local times, never, moves = {}, 0, 0
local env = require("@lune/process").env
local FAR = tonumber(env.FAR or "0") -- how far off he starts; 0: as far as in the game
local PART = tonumber(env.PART or "1") -- 1 to 4: a quarter of them
for seed = PART * 15 - 14, PART * 15 do
	math.randomseed(seed)
	local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
	local s = load.dry(function() return math.random(20, Place.squares - 21) end)
	local list = Place.around(s[1], s[2], FAR > 0 and FAR - 20 or 40, FAR > 0 and FAR + 20 or 80)
	local p = list[math.random(#list)]
	local him, roam, got = Brain.new(p[1], p[2], 0, 100, R), Roam.new(R), nil
	local me, way, step = { id = 1, x = s[1], z = s[2], speed = 12, vx = 0, vz = 0 }, nil, 1
	for i = 1, 30 * 180 do
		local now = 100 + i / 30
		if not way or step > #way then
			-- on through the place, not round and round in one spot
			list = Place.around(me.x, me.z, 40, 140)
			local best, pick = -9, list[1]
			for _ = 1, 4 do local q = list[math.random(#list)] local v = ((q[1] - me.x) * me.vx + (q[2] - me.z) * me.vz) / 500 + math.random() if v > best then best, pick = v, q end end
			way, step = Place.way(me.x, me.z, pick[1], pick[2]), 1
		end
		local g = way and way[step]
		if g then
			local dx, dz = g[1] - me.x, g[2] - me.z
			local l = math.sqrt(dx * dx + dz * dz)
			if l < 1 then step += 1 else load.push(me, dx / l, dz / l, i / 30) me.vx, me.vz = dx / l * 12, dz / l * 12 me.x += me.vx / 30 me.z += me.vz / 30 end
		end
		him:update(now, { me })
		assert(not Place.wet(him.x, him.z), "he is in a pool room")
		local x = him.x
		if roam:step(him, now, { me }, 0.002) then
			-- he didn't find them, and goes.  This is about how he looks, so he comes straight back
			local f = load.away(me)
			him:gone(f[1], f[2], now)
			roam:spare(1, now)
			x = him.x
		end
		if him.x ~= x then moves += 1 end
		if him.mode == "run" then got = i / 30 break end
	end
	if got then table.insert(times, got) else never += 1 end
end
table.sort(times)
local late = 0 for _, t in times do if t > 60 then late += 1 end end
print(string.format("he sees somebody who doesn't hide after %.0f s usually, 9 in 10 within %.0f s, %.0f s at most; %d of 15 took more than a minute, %d never in 3 minutes; turned up elsewhere %d times", times[#times // 2 + 1], times[math.floor(#times * 0.9)], times[#times], late, never, moves))
