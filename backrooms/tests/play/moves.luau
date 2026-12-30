-- writes down every part of him, every frame, for tests/play/moves.py to check and to draw from any side.  moves.luau PLAN SECONDS SEED OUT.json
local process, serde, fs = require("@lune/process"), require("@lune/serde"), require("@lune/fs")
local V = require("@lune/roblox").Vector3
local e = require("./world")(process.env.PLACE or "game.rbxl")
local plan, seconds = process.args[1], tonumber(process.args[2])
math.randomseed(tonumber(process.args[3]))
local Him = e:require(e.client.Him, "client")
local Place = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local names, bones, out = {}, {}, {}
for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do if b:IsA("Bone") then table.insert(names, b.Name) table.insert(bones, b) end end
local way, step
local function r(x) return math.floor(x * 10000 + 0.5) / 10000 end
for i = 1, math.floor(seconds * 60) do
	local c = e.player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	if root then
		local p, h, n = root.Position, Him.root.Position, Him.now
		if not way or step > #way then local list = Place.around(p.X, p.Z, 20, 120) local q = list[math.random(#list)] way, step = Place.way(p.X, p.Z, q[1], q[2]), 1 end
		local g = way and way[step]
		local dir = V.new(0, 0, 0)
		if g then dir = V.new(g[1] - p.X, 0, g[2] - p.Z) if dir.Magnitude < 1 then step += 1 else dir = dir.Unit end end
		if plan == "stand" and n.mode == "run" then dir = V.new(0, 0, 0) end
		if dir.Magnitude > 0.1 then e.me.yaw = math.atan2(-dir.X, -dir.Z) else e.me.yaw = math.atan2(-(h.X - p.X), -(h.Z - p.Z)) end
		if plan == "run" and (n.mode == "run") ~= (e.shift == true) then e.shift = n.mode == "run" e:key("LeftShift", e.shift) end
		e.me.move = dir
	end
	e:frame(1 / 60)
	local row = {}
	for k, b in bones do for j, x in { e.GET.Attachment.WorldCFrame(b):GetComponents() } do table.insert(row, r(x)) end end
	local at, cam = Him.root, { e.camera.CFrame:GetComponents() }
	local _, yaw = at:ToOrientation()
	table.insert(out, { mode = Him.now.mode, plays = Him.playing, age = r(Him.time - Him.now.since), count = Him.now.count, x = r(at.X), z = r(at.Z), yaw = r(yaw), bones = row, cam = cam })
end
fs.writeFile(process.args[4], serde.encode("json", { names = names, frames = out }))
