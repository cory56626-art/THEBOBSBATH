-- plays one life and writes down what the camera saw at chosen moments
local process, serde, fs = require("@lune/process"), require("@lune/serde"), require("@lune/fs")
local V = require("@lune/roblox").Vector3
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
math.randomseed(tonumber(process.args[1]))
local Him = e:require(e.client.Him, "client")
local Place = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local way, step, shots, t = nil, 1, {}, 0
local want = { notice = { 0.3, 1.4, 2.6 }, run = { 0.4, 0.8, 1.2, 1.6, 2.0 }, catch = { 0.05, 0.12, 0.3, 0.9, 1.8, 2.4, 3.0, 3.4, 4.08, 4.2, 4.5, 6.2 }, walk = { 3, 6, 9, 12 } }
local taken, done = {}, false
local function comps(c) return { c:GetComponents() } end
local function shoot(name)
	local bones = {}
	for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do
		if b:IsA("Bone") then bones[b.Name] = comps(e.GET.Attachment.WorldCFrame(b)) end
	end
	local body = {}
	local c = e.player.Character
	if c then for _, p in e.unwrap(c):GetChildren() do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then table.insert(body, { comps(p.CFrame), { p.Size.X, p.Size.Y, p.Size.Z } }) end end end
	table.insert(shots, { name = name, cam = comps(e.camera.CFrame), fov = e.camera.FieldOfView, bones = bones, body = body })
end
for i = 1, 60 * 200 do
	local dt = 1 / 60
	t += dt
	local c = e.player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local n = Him.now
	if root then
		local p = root.Position
		if not way or step > #way then local q = Place.spots[math.random(#Place.spots)] way, step = Place.way(p.X, p.Z, q[1], q[2]), 1 end
		local g = way and way[step]
		local dir = V.new(0, 0, 0)
		if g then dir = V.new(g[1] - p.X, 0, g[2] - p.Z) if dir.Magnitude < 1 then step += 1 else dir = dir.Unit end end
		local h = Him.root.Position
		local sees = Place.clear(p.X, p.Z, h.X, h.Z)
		if n.mode == "notice" or n.mode == "run" or (sees and n.mode ~= "stand") then
			dir = V.new(0, 0, 0)
			e.me.yaw = math.atan2(-(h.X - p.X), -(h.Z - p.Z))
			e.me.pitch = 0.06
		elseif dir.Magnitude > 0.1 then e.me.yaw = math.atan2(-dir.X, -dir.Z) end
		e.me.move = dir
	end
	e:frame(dt)
	n = Him.now
	local cam = e.camera.CFrame.Position
	local see = Place.clear(cam.X, cam.Z, Him.root.Position.X, Him.root.Position.Z)
	local mode, age = n.mode, Him.time - n.since
	if Him.mine then mode, age = "catch", Him.time - Him.mine.since end
	if want[mode] and (see or mode == "catch") and not done then
		for _, a in want[mode] do
			local k = mode .. a
			if not taken[k] and age >= a and age < a + 0.05 then taken[k] = true shoot(k) end
		end
	end
	if mode == "catch" and age > 6.5 then break end
end
fs.writeFile(process.args[2], serde.encode("json", shots))
print(#shots, "moments", t)
