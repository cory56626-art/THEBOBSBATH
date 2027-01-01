-- cloud.py run tests/real.luau VERSION : every piece of the game, used one by one on Roblox's own machines (its scripts are off here)
local RS, SSS, SP = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("StarterPlayer")
local out = {}
local function say(...) table.insert(out, string.format(...)) print(string.format(...)) end
local t0 = os.clock()
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
say("putting the rooms up took %.0f ms", (os.clock() - t0) * 1000)
local C = SP.StarterPlayerScripts.Client
local Lamps = require(C.Lamps)
local Halls = require(C.Halls)
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)
local function count(what: string): number local n = 0 for _, d in rooms:GetDescendants() do if d:IsA(what) then n += 1 end end return n end
t0 = os.clock()
Halls.step(1, 60, 60, 0, 0, true)
say("all the walls round you at once: %.0f ms, blocks %d, walls %d, parts %d, textures %d", (os.clock() - t0) * 1000, Halls.up, Halls.parts, count("BasePart"), count("Texture"))
do
	-- somebody sprints right across the place
	local Place = require(RS.Shared.Place)
	local way = Place.way(60, 60, 330, 300) or {}
	local x, z, step, now, all, worst, frames, most, late = 60, 60, 1, 1, 0, 0, 0, 0, 0
	while way[step] do
		local dx, dz = way[step][1] - x, way[step][2] - z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.5 then step += 1 continue end
		x += dx / d * math.min(d, 23 / 60) z += dz / d * math.min(d, 23 / 60) now += 1 / 60
		local c = os.clock()
		Halls.step(now, x, z, dx / d * 23, dz / d * 23)
		c = os.clock() - c
		all += c worst = math.max(worst, c) frames += 1 if c > 0.004 then late += 1 end most = math.max(most, Halls.parts)
	end
	say("sprinting %.0f studs: walls going up cost %.2f ms a frame, %.1f ms at most, over 4 ms in %d of %d frames; %d walls at most", frames * 23 / 60, all / frames * 1000, worst * 1000, late, frames, most)
	Halls.step(now + 1, 60, 60, 0, 0, true)
