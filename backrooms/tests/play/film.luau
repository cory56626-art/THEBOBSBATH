-- plays a death and writes down everything the camera saw, so tools outside the game can make a clip of it (tests/play/film.py).
-- PLACE=game.rbxl lune run tests/play/film.luau rip|snap own|other OUT.json [FPS] [SEED]   rip: Remainder, snap: the Familiar.  own: you, other: somebody else, and you look on
local process, serde, fs, roblox = require("@lune/process"), require("@lune/serde"), require("@lune/fs"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local KIND, VIEW, OUT, FPS, SEED = process.args[1], process.args[2], process.args[3], tonumber(process.args[4] or "30"), tonumber(process.args[5] or "1")
math.randomseed(SEED)
local FAR = 11.5 -- studs from somebody else's eyes to where it happens
local RUNUP, TAIL = 1.3, VIEW == "other" and 6.2 or 4
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam) Roam.QUIETEST, Roam.QUIET = 900, 901 end })
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Fam = e:require(server.Familiar, "server")
local Shared = RS.Shared
local Place = e:require(Shared.Place, "client")
local Him, Show, Ears = e:require(e.client.Him, "client"), e:require(e.client.Familiar, "client"), e:require(e.client.Ears, "client")
local Spots, Power = e:require(server.Spots, "server"), e:require(Shared.Power, "client")
e.METHODS.Players.GetFriendsAsync = function() return { IsFinished = true, GetCurrentPage = function() return { { Id = 77, Username = "old_friend", DisplayName = "Old friend" } } end, AdvanceToNextPageAsync = function() end } end
local fam_
do local new = Fam.update Fam.update = function(self, ...) fam_ = self return new(self, ...) end end
Spots.may = function() return true end
local pick, him
for i, s in Spots.list do if s.friend and not s.turns then pick = i elseif s.him then him = him or i end end
local function press(i) e:say(RS.Net.Go, i) end
local function root(p) local c = (p or e.player).Character return c and e.unwrap(c):FindFirstChild("HumanoidRootPart") end
local function look(x, z, pitch) local r = root() if not r then return end local p = r.CFrame.Position e.me.yaw, e.me.pitch = math.atan2(-(x - p.X), -(z - p.Z)), pitch or 0.06 end

local names = {}
for k, v in serde.decode("json", fs.readFile("assets/ids.json")) do names["rbxassetid://" .. v] = k end
local function pic(t) local ok, v = pcall(function() return t.TextureContent.Uri end) if ok and v then return v end ok, v = pcall(function() return t.Texture end) return ok and v or "" end
local function comps(c) return { c:GetComponents() } end
local function col(c) return { c.R, c.G, c.B } end
local function size(s) return { s.X, s.Y, s.Z } end
-- the rooms, as they are at that moment
local function rooms(x, z)
	local out = {}
	for _, p in e.unwrap(e.workspace):GetDescendants() do
		if not p:IsA("BasePart") or p.ClassName == "Terrain" or p:FindFirstAncestorOfClass("Model") and p:FindFirstAncestorOfClass("Model").Name ~= "Walls" and p:FindFirstAncestor("Rooms") == nil then continue end
		if not p:FindFirstAncestor("Rooms") or p.Transparency >= 1 and not p:FindFirstChild("Glow") then continue end
		local c = p.CFrame
		local q = c:PointToObjectSpace(V.new(x, 4, z))
		local h = p.Size / 2
		local d = V.new(math.max(0, math.abs(q.X) - h.X), math.max(0, math.abs(q.Y) - h.Y), math.max(0, math.abs(q.Z) - h.Z)).Magnitude
		if d > 62 then continue end
		local r = { name = p.Name, class = p.ClassName, cf = comps(c), size = size(p.Size), color = col(p.Color), clear = p.Transparency, tex = {} }
		for _, t in p:GetChildren() do
			if t.ClassName == "Texture" then table.insert(r.tex, { face = t.Face.Name, name = names[pic(t)] or "", u = t.StudsPerTileU, v = t.StudsPerTileV, color = col(t.Color3), clear = t.Transparency, z = t.ZIndex })
			elseif t:IsA("Light") then r.light = { kind = t.ClassName, color = col(t.Color), bright = e.store(t).Brightness or t.Brightness, range = t.Range } end
		end
		table.insert(out, r)
	end
	return out
