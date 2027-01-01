-- lune run tests/ground.luau : does every floor say what it is, so your steps sound like it?
local load = require("./load")
local Ground, Pools, Street, Place, Rooms = load("shared/Ground"), load("shared/Pools"), load("shared/Street"), load("shared/Place"), load("shared/Rooms")
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
-- the whole map, every 6 studs
local seen, wrong = {}, 0
for x = 3, 1437, 6 do
	for z = 3, 1437, 6 do
		local k, deep = Ground.at(x, z), Pools.floor(x, z)
		seen[k] = (seen[k] or 0) + 1
		local water = k == "ankle" or k == "waist"
		if water ~= (deep ~= nil and deep < -0.5) then wrong += 1 if wrong < 4 then print("at", x, z, k, deep) end end
	end
end
local s = "" for k, n in seen do s ..= string.format(" %s %.1f%%", k, n / 57600 * 100) end
check(wrong == 0, "water sounds like water, and nothing else does (%d wrong):%s", wrong, s)
for _, k in { "carpet", "grass", "asphalt", "concrete", "tile", "ankle", "waist" } do check((seen[k] or 0) > 10, "there is %s somewhere", k) end
print(bad == 0 and "all right" or bad .. " WRONG")
