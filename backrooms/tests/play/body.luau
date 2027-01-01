-- PLACE=game.rbxl lune run tests/play/body.luau [OUT.json] : your own body.  Is it there when you look down, out of the way when you don't, behind the camera whatever you do,
-- gone when he has you and back on the next tape?  OUT.json: a few moments of it, for drawing
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = require("./world")(process.env.PLACE or "game.rbxl")
math.randomseed(6)
-- he sees nobody until it is his turn
local Brain = e:require(e.game:GetService("ServerScriptService").Server.Brain, "server")
local sees = Brain.sees
Brain.sees = function() return false end
local Him, Body = e:require(e.client.Him, "client"), e:require(e.client.Body, "client")
local Place = e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local bad, shots = 0, {}
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, s * 60 do e:frame(1 / 60) end end
local function copies() local n = 0 for _, d in e.workspace:GetChildren() do if d.Name == "You" then n += 1 end end return n end
-- how much of the picture a piece fills, 0 when it is not in it at all
local function seen(part, tall)
	local cam = e.camera.CFrame
	local low, high, left, right, any = 9, -9, 9, -9, false
	for x = -3, 3, 1.5 do for y = -3, 3, 1.5 do for z = -3, 3, 1.5 do
		if math.max(math.abs(x), math.abs(y), math.abs(z)) == 3 then
			local p = cam:Inverse() * (part.CFrame * V.new(x / 6 * part.Size.X, y / 6 * part.Size.Y, z / 6 * part.Size.Z))
			if p.Z < -0.05 then
				local t = math.tan(math.rad(tall / 2))
				local u, v = p.X / -p.Z / t / 1.44, p.Y / -p.Z / t
				if math.abs(u) < 1 and math.abs(v) < 1 then any = true low, high, left, right = math.min(low, v), math.max(high, v), math.min(left, u), math.max(right, u) end
			end
		end
	end end end
	return any and (high - low) * (right - left) / 4 or 0
end
local function look(what, pitch, now)
	e.me.pitch = math.rad(pitch)
	if not now then run(0.4) end
	local out, n = {}, 0
	for _, b in Body.you.bits do
		if b.part.LocalTransparencyModifier < 1 and b.part.Transparency < 1 then local k = seen(b.part, e.camera.FieldOfView) if k > 0 then n += 1 out[b.part.Name] = k end end
	end
	local boxes = {}
	for _, b in Body.you.bits do if b.part.Transparency < 1 then table.insert(boxes, { n = b.part.Name, s = { b.part.Size.X, b.part.Size.Y, b.part.Size.Z }, c = { b.part.CFrame:GetComponents() }, on = b.part.LocalTransparencyModifier < 1 }) end end
	table.insert(shots, { what = what, cam = { e.camera.CFrame:GetComponents() }, fov = e.camera.FieldOfView, boxes = boxes })
	return n, out
