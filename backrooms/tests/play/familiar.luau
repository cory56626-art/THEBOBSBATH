-- PLACE=game.rbxl PART=1 lune run tests/play/familiar.luau (1: your friend, 2: not your friend, 3: you run, 4: somebody else) : the Familiar from beginning to end on a real screen: somebody you know joins, comes along, stops pretending, has you, and walks
-- off looking like you.  In between Remainder comes, and it runs with you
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
local fam_
do local new = Fam.update Fam.update = function(self, ...) fam_ = self return new(self, ...) end end
local news = {}
local say = Screen.news
Screen.news = function(words) table.insert(news, words) say(words) end
local function root() return e.unwrap(e.player.Character).HumanoidRootPart end
local function put(x, z) root().CFrame = CF.new(x, 3, z) end
local function run(s, each) for i = 1, math.ceil(s * 60) do if each then each(i) end e:frame(1 / 60) end end
local function look(x, z) local p = root().CFrame.Position e.me.yaw = math.atan2(-(x - p.X), -(z - p.Z)) end
local function body() for _, m in e.game:GetService("Workspace"):GetChildren() do if m.Name == "Body" and m:IsA("Model") and m:FindFirstChild("Head") and m.HumanoidRootPart.Anchored and m:FindFirstChildOfClass("Humanoid") and m:GetAttribute("Light") ~= nil then return m end end return nil end
local function size(m, n) return m[n].Size.Y end
Spots.may = function() return true end
local Go = RS.Net.Go
local pick
for i, s in Spots.list do if s.friend then pick = i end end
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
local function greet() local m = body() if m then crouched = crouched or m:GetAttribute("Low") == true local on = m:GetAttribute("Light") == true if on ~= litWas then litWas = on flicked += 1 end end end
run(12, greet)
check(news[1] == "Old friend joined", "the message: %s", tostring(news[1]))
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
run(1)
for _, q in { { "Low", "low" }, { "Light", "torch" } } do
	local n, last = 0, fam_[q[2]]
	flick(q[1], 6)
	run(3, function() if fam_[q[2]] ~= last then last = fam_[q[2]] n += 1 end end)
	check(n >= 4, "you do it with %s: so does it, %d times", q[1], n)
end
-- you sneak: it sneaks
e.player.Character:SetAttribute("Low", true) run(2.5) check(fam_.low, "you stay down: so does it")
e.player.Character:SetAttribute("Low", false) run(2.5) check(not fam_.low, "and up again")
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
	end
end
root().AssemblyLinearVelocity = V.zero
table.sort(gap)
check(ran > 1 and scared > ran * 0.4, "Remainder ran after you for %.1f s, and it ran with you for %.1f s, %.0f studs away", ran, scared, gap[#gap // 2 + 1] or -1)
fam_.patience = -99
run(4, function() if Show.mode == "turn" then turned = true end end)
check(not turned, "and it doesn't turn on you while he is here")
done()
end
local big, tallest = 0, 0
fam_.feared, fam_.patience = -math.huge, -70
t = 0
while Show.mode == "here" and t < 30 do run(0.1, function() look(Show.x, Show.z) end) t += 0.1 end
check(Show.mode == "turn", "it has had enough (%s) after %.1f s", Show.mode, t)
run(Tall.TURN + 0.15, function() local b = body() if b then big = math.max(big, size(b, "Left Leg")) tallest = math.max(tallest, b.Head.CFrame.Position.Y + 0.6) end end)
check(big > 4.9, "it grows: legs %.1f studs, %.1f studs high (the ceiling is at %.2f)", big, tallest, Place.height)
check(tallest < Place.height + 0.05, "and not through the ceiling")
t = 0
local cam = e.camera
while Show.mode ~= "catch" and t < 12 do run(1 / 60) t += 1 / 60 end
check(Show.mode == "catch", "it has you after %.1f s", t)
run(1.4)
local d = (cam.CFrame.Position - Show.head).Magnitude
check(d < 2.4 and d > 0.9, "its face is %.1f studs from yours", d)
check(cam.CFrame.LookVector:Dot((Show.head - cam.CFrame.Position).Unit) > 0.95, "and you look right at it")
run(Tall.SWAP - 1.4 + 0.3)
check(cam.CFrame.Position.Y < 0.8, "your camera lies on the floor (%.2f)", cam.CFrame.Position.Y)
m = body()
check(m and math.abs(size(m, "Left Leg") - 2) < 0.01, "what stands there is an ordinary body again")
local a = Show.now().at
local s0 = math.sqrt((Show.x - a.px) ^ 2 + (Show.z - a.pz) ^ 2)
run(Tall.OFF - Tall.SWAP - 0.5)
local s1 = math.sqrt((Show.x - a.px) ^ 2 + (Show.z - a.pz) ^ 2)
check(s1 > s0 + 8, "and it walks off: %.0f studs, then %.0f", s0, s1)
local at2 = (Show.head)
run(4)
check(tostring(cam.CameraType):find("Custom") ~= nil, "the next tape")
check(Show.mode == "leave" or Show.mode == "none", "it goes its way (%s), wearing %s", Show.mode, tostring(fam_.wears))
local quiet = true
run(30, function() if Him.now.mode ~= "stand" and Show.mode ~= "none" then quiet = false end end)
check(quiet, "Remainder stays away as long as it is here")
t = 0 while Show.mode ~= "none" and t < 60 do run(1) t += 1 end
check(Show.mode == "none" and body() == nil and news[#news] == "Old friend left", "gone: %s", tostring(news[#news]))
done()
end
if PART == 4 then
	-- somebody else, and you look on
	e:join2("Mate") run(6)
	check(news[1] and news[1]:find("joined$") ~= nil, "somebody really joins: the same words (%s)", tostring(news[1]))
	local function his() return e.unwrap(e.mate.Character).HumanoidRootPart end
	his().CFrame = CF.new(p0[1] + 14, 3, p0[2])
	e:say2(Go, pick) run(12)
	check(fam_ and fam_.who == e.mate.UserId, "it has come for somebody else")
	local t = 0 while Show.mode == "here" and t < 40 do fam_.patience = -70 look(Show.x, Show.z) run(0.5) t += 0.5 end
	check(Show.mode == "turn" or Show.mode == "chase", "it turns on them (%s)", Show.mode)
	t = 0 while Show.mode ~= "catch" and t < 12 do run(0.1) t += 0.1 end
	check(Show.mode == "catch" and not tostring(e.camera.CameraType):find("Scriptable"), "it has them, and your own picture goes on")
	run(Tall.SWAP + 0.5)
	local m = body()
	check(m ~= nil and math.abs(size(m, "Left Leg") - 2) < 0.01 and e.mate.Character.Head.LocalTransparencyModifier == 1, "then there is only one of them")
	run(8) check(e.mate.Character ~= nil and not his().Anchored, "they wake up somewhere else")
	e:leave2() run(1) check(news[#news]:find("left$") ~= nil, "and when they go: %s", news[#news])
	done()
end
-- again, and you run
press(pick) run(10)
t = 0 while Show.mode == "here" and Show.far > 24 and t < 40 do run(0.5) t += 0.5 end
fam_.patience = -70 t = 0
while Show.mode == "here" and t < 30 do run(0.1, function() look(Show.x, Show.z) end) t += 0.1 end
check(Show.mode == "turn", "once more: %s", Show.mode)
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
