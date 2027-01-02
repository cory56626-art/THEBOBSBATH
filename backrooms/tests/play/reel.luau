-- films what is on the tapes you can play in the office (shared Reels): real scenes in the real building, with the game's own movement, light and sound, and somebody here deciding who goes where.
-- PLACE=game.rbxl lune run tests/play/reel.luau SCENE OUT.json     tools/reel.py draws it, and writes the sound down.   SCENE: see the end
local process, serde, fs, roblox = require("@lune/process"), require("@lune/serde"), require("@lune/fs"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local SCENE, OUT, FPS = process.args[1], process.args[2], 12
local Roam_
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam) Roam.QUIETEST, Roam.QUIET = 9000, 9001 Roam_ = Roam end })
math.randomseed(4)
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Shared = RS.Shared
local Place, Beat, Doors, Rooms, Office = e:require(Shared.Place, "client"), e:require(Shared.Beat, "client"), e:require(Shared.Doors, "client"), e:require(Shared.Rooms, "client"), e:require(Shared.Office, "client")
local Power, Nooks = e:require(Shared.Power, "client"), e:require(Shared.Nooks, "client")
local Spots, Brain, Still, Switch = e:require(server.Spots, "server"), e:require(server.Brain, "server"), e:require(server.Still, "server"), e:require(server.Switch, "server")
local Him, Zoom, Torch, Seen = e:require(e.client.Him, "client"), e:require(e.client.Zoom, "client"), e:require(e.client.Torch, "client"), e:require(e.client.Still, "client")
local Light = e.game:GetService("Lighting")
local Fam, Show, Tall = e:require(server.Familiar, "server"), e:require(e.client.Familiar, "client"), e:require(Shared.Tall, "client")
Spots.may = function() return true end
Switch.FIRST, Switch.ALL = { 9000, 9001 }, { 9000, 9001 }
local function root(p) local c = (p or e.player).Character return c and e.unwrap(c):FindFirstChild("HumanoidRootPart") end
local function put(x, z) root().CFrame = CF.new(x, 3, z) end
local function press(name) for i, s in Spots.list do if s.name == name then e:say(RS.Net.Go, i) return end end error(name) end
local function toward(x, z, tx, tz) return math.atan2(-(tx - x), -(tz - z)) end

-- WHAT THERE IS TO SEE
local names = {}
for k, v in serde.decode("json", fs.readFile("assets/ids.json")) do names["rbxassetid://" .. v] = k end
local function pic(t) local ok, v = pcall(function() return t.TextureContent.Uri end) if ok and v then return v end ok, v = pcall(function() return t.Texture end) return ok and v or "" end
local function R(x, n) n = n or 1e4 return math.floor(x * n + 0.5) / n end
local function comps(c) local t = { c:GetComponents() } for i, x in t do t[i] = R(x) end return t end
local function col(c) return { R(c.R), R(c.G), R(c.B) } end
local function size(s) return { R(s.X), R(s.Y), R(s.Z) } end
local REACH = 170
local BODIES = { You = true, Body = true, Still = true, Remainder = true, Blood = true }
local known, parts = {}, {} -- every part that was ever in the scene, and how it was last written down
local function light(p)
	for _, t in p:GetChildren() do
		if t:IsA("Light") then
			local on = e.store(t).Enabled if on == nil then on = t.Enabled end
			local b = e.store(t).Brightness or t.Brightness
			return t, on and b or 0
		end
	end
	return nil, 0
