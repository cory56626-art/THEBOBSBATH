-- PLACE=game.rbxl lune run tests/play/body.luau [OUT.json] : your own body.  Is it there when you look down, out of the way when you don't, behind the camera whatever you do,
-- gone when he has you and back on the next tape?  OUT.json: a few moments of it, for drawing
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = require("./world")(process.env.PLACE or "game.rbxl")
math.randomseed(6)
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
	for x = -3, 3 do for y = -3, 3 do for z = -3, 3 do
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
local function look(what, pitch)
	e.me.pitch = math.rad(pitch) run(0.4)
	local out, n = {}, 0
	for _, b in Body.you.bits do
		if b.part.LocalTransparencyModifier < 1 and b.part.Transparency < 1 then local k = seen(b.part, e.camera.FieldOfView) if k > 0 then n += 1 out[b.of.Name] = k end end
	end
	local boxes = {}
	for _, b in Body.you.bits do if b.part.Transparency < 1 then table.insert(boxes, { n = b.of.Name, s = { b.part.Size.X, b.part.Size.Y, b.part.Size.Z }, c = { b.part.CFrame:GetComponents() }, on = b.part.LocalTransparencyModifier < 1 }) end end
	table.insert(shots, { what = what, cam = { e.camera.CFrame:GetComponents() }, fov = e.camera.FieldOfView, boxes = boxes })
	return n, out
end
run(1.5)
check(copies() == 1 and Body.you, "you have a body, once")
check(#Body.you.bits == 16, "%d pieces", #Body.you.bits)
local alright = true for _, p in Body.you.parts do if p.CanCollide or p.CanQuery or p.CanTouch or not p.Anchored then alright = false end end
check(alright, "it touches nothing")
-- in the open, so there is room behind you
local function open() for _, s in Place.around(e.player.Character.HumanoidRootPart.Position.X, e.player.Character.HumanoidRootPart.Position.Z, 0, 200) do local ok = true for k = 0, 7 do if Place.reach(s[1], s[2], math.cos(k * math.pi / 4), math.sin(k * math.pi / 4), 9) < 8 then ok = false end end if ok then return s end end end
local s = open()
e.player.Character.HumanoidRootPart.CFrame = CF.new(s[1], 3, s[2]) run(0.5)
for _, how in { "standing", "leaning into a run" } do
	if how ~= "standing" then
		-- what a running animation does: everything above the hips tips forward
		local c = e.player.Character
		local r = c.HumanoidRootPart
		local tip = CF.new(0, -1, 0) * CF.Angles(math.rad(-20), 0, 0) * CF.new(0, 1, 0)
		local f = e.bound.Body.f
		e.bound.Body.f = function(...) f(...) if c.Parent then for _, n in { "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand" } do local p = c[n] p.CFrame = r.CFrame * tip * r.CFrame:Inverse() * p.CFrame end end end
	end
	for _, pitch in { 0, -30, -45, -60, -80, 80 } do
		local n, out = look(how, pitch)
		local names = {} for k, v in out do table.insert(names, string.format("%s %.0f%%", k, v * 100)) end table.sort(names)
		local ok = not out.Head and not (pitch > -40 and n > 0) and not (pitch < -44 and not (out.LeftHand and out.RightHand)) and not (pitch == -80 and not (out.LeftFoot and out.UpperTorso and out.LeftUpperLeg))
		check(ok, "%s, looking %d: %d pieces in the picture  %s", how, pitch, n, table.concat(names, ", "))
	end
end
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
				if gap < worst then worst, name = gap, b.of.Name end
			end
		end
	end
end
check(worst > 0.12, "with your back to walls and turning, %d frames: the camera never got closer than %.2f studs to a piece of you (%s)", frames, worst, name)
-- he has you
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
-- something you wear comes in late
local c = e.player.Character
local a = roblox.Instance.new("Accessory") a.Name = "Late"
local h = roblox.Instance.new("Part") h.Name = "Handle" h.Size = V.new(1, 1, 0.5) h.CFrame = c.UpperTorso.CFrame * CF.new(0, 0, 0.8) h.Parent = a a.Parent = e.unwrap(c)
run(2.2)
check(copies() == 1 and #Body.you.bits == 17, "a backpack that loads late is on you too: %d pieces", #Body.you.bits)
local solid = 0 for _, p in Body.you.parts do if e.store(e.unwrap(p)).group ~= "Ghost" then solid += 1 end end
check(solid == 0 and #Body.you.parts > 0, "all of it goes through everything: %d pieces could push you", solid)
local n = 0 for _ in e.faults do n += 1 end
print("wrong", bad, "faults", n)
if process.args[1] then require("@lune/fs").writeFile(process.args[1], require("@lune/serde").encode("json", shots)) end
if bad + n > 0 then process.exit(1) end
