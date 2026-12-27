-- lune run tests/clips.luau FILE : unpacks every clip and writes where the bones end up, so tests/clips.py can compare it with the approved movement
local fs, net = require("@lune/fs"), require("@lune/serde")
local load = require("./load")
local Clip = load("shared/Clip")
local bones = net.decode("json", fs.readFile("assets/bones.json")).bones
local function cf(t) return CFrame.new(table.unpack(t)) end
local CFrame = require("@lune/roblox").CFrame
cf = function(t) return CFrame.new(table.unpack(t)) end
local out = {}
local t0 = os.clock()
for _, name in { "run", "prowl", "walk", "rest", "stand", "halt", "kill", "drag" } do
	local c = Clip.load(name)
	local rows = {}
	for i = 1, c.count, 7 do
		local pose = {}
		Clip.pose(name, (i - 1) / c.hz, pose)
		local at = { Root = cf(bones.Root.world) }
		local row = {}
		for k, b in Clip.bones do
			at[b] = at[bones[b].parent] * cf(bones[b].cf) * pose[k]
			row[k] = { at[b]:GetComponents() }
		end
		table.insert(rows, row)
	end
	out[name] = rows
end
print(string.format("unpacked and posed in %.2f s", os.clock() - t0))
fs.writeFile(require("@lune/process").args[1], net.encode("json", out))