end
run(1.5)
check(copies() == 1 and Body.you, "you have a body, once")
check(#Body.you.bits == 7, "%d pieces: six blocks and the middle, R6", #Body.you.bits)
local alright = true for _, p in Body.you.parts do if p.CanCollide or p.CanQuery or p.CanTouch or not p.Anchored then alright = false end end
check(alright, "it touches nothing")
-- in the open, so there is room behind you
local function open() for _, s in Place.around(e.player.Character.HumanoidRootPart.Position.X, e.player.Character.HumanoidRootPart.Position.Z, 0, 200) do local ok = true for k = 0, 7 do if Place.reach(s[1], s[2], math.cos(k * math.pi / 4), math.sin(k * math.pi / 4), 9) < 8 then ok = false end end if ok then return s end end end
local s = open()
e.player.Character.HumanoidRootPart.CFrame = CF.new(s[1], 3, s[2]) run(0.5)
-- the camera looks straight ahead almost all the time.  Then: nothing of you in the picture while you stand, and running a fist comes into the corner at the front
-- of every swing and is gone again: no arms held out in front of you.  From a normal look down hands, chest and legs
local function names(out) local l = {} for k, v in out do table.insert(l, string.format("%s %.0f%%", k, v * 100)) end table.sort(l) return table.concat(l, ", ") end
for _, pitch in { 0, -10, -20, -30, -40, -60, -80, 80 } do
	local n, out = look("standing", pitch)
	local ok = not out.Head
	if pitch >= -5 and n > 0 then ok = false end
	if pitch <= -40 and pitch > -80 and not (out["Left Arm"] and out["Right Arm"]) then ok = false end
	if pitch <= -30 and pitch > -80 and not (out.Torso or out["Left Leg"]) then ok = false end
	if pitch == -80 and not (out.Torso and out["Left Leg"] and out["Right Leg"]) then ok = false end
	check(ok, "standing, looking %d: %d pieces  %s", pitch, n, names(out))
end
for _, how in { "walking", "running" } do
	for _, pitch in { 5, 0, -10, -25, -45, -70 } do
		e.me.pitch = math.rad(pitch)
		e.me.move = V.new(0, 0, -1)
		e.player.Character.Humanoid.WalkSpeed = how == "running" and 23 or 12
		local most, on, n, ran, room, any = {}, { 0, 0 }, 0, 0, 0, 0
		for i = 1, 150 do
			-- never run out of hallway
			if i % 6 == 1 then e.player.Character.HumanoidRootPart.CFrame = CF.new(s[1], 3, s[2]) end
			ran += e.player.Character.HumanoidRootPart.AssemblyLinearVelocity.Magnitude / 150 room += Body.room / 150
			e.player.Character.Humanoid.WalkSpeed = how == "running" and 23 or 12
			e:frame(1 / 60)
			if i % 7 == 0 and i > 60 and i < 90 then look(how .. i, pitch, true) end
			if i > 40 and i % 2 == 0 then
				n += 1
				local before = on[1] + on[2]
				for _, b in Body.you.bits do
					if b.part.LocalTransparencyModifier < 1 and b.part.Transparency < 1 then
						local k = seen(b.part, e.camera.FieldOfView)
						most[b.part.Name] = math.max(most[b.part.Name] or 0, k)
						if k > 0.01 then if b.on == "Left Arm" then on[1] += 1 elseif b.on == "Right Arm" then on[2] += 1 end end
					end
				end
				if on[1] + on[2] > before then any += 1 end
			end
		end
		for k, v in most do if v == 0 then most[k] = nil end end
		local l, r = on[1] / n, on[2] / n
		local ok = not most.Head
		if how == "running" and pitch <= 0 and pitch > -60 and (l < 0.1 or r < 0.1) then ok = false end
		if how == "running" and pitch >= 0 and (l > 0.45 or r > 0.45) then ok = false end
		if pitch == 0 and (most.Torso or 0) > 0 then ok = false end
		if how == "running" and pitch >= 0 and math.max(most["Left Arm"] or 0, most["Right Arm"] or 0) > 0.12 then ok = false end
		check(ok, "%s, looking %d: a hand in the picture %.0f%% of the time, left %.0f%%, right %.0f%% (%.0f studs a second, room %.2f); at most %s", how, pitch, any / n * 100, l * 100, r * 100, ran, room, names(most))
	end
end
-- the flashlight: your right hand holds it up as long as it is on, wherever you look, and your left one goes on swinging
do
	local Torch = e:require(e.client.Torch, "client")
	e.me.move = nil e:key("F", true) e:key("F", false)
	check(Torch.on, "F turns it on")
	local function lamp() for _, d in e.workspace:GetChildren() do if d.Name == "Torch" then return d end end end
	for _, pitch in { 0, 40, -25, -50, -75 } do
		local _, out = look("light", pitch)
		local l = lamp()
		local k = l and seen(l, e.camera.FieldOfView) or 0
		local d = l and (l:FindFirstChild("Beam").CFrame.LookVector - e.camera.CFrame.LookVector).Magnitude or 9
		check(l and k > 0.005 and k < 0.17 and out["Right Arm"] and out["Right Arm"] < 0.1 and not out["Left Arm"] == (pitch > -40) and d < 0.06, "flashlight, looking %d: it fills %.1f%% of the picture, your arm %.1f%%, and it shines where you look (%.2f off)", pitch, k * 100, (out["Right Arm"] or 0) * 100, d)
	end
	e.me.pitch = 0 e.me.move = V.new(0, 0, -1)
	local least = 1
	for i = 1, 120 do
		if i % 6 == 1 then e.player.Character.HumanoidRootPart.CFrame = CF.new(s[1], 3, s[2]) end
		e.player.Character.Humanoid.WalkSpeed = 23 e:frame(1 / 60)
		if i % 9 == 0 and i > 60 then look("lightrun" .. i, 0, true) end
		if i > 30 then least = math.min(least, seen(lamp(), e.camera.FieldOfView)) end
	end
	check(least > 0.005, "running with it: always in the picture, %.1f%% at least", least * 100)
	e.me.move = nil
	local net = e.game:GetService("ReplicatedStorage").Net
	run(0.5) check(e.player.Character:GetAttribute("Light") == true, "the others know it is on")
	e:key("F", true) e:key("F", false) run(1)
	check(not lamp() and e.player.Character:GetAttribute("Light") == false, "off again, and gone")
end
e.me.move = nil e.player.Character.Humanoid.WalkSpeed = 12
run(0.3)
check(e.unwrap(e.workspace.CurrentCamera.CameraSubject) == e.unwrap(e.player.Character.Humanoid), "the camera is in your body")
-- all over the place, turning, with walls behind: never inside it
local worst, frames, name = math.huge, 0, ""
for trip = 1, 40 do
	local l = Place.around(e.player.Character.HumanoidRootPart.Position.X, e.player.Character.HumanoidRootPart.Position.Z, 0, 60)
	local q = l[math.random(#l)]
	local a = math.random() * 7
	-- as close to the nearest wall as you can stand
	local d = Place.reach(q[1], q[2], math.cos(a), math.sin(a), 40)
	local px, pz = Place.push(q[1] + math.cos(a) * d, q[2] + math.sin(a) * d, 1)
	e.player.Character.HumanoidRootPart.CFrame = CF.new(px, 3, pz)
	for i = 1, 40 do
		e.me.yaw = a + i / 40 * 2 * math.pi e.me.pitch = math.rad(-80 + 60 * math.random())
		e:frame(1 / 60) frames += 1
		if Him.now.mode == "catch" then break end
		local eye = e.camera.CFrame.Position
		for _, b in Body.you.bits do
			if b.part.LocalTransparencyModifier < 1 and b.part.Transparency < 1 then
				local p, h = b.part.CFrame:Inverse() * eye, b.part.Size / 2
				local gap = math.max(math.abs(p.X) - h.X, math.abs(p.Y) - h.Y, math.abs(p.Z) - h.Z)
				if gap < worst then worst, name = gap, b.part.Name end
			end
		end
	end
end
check(worst > 0.12, "with your back to walls and turning, %d frames: the camera never got closer than %.2f studs to a piece of you (%s)", frames, worst, name)
-- he has you
Brain.sees = sees
e.me.pitch = 0
local t = 0
while Him.now.mode ~= "catch" and t < 900 do
	e:frame(1 / 60) t += 1 / 60
	if math.floor(t * 60) % 300 == 0 and Him.now.mode ~= "run" then local h = Him.root.Position local x, z = Place.push(h.X + 14, h.Z, 1) e.player.Character.HumanoidRootPart.CFrame = CF.new(x, 3, z) end
end
check(Him.now.mode == "catch", "he got you after %.0f s", t)
run(0.3)
check(copies() == 0, "he has you: your body makes way for the one he drags off")
run(3)
local limp = false for _, d in e.workspace:GetChildren() do if d.Name == "Body" then limp = true end end
check(limp and copies() == 0, "that one is there")
run(12)
check(copies() == 1 and Body.you and Body.you.of == e.player.Character, "next tape: you have a body again, once")
check(e.unwrap(e.workspace.CurrentCamera.CameraSubject) == e.unwrap(e.player.Character.Humanoid), "and the camera is in the new one")
-- something you wear comes in late
local c = e.player.Character
local a = roblox.Instance.new("Accessory") a.Name = "Late"
local h = roblox.Instance.new("Part") h.Name = "Handle" h.Size = V.new(1, 1, 0.5) h.CFrame = c.Torso.CFrame * CF.new(0, 0, 0.8) h.Parent = a a.Parent = e.unwrap(c)
run(2.2)
check(copies() == 1 and #Body.you.bits == 8, "a backpack that loads late is on you too: %d pieces", #Body.you.bits)
local solid = 0 for _, p in Body.you.parts do if e.store(e.unwrap(p)).group ~= "Ghost" then solid += 1 end end
check(solid == 0 and #Body.you.parts > 0, "all of it goes through everything: %d pieces could push you", solid)
local n = 0 for _ in e.faults do n += 1 end
print("wrong", bad, "faults", n)
if process.args[1] then require("@lune/fs").writeFile(process.args[1], require("@lune/serde").encode("json", shots)) end
if bad + n > 0 then process.exit(1) end
