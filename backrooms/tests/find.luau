-- lune run tests/find.luau : somebody strolls round the whole place and never looks out for him.  How long until he has seen them?
local load = require("./load")
local Place, Brain = load("shared/Place"), load("server/Brain")
local times, never = {}, 0
for seed = 1, 60 do
	math.randomseed(seed)
	local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
	local s = Place.spots[math.random(#Place.spots)]
	local him, got = Brain.new(s[1], s[2], 0, 100, R), nil
	for i = 1, 30 * 180 do
		local now = 100 + i / 30
		local w = now * 0.12 + seed
		local px, pz = Place.push(84 + math.cos(w) * 60, 72 + math.sin(w) * 50, 1)
		him:update(now, { { id = 1, x = px, z = pz, speed = 7, vx = 0, vz = 0 } })
		if him.mode == "run" then got = i / 30 break end
	end
	if got then table.insert(times, got) else never += 1 end
end
table.sort(times)
local late = 0 for _, t in times do if t > 60 then late += 1 end end
print(string.format("he sees somebody who doesn't hide after %.0f s usually, 9 in 10 within %.0f s, %.0f s at most; %d of 60 took more than a minute, %d never in 3 minutes", times[#times // 2 + 1], times[math.floor(#times * 0.9)], times[#times], late, never))
