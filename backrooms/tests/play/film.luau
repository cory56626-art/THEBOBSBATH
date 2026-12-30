-- plays one life and writes down what the camera saw at chosen moments.  film.luau SEED OUT.json [FPS [other]]: with FPS, the whole end, that many pictures a second; other: somebody else's, seen from close by
local process, serde, fs = require("@lune/process"), require("@lune/serde"), require("@lune/fs")
local V = require("@lune/roblox").Vector3
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
math.randomseed(tonumber(process.args[1]))
local Him = e:require(e.client.Him, "client")
local Place = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local way, step, shots, t = nil, 1, {}, 0
local want = { prowl = { 0.3, 1.4, 2.6 }, run = { 0.4, 0.8, 1.2, 1.6, 2.0 }, catch = { 0.05, 0.12, 0.3, 0.9, 1.8, 2.4, 3.0, 3.4, 4.08, 4.2, 4.5, 6.2 }, walk = { 3, 6, 9, 12 } }
local taken, done = {}, false
local FPS = tonumber(process.args[3])
local OTHER = process.args[4] == "other"
local CF = require("@lune/roblox").CFrame
local spot
local function comps(c) return { c:GetComponents() } end
local function shoot(name)
	local bones = {}
	for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do
		if b:IsA("Bone") then bones[b.Name] = comps(e.GET.Attachment.WorldCFrame(b)) end
	end
	local body = {}
	local c = e.unwrap(e.workspace):FindFirstChild("Body")
	if c then for _, p in e.unwrap(c):GetChildren() do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then table.insert(body, { comps(p.CFrame), { p.Size.X, p.Size.Y, p.Size.Z } }) end end end
	table.insert(shots, { name = name, cam = comps(e.camera.CFrame), fov = e.camera.FieldOfView, dark = e.dark and e.dark() or 0, bones = bones, body = body })
end
for i = 1, 60 * 200 do
	local dt = 1 / 60
	t += dt
	local c = e.player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local n = Him.now
	if root then
		local p = root.Position
		if not way or step > #way then local list = Place.around(p.X, p.Z, 20, 120) local q = list[math.random(#list)] way, step = Place.way(p.X, p.Z, q[1], q[2]), 1 end
		local g = way and way[step]
		local dir = V.new(0, 0, 0)
		if g then dir = V.new(g[1] - p.X, 0, g[2] - p.Z) if dir.Magnitude < 1 then step += 1 else dir = dir.Unit end end
		local h = Him.root.Position
		local sees = Place.clear(p.X, p.Z, h.X, h.Z)
		if n.mode == "run" or (sees and n.mode ~= "stand") then
			dir = V.new(0, 0, 0)
			e.me.yaw = math.atan2(-(h.X - p.X), -(h.Z - p.Z))
			e.me.pitch = 0.06
		elseif dir.Magnitude > 0.1 then e.me.yaw = math.atan2(-dir.X, -dir.Z) end
		e.me.move = dir
	end
	if OTHER then
		if i == 300 then e:join2("Friend") end
		local mate = e.mate and e.mate.Character
		local r = mate and mate:FindFirstChild("HumanoidRootPart")
		local h = Him.root.Position
		if r and not r.Anchored and i % 6 == 0 and n.mode ~= "catch" then local x, z = Place.push(h.X + 12, h.Z, 1) r.CFrame = CF.new(x, 3, z) end
		if n.mode == "catch" and not spot then
			-- somewhere to the side, with a clear look at it
			for a = 0, 330, 15 do
				local x, z = n.x + math.cos(math.rad(a)) * 15, n.z + math.sin(math.rad(a)) * 15
				if Place.clear(x, z, n.x, n.z, 0.8) and x > 2 and z > 2 then spot = { x, z } if a % 90 ~= 0 then break end end
			end
		end
		if root and not spot then
			-- out of his way until then
			local best, at = -1, nil
			for _, s in Place.around(h.X, h.Z, 40, 110) do local d = (s[1] - h.X) ^ 2 + (s[2] - h.Z) ^ 2 if d > best and not Place.clear(s[1], s[2], h.X, h.Z) then best, at = d, s end end
			if i % 20 == 0 and at then root.CFrame = CF.new(at[1], 3, at[2]) end
			e.me.move = V.new(0, 0, 0)
		end
		if root and spot then
			root.CFrame = CF.new(spot[1], 3, spot[2])
			e.me.move = V.new(0, 0, 0)
			e.me.yaw = math.atan2(-(h.X - spot[1]), -(h.Z - spot[2]))
			e.me.pitch = 0.02
		end
	end
	e:frame(dt)
	n = Him.now
	local cam = e.camera.CFrame.Position
	local see = Place.clear(cam.X, cam.Z, Him.root.Position.X, Him.root.Position.Z)
	local mode, age = n.mode, Him.time - n.since
	if Him.mine then mode, age = "catch", Him.time - Him.mine.since end
	if FPS then
		if mode == "catch" then
			local k = math.floor(age * FPS)
			if not taken[k] then taken[k] = true shoot(string.format("k%05.2f", k / FPS)) end
			if Him.plan and Him.plan.stomp and age > Him.plan.stomp + 0.1 then print(string.format("floor 2.00, runs off %.2f, gone %.2f, again %.2f, stomp %.2f, done %.2f, score %.1f", 3.62, Him.plan.gone, Him.plan.again, Him.plan.stomp, Him.plan.done, Him.plan.score)) break end
		end
	else
		if want[mode] and (see or mode == "catch") and not done then
			for _, a in want[mode] do
				local k = mode .. a
				if not taken[k] and age >= a and age < a + 0.05 then taken[k] = true shoot(k) end
			end
		end
		if mode == "catch" and age > 6.5 then break end
	end
end
fs.writeFile(process.args[2], serde.encode("json", shots))
print(#shots, "moments", t)