end
local Clip = require(RS.Shared.Clip)
local Beat = require(RS.Shared.Beat)
local Place = require(RS.Shared.Place)
local a = os.clock()
for _, n in { "run", "prowl", "walk", "rest", "stand", "halt", "kill" } do Clip.load(n) end
say("clips unpacked in %.0f ms", (os.clock() - a) * 1000)
a = os.clock()
local worst = 0
for i = 1, 60 do
	local p
	repeat p = Place.spot(math.random(0, Place.squares - 1), math.random(0, Place.squares - 1)) until not Place.wet(p[1], p[2])
	local near = Place.around(p[1], p[2], 20, 130)
	local q = near[math.random(#near)]
	local b = os.clock()
	Place.way(p[1], p[2], q[1], q[2])
	worst = math.max(worst, os.clock() - b)
end
say("finding a way: %.1f ms usually, %.1f ms at worst", (os.clock() - a) / 60 * 1000, worst * 1000)
-- his brain on this machine: somebody walks and runs about for two minutes, he looks for them, and he turns up elsewhere when they are far off
a = os.clock()
local Brain, Roam, Ways = require(SSS.Server.Brain), require(SSS.Server.Roam), require(SSS.Server.Ways)
say("the map in his head took %.0f ms to open", (os.clock() - a) * 1000)
do
	local r = Random.new(3)
	local me = { id = 1, x = 700, z = 700, vx = 0, vz = 0, speed = 0 }
	local s = Place.around(700, 700, 40, 80)[5]
	local him, roam = Brain.new(s[1], s[2], 0, 100, r), Roam.new(r)
	a = os.clock()
	repeat until Ways.warm(him.x, him.z, 0.1)
	say("learning the rooms round him: %.0f ms", (os.clock() - a) * 1000)
	local cost, most, over, modes, way, step = 0, 0, 0, {}, nil, 1
	local n = 60 * 120
	for i = 1, n do
		local now = 100 + i / 60
		if not way or step > #way then
			local list = Place.around(me.x, me.z, 40, 130)
			local q = list[r:NextInteger(1, #list)]
			way, step = Place.way(me.x, me.z, q[1], q[2]) or {}, 1
		end
		local g = way[step]
		me.speed = him.mode == "run" and 23 or 12
		if g then
			local dx, dz = g[1] - me.x, g[2] - me.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 0.6 then step += 1 else me.vx, me.vz = dx / d * me.speed, dz / d * me.speed me.x += me.vx / 60 me.z += me.vz / 60 end
		end
		local c = os.clock()
		him:update(now, him.mode == "catch" and {} or { me })
		Ways.study(0.002) roam:step(him, now, { me }, 0.0015)
		c = os.clock() - c
		cost += c most = math.max(most, c) modes[him.mode] = (modes[him.mode] or 0) + 1
		if c > 0.005 then over += 1 end
		if i % 120 == 0 then task.wait() end
	end
	local list = {} for k, v in modes do table.insert(list, k .. " " .. v // 60) end
	say("thinking: %.3f ms a frame, %.1f ms at most, over 5 ms in %d of %d (2 minutes: %s)", cost / n * 1000, most * 1000, over, n, table.concat(list, ", "))
end
-- his body, moved by the very code that runs on your iPad
local Him = require(C.Him)
local body = RS.Bodies.Remainder:Clone()
Him.load(body)
local root = body:FindFirstChild("RootPart", true)
Him.now = { mode = "run", since = 100, who = 0, turn = 0, x = 60, z = 60, yaw = 0.7, count = 1 }
a = os.clock()
for i = 1, 240 do Him.step(100.1 + i / 60, 1 / 60, Vector3.new(80, 4, 20)) end
say("moving him costs %.2f ms a frame", (os.clock() - a) / 240 * 1000)
task.wait(0.2)
local low, high = 99, -99
for _, b in body:GetDescendants() do
	if b:IsA("Bone") and b.Name ~= "Root" then local y = b.TransformedWorldCFrame.Position.Y low, high = math.min(low, y), math.max(high, y) end
end
say("while running his joints are between %.2f and %.2f studs high; body at %.0f, %.0f", low, high, root.Position.X, root.Position.Z)
for _, p in body:GetDescendants() do
	if p:IsA("MeshPart") and (not p.HasSkinnedMesh or (p.Size - p.MeshSize).Magnitude > 0.01) then say("BAD PART %s", p.Name) end
end
-- sounds: every one of them really loads, with the right length
local Ears = require(C.Ears)
local all = Ears.load(root)
local CP = game:GetService("ContentProvider")
local bad = {}
local need = { walls:FindFirstChildWhichIsA("BasePart", true), rooms:FindFirstChild("Carpet", true), rooms:FindFirstChild("Ceiling", true), body }
for _, s in all do table.insert(need, s) end
pcall(function() CP:PreloadAsync(need, function(id, status) if status ~= Enum.AssetFetchStatus.Success then table.insert(bad, id .. " " .. status.Name) end end) end)
task.wait(1)
for _, s in all do say("sound %-7s loaded %s, %.3f s", s.Name, tostring(s.IsLoaded), s.TimeLength) end
say("anything that didn't load: %s", #bad == 0 and "nothing" or table.concat(bad, ", "))
for i = 1, 30 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 15 and "run" or "halt", i / 60) end
for i = 1, 30 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 15 and "prowl" or "run", i % 15 / 60, 0.4) end
for i = 1, 60 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, "kill", i / 60) end
Ears.taken() Ears.stop() Ears.start()
-- your own steps on every floor, your heart, the flashlight and its click: all of them load, and none of it costs much
local Feet, Torch = require(C.Feet), require(C.Torch)
local own, lost = Feet.load(), {}
for _, s in Torch.load(nil, function() end, function() return true end, function() end) do table.insert(own, s) end
pcall(function() CP:PreloadAsync(own, function(id, status) if status ~= Enum.AssetFetchStatus.Success then table.insert(lost, id .. " " .. status.Name) end end) end)
say("your own sounds: %d, not loaded: %s", #own, #lost == 0 and "none" or table.concat(lost, ", "))
local shoes = Feet.new(walls:FindFirstChildWhichIsA("BasePart", true), 0)
a = os.clock()
for i = 1, 240 do
	local at = ({ { 60, 60 }, { 760, 505 }, { 215, 160 }, { 660, 700 } })[i // 60 % 4 + 1]
	if i % 20 == 0 then Feet.down(shoes, i % 40 == 0 and 1 or -1, i > 120, at[1], at[2]) end
	Feet.tick(1 / 60) Feet.step(shoes) Feet.heart(i / 240)
end
say("your steps and your heart cost %.2f ms a frame", (os.clock() - a) / 240 * 1000)
Feet.drop(shoes)
Torch.set(true)
for i = 1, 30 do local eye = CFrame.new(60, 4, 60) Torch.step(i / 60, 1 / 60, eye, Torch.arm(eye, Vector3.zero), 0, nil, false, 0) end
local lamp = workspace:FindFirstChild("Torch")
say("flashlight: %s", lamp and string.format("%.2f x %.2f x %.2f, light %s", lamp.Size.X, lamp.Size.Y, lamp.Size.Z, tostring(lamp:FindFirstChildWhichIsA("SpotLight", true) ~= nil)) or "NOT THERE")
Torch.step(1, 1 / 60, CFrame.new(60, 4, 60), nil, 0, nil, false, 0)
local Eyes = require(C.Eyes)
local cam = Instance.new("Camera")
cam.Parent = workspace
local gait = require(RS.Shared.Gait).new()
Eyes.before(cam) Eyes.after(cam, 1 / 60, 5, 17, gait, "run", 1.5, 60, 60, nil, 0, 1) Eyes.after(cam, 1 / 60, 5, 17, gait, "prowl", 1.5, 60, 60, 0.3, 0, 1)
-- both ends, from the touch until nothing moves any more, with a real avatar
local Kill, Tall = require(RS.Shared.Kill), require(RS.Shared.Tall)
local Remains, Ends, Limp = require(C.Remains), require(C.Ends), require(C.Limp)
local endings, gone_ = Ends.load(), {}
pcall(function() CP:PreloadAsync(endings, function(id, status) if status ~= Enum.AssetFetchStatus.Success then table.insert(gone_, id .. " " .. status.Name) end end) end)
task.wait(1)
local short = {}
for _, s in endings do if s:IsA("Sound") and (not s.IsLoaded or s.TimeLength < s.PlaybackRegion.Max - 0.1) then table.insert(short, s.SoundId .. " " .. s.TimeLength) end end
say("the sounds of the ends: %d, not loaded: %s, too short: %s", #endings - 1, #gone_ == 0 and "none" or table.concat(gone_, ", "), #short == 0 and "none" or table.concat(short, ", "))
for _, how in { "rip", "snap" } do
	local ok, body2 = pcall(function() return game:GetService("Players"):CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6) end)
	if not ok then say("nobody to try it on: %s", tostring(body2)) continue end
	body2:PivotTo(CFrame.new(60, 3, 60))
	body2.Parent = workspace
	local plan: any, over
	if how == "rip" then
		local px, pz, yaw = Place.face(60, 60, 60, 54, 0)
		plan, over = Kill.plan(px, pz, yaw), Kill.OFF
		Him.take({ since = 200, x = px, z = pz, yaw = yaw })
	else
		local x, z, yaw = Tall.spot(60, 60, 60, 54)
		plan, over = { px = 60, pz = 60, x = x, z = z, yaw = yaw }, Tall.OFF
	end
	local one = Remains.begin(body2, how, plan, true)
	local lowest, highest, cost2, most2, frames, name = 99, -99, 0, 0, 0, ""
	for i = 0, 9 * 60 do
		local u = i / 60
		if how == "rip" then Him.step(200 + Him.LATE + u, 1 / 60, nil) end
		if i % 40 == 0 then task.wait() end
		local c = os.clock()
		Remains.step(one, u, Vector3.new(60, 4, 66))
		c = os.clock() - c
		cost2 += c frames += 1 most2 = math.max(most2, c)
		if how == "rip" and u < over then Eyes.held(cam, Him.plan, cam.CFrame, u, 5, Him.head) end
		if cam.CFrame.Position ~= cam.CFrame.Position then say("THE CAMERA IS NOWHERE at %.2f", u) break end
		for _, p in one.limp.copy:GetChildren() do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then highest = math.max(highest, p.Position.Y) if p.Position.Y < lowest then lowest, name = p.Position.Y, string.format("%s at %.2f s", p.Name, u) end end end
	end
	local t_, h_ = one.limp.copy.Torso, one.limp.copy.Head
	say("the %s: %d joints, %d loose parts, parts between %.2f (%s) and %.2f studs high; afterwards the chest is %.2f high and the head %.2f, %.1f apart, face %s; blood: %d squares; %.2f ms a frame, %.1f at most", how, #one.limp.joints, #one.limp.extras, lowest, name, highest, t_.Position.Y, h_.Position.Y, (t_.Position - h_.Position).Magnitude,
		h_.CFrame.LookVector:Dot(t_.CFrame.LookVector) < -0.5 and "backwards" or "forwards", one.blood and #one.blood.model:GetChildren() or 0, cost2 / frames * 1000, most2 * 1000)
	Remains.drop(one)
	if how == "rip" then Him.release() end
	body2:Destroy()
	if workspace:FindFirstChild("Blood") then say("BLOOD IS LEFT OVER") end
end
local eye = Vector3.new(60, 4, 60)
Lamps.step(1, 1 / 60, eye, true)
a = os.clock()
for i = 1, 120 do Lamps.step(1 + i / 60, 1 / 60, eye + Vector3.new(i / 20, 0, 0)) end
say("lamps cost %.2f ms a frame", (os.clock() - a) / 120 * 1000)
local on = 0
for _, d in walls:GetDescendants() do if d:IsA("SurfaceLight") and d.Enabled then on += 1 end end
say("lamps lit near you: %d", on)
body:Destroy()
return table.concat(out, "\n")