end
local cam_ -- somebody else's eyes
local function shoot(age)
	local f = { age = age, cam = cam_ or comps(e.camera.CFrame), fov = cam_ and 70 or e.camera.FieldOfView, people = {}, blood = {} }
	if KIND == "rip" then
		f.bones = {}
		for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do
			if b:IsA("Bone") then f.bones[b.Name] = comps(e.GET.Attachment.WorldCFrame(b)) end
		end
	end
	local s = Ears.state()
	f.sound = { run = s.run.IsPlaying and s.run.TimePosition or -1, scream = s.scream.IsPlaying and s.scream.TimePosition or -1 }
	for _, m in e.workspace:GetChildren() do
		if m.Name == "Blood" then
			for _, p in m:GetChildren() do if p.Transparency < 1 then table.insert(f.blood, { comps(p.CFrame), size(p.Size) }) end end
		elseif m:IsA("Model") and m:FindFirstChild("Torso") then
			local who = { name = m.Name, mine = VIEW == "own" and m == e.player.Character, tall = m:GetAttribute("Light") ~= nil, parts = {} }
			-- the ones that hang on their joints: where those put them
			local raw, at = e.unwrap(m), {}
			for _ = 1, 2 do
				for _, j in raw:GetDescendants() do
					if not j:IsA("Motor6D") or j.Enabled == false or not j.Part0 or not j.Part1 then continue end
					local from = at[j.Part0] or j.Part0.Name == "HumanoidRootPart" and j.Part0.CFrame
					if from then at[j.Part1] = from * j.C0 * (e.store(j).turn or CF.new()) * j.C1:Inverse() end
				end
			end
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
					table.insert(who.parts, { p.Name, comps(at[e.unwrap(p)] or p.CFrame), size(p.Size), col(p.Color), (e.store(e.unwrap(p)).ltm or 0) >= 1 or p.Transparency >= 1 })
				end
			end
			table.insert(f.people, who)
		end
	end
	return f
end

-- somewhere with a bit of room, all the way round
local p0, most = nil, -1
for i = 20 + SEED * 3, 110 do
	for j = 20, 110, 9 do
		local s = Place.spot(i, j)
		if Place.wet(s[1], s[2]) or Fam.off(s[1], s[2]) or not Place.clear(s[1], s[2], s[1], s[2], 3) or Power.level(s[1], s[2]) < 0.6 then continue end
		local free = 0
		for a = 0, 330, 30 do free += math.min(16, Place.reach(s[1], s[2], math.cos(math.rad(a)), math.sin(math.rad(a)), 16)) end
		if free > most then most, p0 = free, s end
	end
end
print(string.format("a place with %.0f studs round it at %.0f %.0f", most / 12, p0[1], p0[2]))
root().CFrame = CF.new(p0[1], 3, p0[2])
for _ = 1, 60 do e:frame(1 / 60) end
local other = VIEW == "other"
local away, eye, sees
if other then
	e:join2("Mate")
	for _ = 1, 240 do e:frame(1 / 60) end
	root(e.mate).CFrame = CF.new(p0[1], 3, p0[2])
	-- you yourself are round some corner, where nobody comes for you: the picture is taken from where somebody would stand and look
	for _, s in Place.around(p0[1], p0[2], 26, 60) do if not Place.clear(s[1], s[2], p0[1], p0[2], 0.5) and not Place.wet(s[1], s[2]) then away = s break end end
	root().CFrame = CF.new(away[1], 3, away[2])
	local Brain = e:require(server.Brain, "server")
	local sees_ = Brain.sees
	Brain.sees = function(self, p, now) return p.id ~= e.player.UserId and sees_(self, p, now) end
end
local victim = other and e.mate or e.player
if KIND == "snap" then
	if other then e:say2(RS.Net.Go, pick) else press(pick) end
	for _ = 1, 600 do e:frame(1 / 60) end
	root(victim).CFrame = CF.new(p0[1], 3, p0[2])
	if fam_ then fam_.x, fam_.z = Place.push(p0[1] + 20, p0[2], 1.3) end
else
	for _ = 1, 30 do e:frame(1 / 60) end
	if other then e:say2(RS.Net.Go, him) else press(him) end
	for _ = 1, 20 do e:frame(1 / 60) end
	root(victim).CFrame = CF.new(p0[1], 3, p0[2])
