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
say("rooms up: %s, parts %d, textures %d", tostring(rooms ~= nil), rooms and #rooms.Walls:GetChildren() or 0, (function() local n = 0 for _, d in rooms:GetDescendants() do if d:IsA("Texture") then n += 1 end end return n end)())
local C = SP.StarterPlayerScripts.Client
local Clip = require(RS.Shared.Clip)
local Beat = require(RS.Shared.Beat)
local Place = require(RS.Shared.Place)
local a = os.clock()
for _, n in { "run", "prowl", "walk", "rest", "stand", "halt", "grab" } do Clip.load(n) end
say("clips unpacked in %.0f ms", (os.clock() - a) * 1000)
a = os.clock()
local worst = 0
for i = 1, 60 do
	local p, q = Place.spots[math.random(#Place.spots)], Place.spots[math.random(#Place.spots)]
	local b = os.clock()
	Place.way(p[1], p[2], q[1], q[2])
	worst = math.max(worst, os.clock() - b)
end
say("finding a way: %.1f ms usually, %.1f ms at worst", (os.clock() - a) / 60 * 1000, worst * 1000)
-- his brain on this machine: what does a second of hunting cost?
a = os.clock()
local Brain = require(SSS.Server.Brain)
say("the map in his head took %.0f ms to open", (os.clock() - a) * 1000)
local him = Brain.new(60, 60, 0, 100, Random.new(3))
local cost, most, modes = 0, 0, {}
for i = 1, 60 * 90 do
	local now = 100 + i / 60
	local w = now * 0.12
	local px, pz = Place.push(84 + math.cos(w) * 60, 72 + math.sin(w) * 50, 1)
	local c = os.clock()
	him:update(now, him.mode == "catch" and {} or { { id = 1, x = px, z = pz, speed = 18, vx = 0, vz = 0 } })
	c = os.clock() - c
	cost += c most = math.max(most, c) modes[him.mode] = (modes[him.mode] or 0) + 1
	if i % 600 == 0 then task.wait() end
end
local list = {} for k, v in modes do table.insert(list, k .. " " .. v // 60) end
say("thinking: %.3f ms a frame, %.1f ms at most (90 s: %s)", cost / 5400 * 1000, most * 1000, table.concat(list, ", "))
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
local need = { rooms.Walls:FindFirstChildWhichIsA("BasePart"), rooms.Carpet, rooms.Ceiling, body }
for _, s in all do table.insert(need, s) end
pcall(function() CP:PreloadAsync(need, function(id, status) if status ~= Enum.AssetFetchStatus.Success then table.insert(bad, id .. " " .. status.Name) end end) end)
task.wait(1)
for _, s in all do say("sound %-7s loaded %s, %.3f s", s.Name, tostring(s.IsLoaded), s.TimeLength) end
say("anything that didn't load: %s", #bad == 0 and "nothing" or table.concat(bad, ", "))
for i = 1, 30 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 15 and "run" or "halt", i / 60) end
for i = 1, 30 do Ears.step(1 / 60, Vector3.new(20, 4, 20), 60, 60, i < 15 and "prowl" or "run", i % 15 / 60, 0.4) end
Ears.taken() Ears.drop() Ears.walk(1, 17) Ears.start()
local Eyes = require(C.Eyes)
local cam = Instance.new("Camera")
cam.Parent = workspace
Eyes.before(cam) Eyes.after(cam, 1 / 60, 5, 17, "run", 1.5, 60, 60) Eyes.after(cam, 1 / 60, 5, 17, "prowl", 1.5, 60, 60, 0.3) Eyes.held(cam, { x = 60, z = 60, yaw = 1 }, cam.CFrame, 1.4, 5) Eyes.fallen(cam, { x = 60, z = 60, yaw = 1 }, 0.4)
local Lamps = require(C.Lamps)
Lamps.load(rooms.Lamps)
local eye = Vector3.new(60, 4, 60)
Lamps.step(1, 1 / 60, eye, true)
a = os.clock()
for i = 1, 120 do Lamps.step(1 + i / 60, 1 / 60, eye + Vector3.new(i / 20, 0, 0)) end
say("lamps cost %.2f ms a frame", (os.clock() - a) / 120 * 1000)
local on = 0
for _, d in rooms.Lamps:GetDescendants() do if d:IsA("SurfaceLight") and d.Enabled then on += 1 end end
say("lamps lit near you: %d", on)
body:Destroy()
return table.concat(out, "\n")
