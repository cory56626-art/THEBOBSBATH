-- lune run tests/stance.luau OUT.json : people standing, on their knees, creeping and leaning, as boxes to draw; and nothing of them goes through the floor or too high for a hole
local load, serde, fs, process = require("./load"), require("@lune/serde"), require("@lune/fs"), require("@lune/process")
local Gait = load("shared/Gait")
local V = require("@lune/roblox").Vector3
local SIZE = { Torso = { 2, 2, 1 }, Head = { 1.2, 1.2, 1.2 }, ["Left Arm"] = { 1, 2, 1 }, ["Right Arm"] = { 1, 2, 1 }, ["Left Leg"] = { 1, 2, 1 }, ["Right Leg"] = { 1, 2, 1 } }
local out, bad = {}, 0
local function look(name, g, hole)
	local pose, lowest, highest, boxes = Gait.pose(g), 9, -9, {}
	for part, at in pose do
		local s, c = SIZE[part], {}
		for i = 0, 7 do
			local p = at * V.new((i % 2 - 0.5) * s[1], (i // 2 % 2 - 0.5) * s[2], (i // 4 - 0.5) * s[3])
			table.insert(c, { p.X, p.Y + 3, p.Z })
			lowest, highest = math.min(lowest, p.Y + 3), math.max(highest, p.Y + 3)
		end
		boxes[part] = c
	end
	table.insert(out, { name = name, boxes = boxes })
	if lowest < -0.25 or hole and highest > 3.95 then bad += 1 end
	return lowest, highest
end
local function person(speed, low, lean, phase, light)
	local g = Gait.new()
	g.low, g.lean, g.light = low, lean, light or 0
	for _ = 1, 90 do Gait.step(g, 1 / 60, speed, 0, 0) end
	if phase then g.phase = phase end
	return g
end
print("standing", look("standing", person(0, 0, 0)))
print("on your knees", look("knees", person(0, 1, 0), true))
print("with the light", look("light", person(0, 1, 0, nil, 1), true))
for i = 0, 7 do print("creeping", i / 8, look("creep " .. i, person(6.2, 1, 0, i / 8), true)) end
print("half way down", look("half", person(0, 0.5, 0)))
print("leaning", look("lean", person(0, 0, 1)))
print("leaning on your knees", look("low lean", person(0, 1, -1), true))
if process.args[1] then fs.writeFile(process.args[1], serde.encode("json", out)) end
print("wrong", bad)
if bad > 0 then process.exit(1) end