end
local shots, static, t, since, side = {}, nil, 0, nil, nil
local plays = {}
e.heard = function(_, i) table.insert(plays, { at = KIND == "rip" and Him.time or e.now + 1000, id = i.SoundId, name = i.Name, loud = i.Volume, speed = e.GET.Sound.PlaybackSpeed(i), from = e.GET.Sound.TimePosition(i) }) end
local every = math.max(1, math.floor(60 / FPS + 0.5))
for i = 1, 60 * 110 do
	t += 1 / 60
	local n = KIND == "rip" and Him.now or Show.now()
	local hx, hz = Show.x, Show.z
	if KIND == "rip" then hx, hz = Him.root.Position.X, Him.root.Position.Z end
	if KIND == "snap" and not since and fam_ then
		if fam_.mode == "here" or fam_.mode == "stare" then fam_.patience = -99 end
	end
	local r = root()
	if r and not since then
		e.me.move = V.new(0, 0, 0)
		if not other then look(hx, hz) else
			local q = root(e.mate)
			if q then sees = q.CFrame.Position end
			r.CFrame = CF.new(away[1], 3, away[2])
		end
	end
	e:frame(1 / 60)
	local now = KIND == "rip" and Him.time or (e.now + 1000)
	n = KIND == "rip" and Him.now or Show.now()
	if KIND == "rip" and Him.mine then since = since or Him.mine.since elseif n.mode == "catch" and not since then since = n.since + (KIND == "snap" and Show.LATE or 0) end
	if since and not static then static = rooms(p0[1], p0[2]) end
	if other and since and not side then
		-- a clear look at the two of them, from the side they will be at
		local best, p = -1, sees
		for a = 0, 350, 10 do
			local x, z = p.X + math.cos(math.rad(a)) * FAR, p.Z + math.sin(math.rad(a)) * FAR
			if Place.clear(x, z, p.X, p.Z, 0.9) then
				local d = V.new(Him.root.Position.X - p.X, 0, Him.root.Position.Z - p.Z)
				if KIND == "snap" then d = V.new(Show.x - p.X, 0, Show.z - p.Z) end
				d = d.Unit
				local across = 1 - math.abs(d.X * math.cos(math.rad(a)) + d.Z * math.sin(math.rad(a)))
				if across > best then best, side = across, { x, z } end
			end
		end
		print(string.format("looking on from the side: %.2f", best))
	end
	if sees then
		-- held in somebody's hands
		local at = KIND == "rip" and since and Him.root.Position:Lerp(sees, 0.6) or sees
		eye = (eye or at):Lerp(at, 0.08)
		local shake = function(s) return (math.noise(t * 0.7, s) + 0.4 * math.noise(t * 2.3, s + 9)) * 0.03 end
		local to, s1, s2, s3 = V.new(eye.X, KIND == "rip" and 4.4 or 3.6, eye.Z), shake(1), shake(5), shake(11)
		cam_ = function()
			local from = V.new(side[1], 4.6, side[2])
			local d = to - from
			return CF.new(from) * CF.Angles(0, math.atan2(-d.X, -d.Z) + s1, 0) * CF.Angles(math.atan2(d.Y, math.sqrt(d.X ^ 2 + d.Z ^ 2)) + s2, 0, s3)
		end
	end
	if i % every == 0 then
		table.insert(shots, { t = t, now = now, f = shoot(0) })
		if not since and #shots > RUNUP * FPS then table.remove(shots, 1) end
	end
	if since and now - since > TAIL then break end
end
assert(since, "nobody got caught")
local frames = {}
for _, s in shots do s.f.age = s.now - since if type(s.f.cam) == "function" then s.f.cam = comps(s.f.cam()) end table.insert(frames, s.f) end
local heard = {}
for _, p in plays do p.at -= since if p.at > -RUNUP - 0.2 then table.insert(heard, p) end end
fs.writeFile(OUT, serde.encode("json", { kind = KIND, view = VIEW, fps = 60 / every, off = KIND == "rip" and e:require(Shared.Kill, "client").OFF or e:require(Shared.Tall, "client").OFF, sounds = heard, rooms = static, frames = frames }))
local n = 0 for k, v in e.faults do n += 1 print("fault", k, v) end
print(KIND, VIEW, #frames, "frames,", #static, "parts of the rooms, faults", n)