end
local function look(x, z, changed)
	for _, p in e.unwrap(e.workspace):GetDescendants() do
		if not p:IsA("BasePart") or p.ClassName == "Terrain" then continue end
		local one = known[p]
		if one == nil then
			local top = p
			while top.Parent and top.Parent.ClassName ~= "Workspace" do top = top.Parent end
			if BODIES[top.Name] or top:FindFirstChildOfClass("Humanoid") or top:GetAttribute("Familiar") then known[p] = false continue end
			local l = light(p)
			if p.Transparency >= 1 and not l then
				local any = false
				for _, t in p:GetChildren() do if t.ClassName == "Texture" then any = true end end
				if not any then known[p] = false continue end
			end
			local q, h = p.CFrame:PointToObjectSpace(V.new(x, 4, z)), p.Size / 2
			if V.new(math.max(0, math.abs(q.X) - h.X), math.max(0, math.abs(q.Y) - h.Y), math.max(0, math.abs(q.Z) - h.Z)).Magnitude > REACH then continue end
			local r = { name = p.Name, class = p.ClassName, cf = comps(p.CFrame), size = size(p.Size), color = col(p.Color), clear = p.Transparency, glow = p.Material.Name == "Neon", tex = {} }
			for _, t in p:GetChildren() do
				if t.ClassName == "Texture" then table.insert(r.tex, { face = t.Face.Name, name = names[pic(t)] or "", u = t.StudsPerTileU, v = t.StudsPerTileV, color = col(t.Color3), clear = t.Transparency, z = t.ZIndex }) end
			end
			local skin = p.Name == "Ceiling" and p:FindFirstChildOfClass("SurfaceAppearance")
			if skin then table.insert(r.tex, { face = "Bottom", name = "ceiling", u = 14.4, v = 14.4, color = col(skin.Color), clear = 0, z = 0 }) end
			if l then r.light = { kind = l.ClassName, color = col(l.Color), range = l.Range, angle = l.ClassName ~= "PointLight" and l.Angle or 0, face = l.ClassName ~= "PointLight" and l.Face.Name or "" } end
			table.insert(parts, r)
			one = { id = #parts, cf = p.CFrame, clear = p.Transparency, bright = -1, here = true }
			known[p] = one
		end
		if not one then continue end
		one.at = changed.n
		local _, b = light(p)
		local c, o = p.CFrame, one.cf
		if (c.Position - o.Position).Magnitude > 0.004 or (c.LookVector - o.LookVector).Magnitude > 0.002 or (c.UpVector - o.UpVector).Magnitude > 0.002 or math.abs(b - one.bright) > 0.01 or p.Transparency ~= one.clear or not one.here then
			one.cf, one.clear, one.bright, one.here = c, p.Transparency, b, true
			table.insert(changed, { one.id, comps(c), R(p.Transparency), R(b) })
		end
	end
	for p, one in known do if one and one.here and one.at ~= changed.n then one.here = false table.insert(changed, { one.id, comps(one.cf), 1, 0, true }) end end
end
-- everybody there is, the way their joints hold them
local function people()
	local out = {}
	for _, m in e.workspace:GetChildren() do
		if not m:IsA("Model") or not m:FindFirstChild("Torso") or m.Name == "You" then continue end
		if m.Name == "Body" and not (m:FindFirstChildOfClass("Humanoid") and m.HumanoidRootPart.Anchored) then continue end -- (your own arms)
		local raw, at = e.unwrap(m), {}
		for _ = 1, 2 do
			for _, j in raw:GetDescendants() do
				if not j:IsA("Motor6D") or j.Enabled == false or not j.Part0 or not j.Part1 then continue end
				local from = at[j.Part0] or j.Part0.Name == "HumanoidRootPart" and j.Part0.CFrame
				if from then at[j.Part1] = from * j.C0 * (e.store(j).turn or CF.new()) * j.C1:Inverse() end
			end
		end
		local who = { name = m.Name, mine = m == e.player.Character, parts = {} }
		for _, p in m:GetChildren() do if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then table.insert(who.parts, { p.Name, comps(at[e.unwrap(p)] or p.CFrame), size(p.Size) }) end end
		table.insert(out, who)
	end
	return out
end
local his, its = {}, Seen.state()
for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do if b:IsA("Bone") then table.insert(his, b) end end

-- WHAT THERE IS TO HEAR: every sound that is on, with how loud it is all along
local QUIET = { Hum = true, Buzz = true, Laps = true, Drip = true, Motor = true }
local heard, tracks = {}, {}
e.heard = function(_, i) heard[i] = true end
local function loud(i)
	local v, g = e.store(i).Volume or i.Volume, i.SoundGroup
	while g and g:IsA("SoundGroup") do
		if g.Name ~= "Monsters" and g.Name ~= "Footsteps" and g.Name ~= "Everything" then v *= g.Volume end
		g = g.Parent
	end
	-- and how far off it is
	local on = i.Parent
	local at = on and (on:IsA("Attachment") and e.GET.Attachment.WorldCFrame(on).Position or on:IsA("BasePart") and on.CFrame.Position)
	if at then
		local d, near, far = (at - e.camera.CFrame.Position).Magnitude, i.RollOffMinDistance, i.RollOffMaxDistance
		if d > near then v *= near / d * (1 - math.clamp((d - near) / math.max(1, far - near), 0, 1) ^ 2) end
	end
	return v
end
local function listen(t)
	for i in heard do
		if QUIET[i.Name] then continue end
		local on, at, v = e.GET.Sound.IsPlaying(i), e.GET.Sound.TimePosition(i), loud(i)
		local k = tracks[i]
		local rate = e.GET.Sound.PlaybackSpeed(i)
		if k and (not on or v < 0.004 or math.abs(at - (k.last + rate * (t - k.seen))) > 0.06 and not (i.Looped and at < k.last)) then k.stop, tracks[i], k = t, nil, nil end
		if on and v >= 0.004 and not k then
			k = { id = tonumber(i.SoundId:match("%d+")), name = i.Name, from = R(at), t = R(t), rate = rate, loop = i.Looped, keys = {} }
			tracks[i] = k
			table.insert(heard.all, k)
		end
		if k then k.last, k.seen = at, t table.insert(k.keys, { R(t), R(v) }) end
	end
end

-- THE STAGE
local puppet = nil -- who decides what he does
local him
Roam_.step = function(_, h, now) him = h if puppet then puppet(h, now) end return false end
Brain.update = function() end
-- the Familiar.  act(self, now, dt): what it does, while it is being filmed
local actor = nil
do
	local update = Fam.update
	Fam.update = function(self, now, dt, people_, he)
		if actor and self.mode ~= "none" then
			for _, p in people_ do if p.id == e.player.UserId then self.who = p.id end end
			actor(self, now, dt)
		else update(self, now, dt, people_, he) end
	end
end
e.METHODS.Players.GetFriendsAsync = function()
	return { IsFinished = true, GetCurrentPage = function() return { { Id = 77, Username = "old_friend", DisplayName = "Old friend" } } end, AdvanceToNextPageAsync = function() end }
end
local real = Still.update
Still.update = function(self, now, dt, people_) if self.film then self.film(self, now, dt) else real(self, now, dt, people_) end end
-- he goes along a way.  plan: { seconds, mode }...
local function walks(way, plan, yaw)
	local k, stop, start, last = 0, nil, nil, nil
	return function(h, now)
		if not start then
			start, last, k = now, now, 1
			h.x, h.z, h.yaw = way[1][1], way[1][2], yaw or toward(way[1][1], way[1][2], way[2][1], way[2][2])
			h.way, h.step = way, 2
			h:enter(plan[1][2], now, "film", plan[1][3], 1)
			return
		end
		local dt = now - last
		last = now
		if plan[k + 1] and now >= start + plan[k + 1][1] then
			local to = plan[k + 1][2]
			if (to == "halt" or to == "rest") and not stop then stop = h.since + Beat.nextStop(h.mode, now - h.since, h.from) end
			if now >= (stop or now) then k += 1 if to == "halt" or to == "rest" or to == "stand" then h:enter(to, stop or now, "film") else h:gait(to, now, "film") end stop = nil end
		end
		if h.mode == "halt" or h.mode == "rest" then local far = Beat.settles(h.mode, now - h.since, dt) h.x, h.z = h.x - math.sin(h.yaw) * far, h.z - math.cos(h.yaw) * far
		elseif h.mode ~= "stand" then h:go(h.mode, now, dt, math.rad(h.mode == "run" and 145 or h.mode == "prowl" and 200 or 90), h.mode == "run" and 0.1 or 0.2) end
	end
end
local shots = {}
-- act(t, dt): once a frame.  The first `lead` seconds are not on the tape
local function film(seconds, lead, act, more)
	known, parts, tracks, heard = {}, {}, {}, { all = {} }
	local heard_ = heard
	heard = setmetatable({}, { __index = function(_, k) return k == "all" and heard_.all or nil end })
	local frames, every = {}, 60 / FPS
	local n = math.floor((lead + seconds) * 60 + 0.5)
	for i = 1, n do
		local t = i / 60 - lead
		if act then act(t, 1 / 60) end
		e:frame(1 / 60)
		if t > 0 then listen(t) end
		if t > 0 and (i - math.floor(lead * 60 + 0.5)) % every == 1 then
			local eye = e.camera.CFrame.Position
			local f = { t = R(t), cam = comps(e.camera.CFrame), fov = R(e.camera.FieldOfView), changed = { n = #frames }, over = R(Light.ExposureCompensation), ambient = col(Light.Ambient), fog = col(Light.FogColor), gone = R(Light.FogEnd) }
			look(eye.X, eye.Z, f.changed)
			f.changed.n = nil
			local h = Him.root.Position
			if (h.X - eye.X) ^ 2 + (h.Z - eye.Z) ^ 2 < 200 ^ 2 then f.him = {} for _, b in his do f.him[b.Name] = comps(e.GET.Attachment.WorldCFrame(b)) end end
			if (Seen.x - eye.X) ^ 2 + (Seen.z - eye.Z) ^ 2 < 200 ^ 2 then f.still = { root = comps(its.root.CFrame), bones = {} } for k, b in its.bones do f.still.bones[k] = comps(b.Transform) end end
			if more then f.people, f.grown = people(), R(Show.grown) end
			table.insert(frames, f)
		end
	end
	for _, k in heard.all do k.stop = k.stop or R(seconds) k.last, k.seen = nil, nil end
	table.insert(shots, { seconds = seconds, parts = parts, frames = frames, sounds = heard.all })
	print(string.format("%s: %d frames, %d parts, %d sounds", SCENE, #frames, #parts, #heard.all))
end
local function steady(seconds) for _ = 1, seconds * 60 do e:frame(1 / 60) end end
-- held by somebody who is frightened: it follows, a little late, and never quite keeps still
local function hand(slow, high)
	local px, pz, py
	return function(t, x, z, y)
		local p = e.camera.CFrame.Position
		if not px then px, pz, py = x, z, y or high or 6.5 end
		px += (x - px) * slow pz += (z - pz) * slow py += ((y or high or 6.5) - py) * slow
		local dx, dz = px - p.X, pz - p.Z
		e.me.yaw = math.atan2(-dx, -dz) + 0.016 * math.noise(t * 0.8, 3) + 0.01 * math.noise(t * 2.1, 9)
		e.me.pitch = math.atan2(py - p.Y, math.max(4, math.sqrt(dx * dx + dz * dz))) + 0.014 * math.noise(t * 0.9, 17)
	end
end

-- PLACES
-- a straight hallway: from x, z, which way, and how long.  lit, dry, and nothing in it
local function hallway(long, pick)
	local best, out = -1, nil
	for i = 14, 106 do for j = 14, 106 do
		local s = Place.spot(i, j)
		if Place.wet(s[1], s[2]) or Office.inside(s[1], s[2]) or not Place.clear(s[1], s[2], s[1], s[2], 2.2) then continue end
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local r = Place.reach(s[1], s[2], d[1], d[2], 200)
			local tx, tz = s[1] + d[1] * long, s[2] + d[2] * long
			if r < long + 6 or not Place.clear(s[1], s[2], tx, tz, 1.6) then continue end
			-- narrow: walls close by on both sides, all along
			local near, lit = 0, 0
			for k = 0, 6 do
				local x, z = s[1] + d[1] * long * k / 6, s[2] + d[2] * long * k / 6
				near += math.min(30, Place.reach(x, z, d[2], d[1], 30)) + math.min(30, Place.reach(x, z, -d[2], -d[1], 30))
				lit += Power.level(x, z)
			end
			local v = -near / 7 + math.min(lit / 7, 0.7) * 40 + (pick and pick(s[1], s[2], d, long) or 0)
			if not out or v > best then best, out = v, { s[1], s[2], d[1], d[2], r, v } end
		end
	end end
	print(string.format("hallway at %.0f %.0f, %d %d, %.0f long, %.1f", table.unpack(out)))
	return table.unpack(out)
end

local SCENES = {}
-- REMAINDER
-- he stands at the far end with his back to you.  The lens goes in.  His head comes round, and he is on his way
function SCENES.r1()
	local x, z, dx, dz = hallway(66)
	local hx, hz = x + dx * 58, z + dz * 58
	put(x, z) e.me.yaw = toward(x, z, hx, hz) steady(3)
	local go
	puppet = function(h, now)
		if h.x ~= hx and not go then h.x, h.z, h.yaw = hx, hz, e.me.yaw + 0.35 h:enter("stand", now, "film") end
		if go and now >= go then go = math.huge puppet = walks({ { hx, hz }, { x - dx * 4, z - dz * 4 } }, { { 0, "run" } }, nil) puppet(h, now) end
	end
	steady(2)
	local cam, told = hand(0.1, 6.6), false
	film(8.2, 0.6, function(t)
		cam(t, Him.root.Position.X, Him.root.Position.Z, 5.6)
		if t > 1.3 and not Zoom.on and t < 2 then Zoom.set(true) end
		if t > 5.2 and not told then told = true him.who = e.player.UserId him:enter("stand", e.now, "film") him.who = e.player.UserId end
		if t > 6.1 and not go then him.who = e.player.UserId go = e.now end
		if t > 6.5 then Zoom.set(false) end
	end)
end
-- the power is out, and so is your light.  He comes right up to you, looks for somebody, doesn't see anybody, and walks on past you
function SCENES.r2()
	-- somewhere wide, so there is room beside you
	local best, x, z, dx, dz, px, pz = -1, 0, 0, 0, 0, 0, 0
	for i = 14, 106 do for j = 14, 106 do
		local s = Place.spot(i, j)
		if Place.wet(s[1], s[2]) or Office.inside(s[1], s[2]) then continue end
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local far = math.min(60, Place.reach(s[1], s[2], d[1], d[2], 60))
			if far < 34 or far < best then continue end
			for side = -1, 1, 2 do
				local qx, qz = -d[2] * side, d[1] * side
				if Place.clear(s[1] + d[1] * far * 0.9, s[2] + d[2] * far * 0.9, s[1] + d[1] * 8 + qx * 2, s[2] + d[2] * 8 + qz * 2, 2) and Place.clear(s[1] + d[1] * 8 + qx * 2, s[2] + d[2] * 8 + qz * 2, s[1] - d[1] * 8 + qx * 8, s[2] - d[2] * 8 + qz * 8, 2) then
					best, x, z, dx, dz, px, pz = far, s[1], s[2], d[1], d[2], qx, qz
				end
			end
		end
	end end
	print("dark at", x, z, dx, dz, best)
	local from = math.min(best * 0.9, 37)
	put(x, z) e.me.yaw = toward(0, 0, dx, dz) steady(1)
	press("Blackout here") steady(4)
	e:key("C", true) e:key("C", false) steady(1)
	local ax, az = x + dx * 8 + px * 2, z + dz * 8 + pz * 2
	puppet = walks({ { x + dx * from, z + dz * from }, { ax, az }, { x - dx * 9 + px * 8, z - dz * 9 + pz * 8 } }, { { 0, "prowl" }, { (from - 12) / 14.1, "halt" }, { (from - 12) / 14.1 + 4, "walk" } })
	local cam = hand(0.07, 5)
	film(8.4, 0.2, function(t) cam(t, Him.root.Position.X, Him.root.Position.Z, 5.6) end)
	e:key("C", true) e:key("C", false)
end
-- a shut door, and it doesn't help
function SCENES.r3()
	local pick, best = nil, -1
	for px = 1, 8 do for pz = 1, 8 do for _, w in Rooms.at(px, pz).walls do
		if type(w.door) ~= "number" or w.lock then continue end
		local d = Doors.get(w.door)
		local cx, cz, nx, nz = Doors.at(d)
		for _, s in { 1, -1 } do
			local a, b = Place.reach(cx + nx * s * 1.2, cz + nz * s * 1.2, nx * s, nz * s, 60), Place.reach(cx - nx * s * 1.2, cz - nz * s * 1.2, -nx * s, -nz * s, 60)
			local lit = Power.level(cx + nx * s * 10, cz + nz * s * 10)
			if Place.wet(cx + nx * s * 6, cz + nz * s * 6) or Place.wet(cx - nx * s * 6, cz - nz * s * 6) or lit < 0.5 then continue end
			local v = math.min(a, 32) + math.min(b, 30)
			if v > best then best, pick = v, { cx, cz, nx * s, nz * s, a, b, w.door } end
		end
	end end end
	print("door", best, table.unpack(pick))
	local cx, cz, nx, nz, a, b, id = table.unpack(pick)
	local far = math.min(a - 1, 20)
	Doors.set(id, 0) e.cx = "server" e:require(Shared.Doors, "server").set(id, 0, 0) e.cx = nil
	put(cx + nx * far, cz + nz * far) e.me.yaw = toward(cx + nx, cz + nz, cx, cz) steady(3)
	local from = math.min(b - 1, 36)
	local done, run = false, nil
	film(4.6, 0.6, (function()
		local cam = hand(0.12, 4.8)
		return function(t)
			local hx, hz = Him.root.Position.X, Him.root.Position.Z
			local out = (hx - cx) * nx + (hz - cz) * nz
			if t > 2.4 and not run then run = true puppet = walks({ { cx - nx * from, cz - nz * from }, { cx + nx * (far + 3), cz + nz * (far + 3) } }, { { 0, "run" } }) end
			if run and not done and t > 2.6 and out > -2.2 and out < 30 then done = true e.cx = "server" e:require(Shared.Doors, "server").set(id, Doors.GONE * Doors.side(Doors.get(id), cx + nx, cz + nz), 0) e.cx = nil end
			cam(t, done and hx or cx, done and hz or cz, done and 6.4 or 4.3)
		end
	end)())
end
-- a crawl space: he comes up to the hole, and that is as far as he gets
function SCENES.r4()
	local best, n = -1, nil
	for px = 0, 9 do for pz = 0, 9 do Rooms.at(px, pz) end end
	for _, b in Nooks.all do
		local d = b.door_
		local r = Place.reach(d[1] + d[3] * 2, d[2] + d[4] * 2, d[3], d[4], 60)
		local lit = Power.level(d[1] + d[3] * 8, d[2] + d[4] * 8)
		local v = math.min(r, 34) + lit * 20
		if not Office.inside(d[1], d[2]) and v > best then best, n = v, b end
	end
	local d = n.door_
	local ex, ez = d[1] - d[3] * 6.4, d[2] - d[4] * 6.4
	print("nook", best, d[1], d[2])
	e:key("C", true) e:key("C", false) put(ex, ez) e.me.yaw = toward(ex, ez, d[1], d[2]) steady(3)
	local r = math.min(Place.reach(d[1] + d[3] * 2, d[2] + d[4] * 2, d[3], d[4], 60) - 2, 32)
	local sx, sz = d[1] + d[3] * 3.8, d[2] + d[4] * 3.8
	local px, pz = -d[4], d[3]
	puppet = walks({ { d[1] + d[3] * r, d[2] + d[4] * r }, { sx, sz } }, { { 0, "run" }, { (r - 3.8) / 24.5 - 0.1, "rest" } })
	local cam, left = hand(0.06, 2.6), false
	film(7.6, 0.2, function(t)
		cam(t, sx, sz, t > 2.2 and 3.6 or 2.9)
		if t > 5 and not left then left = true puppet = walks({ { him.x, him.z }, { him.x + px * 9 + d[3] * 3, him.z + pz * 9 + d[4] * 3 }, { him.x + px * 26 + d[3] * 5, him.z + pz * 26 + d[4] * 5 } }, { { 0, "walk" } }) end
	end)
end
-- THE STILL LIFE
local function hall() -- the long one
	local X, Z0, Z1 = 1402, 24, 148
	while not Place.clear(X, Z0, X, Z0, 2.2) or not Place.clear(X, Z0, X, Z1, 1) do Z0 += 1 end
	return X, Z0, Z1
end
-- far away at the end of a hallway somebody stands and smiles.  Nothing happens, until the lens goes in
function SCENES.s1()
	local X, Z0, Z1 = hall()
	Still.show = function(self, now) self.x, self.z, self.yaw, self.dir, self.speed = X, Z0, math.pi, math.pi, 0 self.till, self.calm = now + 90, now self:enter("stand", now, "film") return X, Z1, 0 end
	steady(2) press("Still Life, far away") steady(3)
	local cam = hand(0.08, 6.2)
	e.me.yaw = 0.5
	film(11.9, 1, function(t)
		if t < 2.2 then cam(t, X - 30 + 14 * math.max(t, 0), Z0, 5) else cam(t, Seen.x, Seen.z, 6.4) end
		if t > 4.2 and t < 4.4 then Zoom.set(true) end
		if Seen.mode == "run" and Seen.far < 70 then Zoom.set(false) end
		if Seen.mode == "run" and Seen.far < 34 then put(X, math.min(Z1, root().CFrame.Position.Z + 0.1)) end
	end)
end
-- you are out of the office: he stops in the doorway
function SCENES.s2()
	local w, best = nil, -1
	for _, q in Office.ways do
		local a, b = Place.reach(q[1] + q[3] * 3, q[2] + q[4] * 3, q[3], q[4], 60), Place.reach(q[1] - q[3] * 3, q[2] - q[4] * 3, -q[3], -q[4], 80)
		local v = math.min(a, 34) + math.min(b, 46)
		if v > best then best, w = v, { q[1], q[2], q[3], q[4], a, b } end
	end
	print("way out", best, table.unpack(w))
	local far = math.min(w[5] + 1, 12)
	local from = math.min(w[6], 44)
	local still
	local real_ = Still.update
	Still.update = function(self, now, dt, ...)
		still = self
		real_(self, now, dt, ...)
		if self.mode == "edge" then
			-- right up to it
			local tx, tz = w[1] - w[3] * 5, w[2] - w[4] * 5
			local d = math.sqrt((tx - self.x) ^ 2 + (tz - self.z) ^ 2)
			local step = math.min(d, (4 + d * 1.1) * dt)
			if d > 0.05 then self.x += (tx - self.x) / d * step self.z += (tz - self.z) / d * step end
			self.yaw, self.dir, self.speed = toward(0, 0, w[3], w[4]), toward(0, 0, w[3], w[4]), d > 0.3 and step / dt or 0
			self.edge = 0
		end
	end
	put(w[1] - w[3] * 9, w[2] - w[4] * 9) e.me.yaw = toward(0, 0, -w[3], -w[4]) steady(6)
	still.x, still.z, still.yaw, still.dir = w[1] - w[3] * from, w[2] - w[4] * from, toward(0, 0, w[3], w[4]), toward(0, 0, w[3], w[4])
	still:enter("stand", e.now, "film") still.till, still.calm = e.now + 90, 0
	steady(0.4) e:require(server.Still, "server")
	still:wake(e.player.UserId, e.now, "film")
	local cam, at, off = hand(0.14, 6), -9, false
	film(8.2, 0.6, function(t)
		-- backwards, out of the door, looking at him
		off = off or (still.x - w[1]) ^ 2 + (still.z - w[2]) ^ 2 < 29 ^ 2
		if off then at = math.min(far, at + 21 / 60) end
		put(w[1] + w[3] * at, w[2] + w[4] * at)
		cam(t, Seen.x, Seen.z, 6.3)
	end)
end
-- he has lost you and looks for you: he comes up the corridor, stops, looks about, and goes back
function SCENES.s3()
	local cx, z0 = Office.x + 186, Office.z
	local ex, ez = cx + 2.5, z0 + 236
	put(ex, ez) e:key("C", true) e:key("C", false)
	print("clear", Place.clear(ex, ez, cx, z0 + 128), Power.level(cx, z0 + 176), Power.level(cx, z0 + 150))
	local still
	local u = 0
	Still.update = function(self, now, dt)
		if still ~= self then still = self self.x, self.z, self.yaw, self.dir = cx, z0 + 140, math.pi, math.pi self:enter("seek", now, "film") end
		u += dt
		local speed = u < 4.6 and 9 or u < 6.1 and 0 or 7
		self.speed += (speed - self.speed) * (1 - math.exp(-dt * 7))
		local want = u < 6.1 and math.pi or 0
		self.yaw += ((want - self.yaw + math.pi) % (2 * math.pi) - math.pi) * (1 - math.exp(-dt * 3.4)) self.dir = self.yaw
		self.z += -math.cos(self.yaw) * self.speed * dt
	end
	e.me.yaw = toward(ex, ez, cx, z0 + 150) steady(1.5) u = 0 still.z = z0 + 140
	local cam = hand(0.07, 6)
	film(8, 0.1, function(t)
		cam(t, Seen.x, Seen.z, 5.8)
		if t > 0.6 and t < 0.8 then Zoom.set(true) end
	end)
	Still.update = real
end
-- THE FAMILIAR
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
-- it is here, at x, z, and does what act says
local function guest(x, z, yaw, act)
	actor = function(self, now, dt) self.x, self.z, self.yaw, self.pitch, self.speed, self.low, self.torch = x, z, yaw, 0, 0, false, false end
	local cx, cz = root().CFrame.Position.X, root().CFrame.Position.Z
	press("Familiar, now")
	for _ = 1, 60 do steady(0.5) if Show.mode == "here" then break end end
	assert(Show.mode == "here", "it didn't come")
	put(cx, cz) steady(1)
	local t0
	actor = function(self, now, dt) t0 = t0 or now act(self, now - t0, dt, now) end
end
-- it walks a little, at that speed, and turns into it
local function goes(self, dt, x, z, speed, rate)
	local dx, dz = x - self.x, z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.05 then self.speed = 0 return true end
	self.yaw += wrap(math.atan2(-dx, -dz) - self.yaw) * (1 - math.exp(-dt * (rate or 7)))
	local far = math.min(d, speed * dt)
	self.x += dx / d * far self.z += dz / d * far self.speed = speed
	return d - far < 0.05
end
local function faces(self, dt, x, z, rate) self.yaw += wrap(math.atan2(-(x - self.x), -(z - self.z)) - self.yaw) * (1 - math.exp(-dt * (rate or 7))) end
-- somebody you know.  They come up to you, crouch and crouch again, and their light goes on and off
function SCENES.f1()
	local x, z, dx, dz = hallway(50)
	local nx, nz = dz, dx
	put(x, z) e.me.yaw = toward(x, z, x + dx * 30, z + dz * 30) steady(2)
	guest(x + dx * 40, z + dz * 40, toward(x + dx, z + dz, x, z), function(self, t, dt)
		self.torch = t < 3 or (t > 5.1 and math.floor((t - 5.1) / 0.17) % 2 == 0 and t < 6.5)
		if t < 3 then goes(self, dt, x + dx * 13 + nx * 1.2, z + dz * 13 + nz * 1.2, 12)
		else self.speed = 0 faces(self, dt, x, z, 6) end
		self.low = t > 3.3 and t < 5 and math.floor((t - 3.3) / 0.28) % 2 == 0
		self.pitch = 0.05 + 0.05 * math.noise(t * 0.9, 4)
	end)
	local cam = hand(0.1, 4.9)
	film(6.9, 0, function(t) cam(t, Show.x, Show.z, 4.9) end, true)
end
-- it stands with its back to you, and when you come near it turns round and grows
function SCENES.f2()
	local x, z, dx, dz = hallway(66)
	local bx, bz = x + dx * 34, z + dz * 34
	put(x, z) e.me.yaw = toward(x, z, bx, bz) steady(2)
	guest(bx, bz, toward(x, z, bx, bz), function(self, t, dt, now)
		self.torch = false
		if t < 3 then self.speed = 0 return end
		if t < 5 then self.speed = 0 faces(self, dt, x, z, 3.2) return end
		if self.mode == "here" then self:enter("turn", now) end
		if self.mode == "turn" and now - self.since > Tall.TURN + 0.35 then self:enter("chase", now) end
		if self.mode == "chase" then goes(self, dt, x + dx * 3, z + dz * 3, Tall.RUN, 9) else faces(self, dt, x, z, 9) end
	end)
	local cam, at = hand(0.1, 5), 0
	film(5 + Tall.TURN + 1.75, 0, function(t)
		at = math.min(10, math.max(0, t - 0.3) * 4)
		if t > 5.8 then at = 10 end
		put(x + dx * at, z + dz * at)
		cam(t, Show.x, Show.z, 5 + 2.4 * Show.grown)
	end, true)
end
-- and you are in a crawl space, and it isn't
function SCENES.f3()
	local best, n = -1, nil
	for px = 0, 9 do for pz = 0, 9 do Rooms.at(px, pz) end end
	for _, b in Nooks.all do
		local d = b.door_
		local v = math.min(Place.reach(d[1] + d[3] * 2, d[2] + d[4] * 2, d[3], d[4], 60), 34) + Power.level(d[1] + d[3] * 8, d[2] + d[4] * 8) * 20
		if not Office.inside(d[1], d[2]) and v > best then best, n = v, b end
	end
	local d = n.door_
	local ex, ez = d[1] - d[3] * 7, d[2] - d[4] * 7
	local fx, fz = d[1] + d[3] * 2.7, d[2] + d[4] * 2.7
	local r = math.min(Place.reach(d[1] + d[3] * 2, d[2] + d[4] * 2, d[3], d[4], 60) - 2, 26)
	e:key("C", true) e:key("C", false) put(ex, ez) e.me.yaw = toward(ex, ez, d[1], d[2]) steady(2)
	guest(d[1] + d[3] * r, d[2] + d[4] * r, toward(0, 0, -d[3], -d[4]), function(self, t, dt, now)
		if self.mode == "here" then self:enter("turn", now) end
		if self.mode == "turn" and t > 1.2 then self:enter("chase", now) end
		if t < 1.2 then return end
		if goes(self, dt, fx, fz, Tall.RUN, 9) then self.speed = 0 faces(self, dt, ex, ez, 9) end
		self.low = (fx - self.x) ^ 2 + (fz - self.z) ^ 2 < 1 and t > 1.5 + r / Tall.RUN and t < 7.2
	end)
	local cam = hand(0.07, 2.7)
	film(7.9, 0.9, function(t) cam(t, fx, fz, 2.7) end, true)
end
SCENES[SCENE]()
fs.writeFile(OUT, serde.encode("json", { scene = SCENE, fps = FPS, shots = shots }))
local n = 0 for k, v in e.faults do n += 1 if n < 6 then print("fault", k, v) end end
print("faults", n)
