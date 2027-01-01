-- cloud.py run tests/figure.luau VERSION : the Still Life on Roblox's own machines: his body, his movement, his sounds, and what he costs
local RS, SSS, SP = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("StarterPlayer")
local out = {}
local function say(...) table.insert(out, string.format(...)) print(string.format(...)) end
local C = SP.StarterPlayerScripts.Client
local Body, Grip, Assets = require(RS.Shared.Still), require(RS.Shared.Grip), require(RS.Shared.Assets)
local Still = require(C.Still)
local m = RS.Bodies.Still:Clone()
local t0 = os.clock()
local sounds = Still.load(m)
say("loaded in %.0f ms, %d sounds", (os.clock() - t0) * 1000, #sounds)
local root = m:FindFirstChild("RootPart", true)
local wrong = 0
for _, n in Body.bones do if not root:FindFirstChild(n, true) then wrong += 1 say("WRONG no bone %s", n) end end
-- his skeleton here lies exactly where the numbers say
for i, n in Body.bones do
	local b = root:FindFirstChild(n, true) :: Bone
	local p = Body.parent[i]
	local of = b.Parent
	if p > 0 and of.Name ~= Body.bones[p] then wrong += 1 say("WRONG %s hangs on %s", n, of.Name) end
end
for _, p in m:GetDescendants() do
	if p:IsA("MeshPart") then
		local s = p:FindFirstChildOfClass("SurfaceAppearance")
		say("%s: %.1f x %.1f x %.1f, %.1f studs up, skinned %s, picture %s", p.Name, p.Size.X, p.Size.Y, p.Size.Z, p.Position.Y - root.Position.Y, tostring(p.HasSkinnedMesh), s and tostring(s.ColorMapContent.Uri or s.ColorMap):match("%d+") or "none")
		if not p.HasSkinnedMesh or not s then wrong += 1 end
	end
end
-- a whole round of it, sixty times a second, from a cold start
local ear = Vector3.new(1402, 4.5, 148)
local now, all, worst = 1000, 0, 0
local function info(mode, count, more) local q = { mode = mode, since = now, who = 1, from = 0, x = 1402, z = 24, yaw = math.pi, count = count } for k, v in more or {} do q[k] = v end Still.did(q) end
info("stand", 1)
local function run(s, f) for _ = 1, s * 60 do now += 1 / 60 if f then f() end local c = os.clock() Still.step(now, 1 / 60, ear, ear) c = os.clock() - c all += c worst = math.max(worst, c) end end
run(1)
info("run", 2)
local since = now
local z = 24
run(6, function()
	local u = now - since
	z = 24 + Body.dist(u)
	local b = buffer.create(20) buffer.writef64(b, 0, now) buffer.writef32(b, 8, 1402) buffer.writef32(b, 12, z) buffer.writef32(b, 16, math.pi)
	Still.where(b)
end)
say("standing and running: %.3f ms a frame, %.2f at most; he is at %.0f, %.1f studs a second, screaming %.1f", all / 420 * 1000, worst * 1000, root.Position.Z, Still.speed, Still.scream)
local feet = math.huge
for _, n in { "LeftFoot", "BackFoot" } do feet = math.min(feet, (root:FindFirstChild(n, true) :: Bone).TransformedWorldCFrame.Position.Y) end
say("his lowest foot is %.2f studs up, his head %.2f", feet, (root:FindFirstChild("Head", true) :: Bone).TransformedWorldCFrame.Position.Y)
all, worst = 0, 0
local x, zz, yaw = Grip.spot(1402, 148, 1402, z)
info("catch", 3, { at = { px = 1402, pz = 148, x = x, z = zz, yaw = yaw, round = Grip.round(x, zz, yaw) } })
local cam = Instance.new("Camera")
local a = os.clock()
run(4, function() Still.film(cam, { x = x, z = zz, yaw = yaw, round = 2.4 }, CFrame.new(ear), now - since - 6, now % 1000) end)
say("the end: %.3f ms a frame, %.2f at most", all / 240 * 1000, worst * 1000)
-- every one of his sounds is there
local CP = game:GetService("ContentProvider")
local bad = {}
CP:PreloadAsync(sounds, function(id, status) if status ~= Enum.AssetFetchStatus.Success then bad[id] = status.Name end end)
local n = 0
for id, s in bad do n += 1 say("%s: %s", id, s) end
say("sounds and pictures that didn't load: %d", n)
-- and his brain
local Server = require(SSS.Server.Still)
t0 = os.clock()
Server.spots()
say("looking for the places to stand in: %.0f ms, %d of them", (os.clock() - t0) * 1000, #Server.spots())
local b = Server.new(Random.new(3), 0)
local p = { id = 1, x = 1402, z = 148, speed = 0, yaw = 0, torch = false, low = false, wet = true, vx = 0, vz = 0 }
all, worst = 0, 0
b.x, b.z = 1402, 24
b.calm = 0
b:wake(1, 10, "test")
local frames = 0
for i = 1, 60 * 20 do
	local t = 10 + i / 60
	-- up and down the hall
	p.vz = math.sin(i / 90) * 20 p.z = math.clamp(p.z + p.vz / 60, 60, 240)
	local c = os.clock() b:update(t, 1 / 60, { p }) c = os.clock() - c all += c worst = math.max(worst, c) frames += 1
end
say("his brain: %.3f ms a tick, %.1f at most (%s: %s)", all / frames * 1000, worst * 1000, b.mode, b.why)
say("wrong %d", wrong)
return table.concat(out, "\n")
