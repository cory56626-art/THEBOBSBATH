-- PLACE=game.rbxl PART=1 lune run tests/play/familiar.luau (1: your friend, 2: not your friend, 3: you run, 4: somebody else, 5: its hands, and you die, 6: you crawl into a crawl space) : the Familiar from beginning to end on a real screen: somebody you know joins, comes along, stops pretending, and has you.
-- In between Remainder comes, and it runs with you
local process, roblox = require("@lune/process"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local Fam, Brain
local e
e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam)
	Roam.QUIETEST, Roam.QUIET = 900, 901
end })
local bad = 0
local PART = tonumber(process.env.PART or "1")
local function done() local n = 0 for k, v in e.faults do n += 1 print("fault", k, v) end print("wrong", bad, "faults", n) process.exit((bad > 0 or n > 0) and 1 or 0) end
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
Fam = e:require(server.Familiar, "server")
local Shared = RS.Shared
local Place, Tall = e:require(Shared.Place, "server"), e:require(Shared.Tall, "client")
local Him, Show, Screen = e:require(e.client.Him, "client"), e:require(e.client.Familiar, "client"), e:require(e.client.Screen, "client")
local Spots, Switch = e:require(server.Spots, "server"), e:require(server.Switch, "server")
-- the friends of whoever plays
local wrap = function(t) return t end
e.METHODS.Players.GetFriendsAsync = function()
	return wrap({ IsFinished = true, GetCurrentPage = function() return { { Id = 77, Username = "old_friend", DisplayName = "Old friend" } } end, AdvanceToNextPageAsync = function() end })
end
local fam_, clock_
do local new = Fam.update Fam.update = function(self, now, ...) fam_, clock_ = self, now return new(self, now, ...) end end
local news = {}
local say = Screen.joined
Screen.joined = function(name, id) table.insert(news, name .. " " .. id) say(name, id) end
local function banner() for _, d in e.unwrap(e.player:FindFirstChild("PlayerGui")):GetDescendants() do if d.Name == "Joined" then return d end end return nil end
local function root() return e.unwrap(e.player.Character).HumanoidRootPart end
local function put(x, z) root().CFrame = CF.new(x, 3, z) end
local function run(s, each) for i = 1, math.ceil(s * 60) do if each then each(i) end e:frame(1 / 60) end end
local function look(x, z) local p = root().CFrame.Position e.me.yaw = math.atan2(-(x - p.X), -(z - p.Z)) end
local function body() for _, m in e.game:GetService("Workspace"):GetChildren() do if m.Name == "Body" and m:IsA("Model") and m:FindFirstChild("Head") and m.HumanoidRootPart.Anchored and m:FindFirstChildOfClass("Humanoid") and m:GetAttribute("Light") ~= nil then return m end end return nil end
local function size(m, n) return m[n].Size.Y end
Spots.may = function() return true end
local Go = RS.Net.Go
local pick, turns
for i, s in Spots.list do if s.turns then turns = i elseif s.friend then pick = i end end
local function press(i) e:say(Go, i) end
-- a place with some room
local p0
for i = 20, 100 do local s = Place.spot(i, 30) if not Place.wet(s[1], s[2]) and not Fam.off(s[1], s[2]) and Place.reach(s[1], s[2], 1, 0, 30) > 28 then p0 = s break end end
put(p0[1], p0[2]) run(1)
check(body() == nil and Show.mode == "none", "nobody here to begin with")
local t = 0
if PART < 3 then
press(pick)
local crouched, flicked, litWas = false, 0, false
seen_ = nil
local function greet() local b = banner() if b and b.Position.Y.Offset == 12 then seen_ = b:FindFirstChildOfClass("TextLabel").Text end local m = body() if m then crouched = crouched or m:GetAttribute("Low") == true local on = m:GetAttribute("Light") == true if on ~= litWas then litWas = on flicked += 1 end end end
run(12, greet)
check(news[1] == "Old friend 77", "the message: %s", tostring(news[1]))
check(seen_ == "Old friend has joined the experience", "a banner at the top, like Roblox's own: %s", tostring(seen_))
check(banner() == nil, "and it has gone up again")
check(Show.mode == "here", "it is here (%s), %.0f studs away", Show.mode, Show.far)
local t = 0
while Show.mode == "here" and Show.far > 24 and t < 40 do run(0.5) t += 0.5 end
check(Show.far < 26, "it has walked up to you: %.0f studs, %.0f s", Show.far, t)
run(4, function()
	look(Show.x, Show.z)
	greet()
end)
check(crouched and flicked >= 4, "it says hello: down and up, and the light %d times", flicked)
local m = body()
check(m ~= nil and math.abs(size(m, "Left Leg") - 2) < 0.01 and math.abs(size(m, "Right Arm") - 2) < 0.01, "and looks like anybody else")
-- it stays your friend however near you come
run(3, function() local m = body() if m then look(Show.x, Show.z) end end)
do local sx, sz = Show.x, Show.z put(sx + 1, sz) end
local least, most = 99, 0
run(8, function() look(Show.x, Show.z) least, most = math.min(least, Show.far), math.max(most, Show.far) end)
check(Show.mode == "here", "right next to it for 8 s: still your friend (%.1f to %.1f studs)", least, most)
if PART == 1 then
-- up and down, and the light: it answers
local function flick(what, n) for i = 1, n do e.player.Character:SetAttribute(what, i % 2 == 1) run(0.15) end end
fam_.patience = 999
fam_.queue, fam_.cheer = {}, math.huge
-- it may be off somewhere on its own: you go and find it, and for now it stays
fam_.plan, fam_.till = "stay", math.huge
run(1)
for _, s in Place.around(fam_.x, fam_.z, 5, 14) do if Place.clear(s[1], s[2], fam_.x, fam_.z) and not Fam.off(s[1], s[2]) then put(s[1], s[2]) break end end
run(1)
for _, q in { { "Low", "low" }, { "Light", "torch" } } do
	local n, last = 0, fam_[q[2]]
	-- nearly always the same back, so at most a few tries
	for _ = 1, 4 do
		if n >= 4 then break end
		n = 0
		flick(q[1], 6)
		run(3, function() if fam_[q[2]] ~= last then last = fam_[q[2]] n += 1 end end)
	end
	check(n >= 4, "you do it with %s: so does it, %d times", q[1], n)
