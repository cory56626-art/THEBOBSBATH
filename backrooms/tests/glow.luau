-- lune run tests/glow.luau : in the dark, round a corner: with your flashlight on he sees its light on a wall and comes, with it off he doesn't know
local load = require("./load")
local Place, Brain, Ways, Power, Rooms = load("shared/Place"), load("server/Brain"), load("server/Ways"), load("shared/Power"), load("shared/Rooms")
math.randomseed(5)
local R = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }
for k = 1, Power.count do Power.set(k, false, 0) end
local came, tries = { [true] = 0, [false] = 0 }, 0
while tries < 150 do
	local me = load.dry(function() return math.random(20, Place.squares - 21) end, 20)
	local list = Place.around(me[1], me[2], 24, 60)
	local s = list[math.random(1, math.max(1, #list))]
	if not s or Place.wet(s[1], s[2]) or Place.clear(s[1], s[2], me[1], me[2]) or Power.level(me[1], me[2]) > 0.08 then continue end
	tries += 1
	for _, on in { true, false } do
		local b = Brain.new(s[1], s[2], Brain.toward(me[1] - s[1], me[2] - s[2]), 100, R)
		b.mode, b.wait = "rest", 200
		for i = 1, 30 * 4 do
			b:update(100 + i / 30, { { id = 1, x = me[1], z = me[2], speed = 0, vx = 0, vz = 0, lit = 0, torch = on } })
			if b.mode == "prowl" or b.mode == "run" then came[on] += 1 break end
		end
	end
end
print(string.format("%d times round a corner, 24 to 60 studs off, 4 seconds: with the light on he comes %d times, with it off %d", tries, came[true], came[false]))
assert(came[true] > 40 and came[false] == 0, "the flashlight makes no difference")
