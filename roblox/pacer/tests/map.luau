-- Prints the level as text: # wall, . floor, , dark floor, : hallway floor, O pillar, L closet.
--   luau tests/map.luau
local C = require("../src/ReplicatedStorage/PacerConfig")
local Level = require("../src/ReplicatedStorage/Level")
local t0 = os.clock()
local d = Level.generate(C.SEED, C)
print(("gen %.0f ms"):format((os.clock() - t0) * 1000))
local counts = {}
for _, t in d.tiles do counts[t] = (counts[t] or 0) + 1 end
local zc = {}
for _, r in d.rooms do zc[r.kind] = (zc[r.kind] or 0) + 1 end
print("tiles", counts[0], counts[1], counts[2], counts[3], counts[4], counts[5])
for k, v in zc do print("zone", k, v) end
print("cabinets", #d.cabinets, "lights", #d.lights, "doors", #d.doors, "spawns", #d.spawns, "puddles", #d.puddles)
local chars = { [0] = "#", [1] = ".", [2] = "O", [3] = "=", [4] = "L", [5] = "x" }
local doorAt = {}
for _, dr in d.doors do doorAt[dr.z * d.W + dr.x + 1] = true end
for z = 0, d.H - 1 do
	local row = {}
	for x = 0, d.W - 1 do
		local i = z * d.W + x + 1
		local c = chars[d.tiles[i]]
		if doorAt[i] then c = "D" end
		local rm = d.rooms[math.min(10, z // 7) * 11 + math.min(10, x // 7) + 1]
		if c == "." and rm.dark then c = "," elseif c == "." and d.zone[i] == 3 then c = ":" end
		table.insert(row, c)
	end
	print(table.concat(row))
end