end
-- you sneak: it sneaks
e.player.Character:SetAttribute("Low", true) run(2.5) check(fam_.low, "you stay down: so does it")
e.player.Character:SetAttribute("Low", false) run(2.5) check(not fam_.low, "and up again")
fam_.till = 0
-- Remainder comes: it runs with you.  He takes no notice of it, and it doesn't turn
for i, s in Spots.list do if s.him then press(i) end end
local ran, turned, t1, gap, scared = 0, false, 0, {}, 0
local way, step
while t1 < 60 and ran < 5 do
	run(0.1) t1 += 0.1
	if Show.mode == "turn" then turned = true end
	if Him.now.mode == "run" and Him.now.who == 1 then
		-- away from him, the way a person would
		local p = root().CFrame.Position
		local h = Him.root.Position
		if not way or not way[step] then
			local best = -math.huge
			for _, s in Place.around(p.X, p.Z, 40, 110) do
				local d = math.sqrt((s[1] - h.X) ^ 2 + (s[2] - h.Z) ^ 2) + (s[1] * 7 + s[2] * 3) % 20
				if d > best and not Fam.off(s[1], s[2]) then
					local w, long = Place.way(p.X, p.Z, s[1], s[2])
					if w and long < 190 and ((w[1][1] - p.X) * (h.X - p.X) + (w[1][2] - p.Z) * (h.Z - p.Z)) <= 0 then best, way, step = d, w, 1 end
				end
			end
		end
		local q = way and way[step]
		if q then
			local d = V.new(q[1] - p.X, 0, q[2] - p.Z)
			local go = math.min(d.Magnitude, 2.5)
			if d.Magnitude < 2.5 then step += 1 end
			if d.Magnitude > 0.01 then
				root().CFrame = CF.new(p + d.Unit * go)
				root().AssemblyLinearVelocity = d.Unit * 25
			end
		end
		ran += 0.1
		if fam_.speed > 14 then scared += 0.1 end
		table.insert(gap, Show.far)
		if process.env.LOG then print(string.format('   %.1f it %.1f studs a second, %.0f away, %s, scared %.1f, he is after %d', ran, fam_.speed, Show.far, fam_.plan, fam_.scared, Him.now.who)) end
	end
end
root().AssemblyLinearVelocity = V.zero
table.sort(gap)
check(ran > 0.5 and scared > ran * 0.4, "Remainder ran after you for %.1f s, and it ran with you for %.1f s, %.0f studs away", ran, scared, gap[#gap // 2 + 1] or -1)
fam_.patience = -99
run(4, function() if Show.mode == "turn" then turned = true end end)
check(not turned, "and it doesn't turn on you while he is here")
done()
end
local big, tallest = 0, 0
fam_.feared, fam_.patience = -math.huge, -70
t = 0
while Show.mode == "here" and t < 30 do run(0.1, function() look(Show.x, Show.z) end) t += 0.1 end
check(Show.mode == "stare", "it has had enough (%s) after %.1f s", Show.mode, t)
run(0.4)
check(body():GetAttribute("Light") == false, "its light goes out")
local yaw0 = Show.yaw
run(5, function() look(Show.x, Show.z) end)
check(Show.mode == "stare" and math.abs(Show.yaw - yaw0) < 0.2, "you stand still: 5 s later it only looks at you (%s)", Show.mode)
-- and you walk away
do
	local p = root().CFrame.Position
	local dx, dz = p.X - Show.x, p.Z - Show.z
	local d = math.sqrt(dx * dx + dz * dz)
	t = 0
	while Show.mode == "stare" and t < 3 do
		t += 1 / 60
		root().AssemblyLinearVelocity = V.new(dx / d * 12, 0, dz / d * 12)
		local q = root().CFrame.Position
		-- (past whatever is in the way)
		for _, turn in { 0, 0.5, -0.5, 1, -1, 1.4, -1.4 } do
			local ax, az = (dx * math.cos(turn) - dz * math.sin(turn)) / d, (dx * math.sin(turn) + dz * math.cos(turn)) / d
			if Place.clear(q.X, q.Z, q.X + ax, q.Z + az, 1) then put(q.X + ax * 0.2, q.Z + az * 0.2) break end
		end
		e:frame(1 / 60)
	end
	root().AssemblyLinearVelocity = V.zero
end
check(Show.mode == "turn", "you walk away: it turns after %.2f s (%s)", t, Show.mode)
run(Tall.TURN + 0.15, function() local b = body() if b then big = math.max(big, size(b, "Left Leg")) tallest = math.max(tallest, b.Head.CFrame.Position.Y + 0.6) end end)
check(big > 4.9, "it grows: legs %.1f studs, %.1f studs high (the ceiling is at %.2f)", big, tallest, Place.height)
check(tallest < Place.height + 0.05, "and not through the ceiling")
t = 0
local cam = e.camera
while Show.mode ~= "catch" and t < 12 do run(1 / 60) t += 1 / 60 end
check(Show.mode == "catch", "it has you after %.1f s", t)
-- and it is over before you know it
local function blue() for _, d in e.unwrap(e.player:FindFirstChild("PlayerGui")):GetDescendants() do if d.Name == "Blue" then return d.Visible end end return nil end
local near, turned, before, off = 99, 0, cam.CFrame.LookVector, nil
for i = 1, 40 do
	run(1 / 60)
	if not off then
		near = math.min(near, (cam.CFrame.Position - Show.head).Magnitude)
		turned = math.max(turned, math.deg(math.acos(math.clamp(cam.CFrame.LookVector:Dot(before), -1, 1))))
		if blue() then off = i / 60 end
	end
end
check(near < 2.6, "its face is %.1f studs from yours", near)
check(turned > 120, "your head goes round: %.0f degrees", turned)
check(off ~= nil and off < 0.5, "no signal after %.2f s", off or -1)
local function lying() for _, m in e.game:GetService("Workspace"):GetChildren() do if m.Name == "Body" and m:FindFirstChild("Torso") and not m.Torso:FindFirstChildOfClass("Motor6D") or m.Name == "Body" and m:FindFirstChild("Torso") and m.Torso.Anchored then return m end end return nil end
run(0.6)
local left = lying()
check(left ~= nil and left.Torso.CFrame.Position.Y < 0.9 and left.Torso.CFrame.Position.Y > 0.3, "what is left of you lies on the floor (%.2f)", left and left.Torso.CFrame.Position.Y or -1)
check(left ~= nil and left.Head.CFrame.LookVector:Dot(left.Torso.CFrame.LookVector) < -0.5, "with its face on the wrong side")
run(2.6)
check(tostring(cam.CameraType):find("Custom") ~= nil, "the next tape")
check(Show.mode == "none" and fam_.mode == "none", "and it isn't there any more (%s)", Show.mode)
check(lying() ~= nil, "but you still lie there")
run(95)
check(left.Parent == nil, "and after a while you don't")
check(#news == 1, "gone, and not a word about it")
done()
end
if PART == 6 then
	-- it is after you, and you crash into a crawl space
	local Nooks, Legs = e:require(Shared.Nooks, "client"), e:require(e.client.Legs, "client")
	local Rooms = e:require(Shared.Rooms, "client")
	for px = 2, 7 do Rooms.at(px, 3) end
	local b
	for _, q in Nooks.all do
		local d = q.door_
		if not b and Place.walks(d[1] + d[3] * 30, d[2] + d[4] * 30, d[1] + d[3] * 3, d[2] + d[4] * 3) and not Fam.off(d[1], d[2]) then b = q end
	end
	-- the test menu goes to one after the other
	local been = {}
	for i, s in Spots.list do if s.nook then for _ = 1, 3 do
		press(i) run(1)
		local p = root().CFrame.Position
		for _, q in Nooks.all do if (q.door_[1] - p.X) ^ 2 + (q.door_[2] - p.Z) ^ 2 < 10 * 10 then been[q] = true end end
	end end end
	local n = 0 for _ in been do n += 1 end
	check(n == 3, "test menu: three times, and you stood in front of %d different ones", n)
	local d = b.door_
	put(d[1] + d[3] * 14, d[2] + d[4] * 14) run(1)
	press(pick) run(10)
	t = 0 while (Show.mode ~= "here" or not fam_.met) and t < 40 do run(0.5, function() look(Show.x, Show.z) end) t += 0.5 end
	put(d[1] + d[3] * 9, d[2] + d[4] * 9)
	fam_.x, fam_.z = d[1] + d[3] * 30, d[2] + d[4] * 30
	fam_:enter("turn", clock_)
	e.me.yaw = math.atan2(d[3], d[4])
	t = 0 while Show.mode ~= "chase" and t < 8 do run(0.1) t += 0.1 end
	check(Show.mode == "chase", "it is after you (%s)", Show.mode)
	-- in you go: run, down on your knees in front of the hole, and on
	e.me.move = V.new(-d[3], 0, -d[4])
	e:key("LeftShift", true)
	t = 0 while (root().CFrame.Position.X - d[1]) * d[3] + (root().CFrame.Position.Z - d[2]) * d[4] > 2.2 and t < 3 do run(1 / 60) t += 1 / 60 end
	e:key("LeftShift", false) e:key("C", true)
	t = 0 while ((root().CFrame.Position.X - b.back[1]) ^ 2 + (root().CFrame.Position.Z - b.back[2]) ^ 2) > 1 and t < 6 do run(1 / 60) t += 1 / 60 end
	e.me.move = V.new(0, 0, 0)
	check(Legs.low and Place.nook(root().CFrame.Position.X, root().CFrame.Position.Z) ~= nil and Show.mode == "chase", "you are in there after %.1f s, and alive (%s)", t, Show.mode)
	e.me.yaw = math.atan2(-d[3], -d[4])
	local flat, near, hand, seen, gone = false, 99, 99, 0, nil
	t = 0
	while t < 32 and not gone do
		run(1 / 30) t += 1 / 30
		if Show.mode == "none" then gone = t break end
		if Show.mode ~= "chase" then break end
		local m = body()
		if m then
			local head, eye = Show.head, e.camera.CFrame.Position
			if head.Y < 3.9 then
				seen += 1
				near = math.min(near, (head - eye).Magnitude)
				-- (motors don't move anything here: work it out)
				local arm = m["Right Arm"]
				local function at(n)
					for _, j in m:GetDescendants() do if j:IsA("Motor6D") and j.Part1 and j.Part1.Name == n then
						return (n == "Torso" and m.HumanoidRootPart.CFrame or at("Torso")) * j.C0 * j.Transform * j.C1:Inverse()
					end end
					return nil
				end
				local w = at("Right Arm") or arm.CFrame
				hand = math.min(hand, (w * CF.new(0, -arm.Size.Y / 2, 0)).Position.Magnitude > 0 and ((w * CF.new(0, -arm.Size.Y / 2, 0)).Position - eye).Magnitude or 99)
			end
		end
	end
	check(seen > 30, "it lies in front of the hole and looks in for %.1f s", seen / 30)
	check(near > 3.5 and near < 12, "its head stays %.1f studs off", near)
	check(hand > 0.9 and hand < 4, "its hand gets as near as %.1f studs, and no further", hand)
	check(gone ~= nil and gone > 11 and gone < 27, "and after %.0f s it isn't there any more (%s)", gone or -1, Show.mode)
	check(body() == nil and tostring(e.camera.CameraType):find("Custom") ~= nil, "nothing left of it, and you are alive")
	-- and Remainder doesn't come round the corner straight away
	run(5)
	check(Him.now.mode ~= "run" and Him.now.mode ~= "catch", "and some peace after it")
	done()
end
if PART == 5 then
	-- what it does with its hands, and you die while it is with you
	press(pick) run(10)
	t = 0 while (Show.mode ~= "here" or not fam_.met) and t < 40 do run(0.5, function() look(Show.x, Show.z) end) t += 0.5 end
	check(fam_.met ~= nil, "it is with you")
	fam_.patience = 999
	local Bottles, Power = e:require(server.Bottles, "server"), e:require(Shared.Power, "server")
	local none, sound = 0, 0
	for _, b in Bottles.all do sound += 1 if not Bottles.stand(b) then none += 1 end end
	check(none == 0 and sound > 5, "%d bottles, and nobody gets near %d of them", sound, none)
	-- next to a bottle
	local b
	for _, q in Bottles.all do local x, z = Bottles.stand(q) if x and not b and not Fam.off(x, z) then for _, s in Place.around(q.x, q.z, 14, 34) do if not b and Place.way(s[1], s[2], x, z) and not Fam.off(s[1], s[2]) then b = q put(s[1], s[2]) fam_.x, fam_.z = s[1] + 1, s[2] + 1 end end end end
	fam_.x, fam_.z = Place.push(fam_.x, fam_.z, Place.girth)
	t = 0 while not b.gone and t < 40 do fam_.uses, fam_.queue, fam_.till = math.min(fam_.uses, t > 2 and 0 or math.huge), {}, fam_.plan == "use" and fam_.till or math.min(fam_.till, 0) run(0.5) t += 0.5 end
	check(b.gone ~= nil, "it drinks the Almond Water after %.0f s (%s)", t, fam_.plan)
	-- and the lights go out
	local k = Power.at(fam_.x, fam_.z)
	-- (somewhere it can get at the breaker box: they may hang a long way off)
	local bx = Power.box(k)
	if bx then
		local x, z = Place.push(bx.x + bx.nx * 9, bx.z + bx.nz * 9, 1.6)
		put(x, z) fam_.x, fam_.z = Place.push(x + bx.nx * 3, z + bx.nz * 3, Place.girth)
		run(0.5)
	end
	for i, s in Spots.list do if s.dark == "here" then press(i) end end
	run(1)
	local out = Power.out(k)
	t = 0 while Power.out(k) and t < 40 do fam_.uses = 0 run(0.5) t += 0.5 end
	check(out and t < 40 or Power.box(k) == nil, "no electricity (%s): it throws the breaker after %.0f s", tostring(out), t)
	-- Remainder gets you
	for i, s in Spots.list do if s.him then press(i) end end
	t = 0 while Him.now.mode ~= "catch" and t < 110 do run(0.5) t += 0.5 end
	check(Him.now.mode == "catch" and fam_.mode ~= "none", "Remainder has you after %.0f s, and it was with you (%s)", t, fam_.mode)
	local woke = nil
	t = 0 while t < 25 and not woke do run(0.25) t += 0.25 if tostring(e.camera.CameraType):find("Custom") then woke = t end end
	run(0.5)
	check(woke ~= nil and fam_.mode == "none" and Show.mode == "none", "a new tape after %.1f s, and it isn't there any more (%s)", woke or -1, fam_.mode)
	done()
end
if PART == 4 then
	-- somebody else, and you look on
	e:join2("Mate") run(6)
	check(#news == 0, "somebody really joins: that is Roblox's business, not ours")
	local function his() return e.unwrap(e.mate.Character).HumanoidRootPart end
	his().CFrame = CF.new(p0[1] + 14, 3, p0[2])
	e:say2(Go, pick) run(12)
	check(fam_ and fam_.who == e.mate.UserId, "it has come for somebody else")
	local t = 0 while Show.mode == "here" and t < 40 do fam_.patience = -70 look(Show.x, Show.z) run(0.5) t += 0.5 end
	check(#news == 0, "and you hear nothing: it isn't your friend")
	t = 0 while Show.mode == "stare" and t < 25 do run(0.5) t += 0.5 end
	check(Show.mode == "turn" or Show.mode == "chase", "it turns on them (%s)", Show.mode)
	t = 0 while Show.mode ~= "catch" and t < 12 do run(0.1) t += 0.1 end
	check(Show.mode == "catch" and not tostring(e.camera.CameraType):find("Scriptable"), "it has them, and your own picture goes on")
	run(1.6)
	local there, floor = 0, 9
	for _, m in e.game:GetService("Workspace"):GetChildren() do if m.Name == "Body" and m:FindFirstChild("Torso") and m.Torso.Anchored then there += 1 floor = m.Torso.CFrame.Position.Y end end
	check(there == 1 and floor < 0.9, "and they lie there (%d, %.2f studs high)", there, floor)
	check(e.mate.Character.Head.LocalTransparencyModifier == 1, "once, not twice")
	run(8) check(e.mate.Character ~= nil and not his().Anchored, "they wake up somewhere else")
	e:leave2() run(1)
	done()
end
-- again, and you run.  This time with the button that makes it turn
press(pick) run(10)
t = 0 while Show.mode == "here" and Show.far > 24 and t < 40 do run(0.5) t += 0.5 end
press(turns) t = 0
while (Show.mode == "here" or Show.mode == "stare") and t < 60 do run(0.1, function() look(Show.x, Show.z) end) t += 0.1 end
check(Show.mode == "turn", "once more, and you stand there until it has looked long enough: %s", Show.mode)
-- out of its sight, over and over
t = 0
while (Show.mode == "turn" or Show.mode == "chase") and t < 40 do
	if t % 2 < 0.1 then local l = Place.around(Show.x, Show.z, 50, 80) for _, s in l do if not Fam.off(s[1], s[2]) and not Place.clear(s[1], s[2], Show.x, Show.z) then put(s[1], s[2]) break end end end
	run(0.1) t += 0.1
end
check(Show.mode == "leave" or Show.mode == "none", "it gives up after %.0f s (%s)", t, Show.mode)
run(2.6) m = body()
check(not m or math.abs(size(m, "Left Leg") - 2) < 0.01 and math.abs(size(m, "Torso") - 2) < 0.01, "and is its old self again")
done()
