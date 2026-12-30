-- cloud.py run tests/water.luau VERSION : the pool rooms on Roblox's own machines.  How high does the water stand, does a real avatar wade through it, does everything load?
local RS, SSS, SP = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService"), game:GetService("StarterPlayer")
local out = {}
local function say(...) table.insert(out, string.format(...)) print(string.format(...)) end
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
local t0 = os.clock()
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
say("rooms and water: %.0f ms", (os.clock() - t0) * 1000)
local C = SP.StarterPlayerScripts.Client
local Halls, Lamps, Mood, Ears = require(C.Halls), require(C.Lamps), require(C.Mood), require(C.Ears)
local Pools, Place = require(RS.Shared.Pools), require(RS.Shared.Place)
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)
t0 = os.clock()
local most, last = 0, os.clock()
Halls.study(function() most = math.max(most, os.clock() - last) task.wait() last = os.clock() end)
say("working out the pool rooms behind the loading screen: %.0f ms, %.0f in one go at most", (os.clock() - t0) * 1000, most * 1000)
-- the big hall, in the middle of the building
local a = Pools.areas[1]
local function at(i: number, j: number): (number, number) return a[1] + (i + 0.5) * 6, a[2] + (j + 0.5) * 6 end
local x, z = at(19, 20)
t0 = os.clock()
Halls.step(1, x, z, 0, 0, true)
local function count(what: string): number local n = 0 for _, d in walls:GetDescendants() do if d:IsA(what) then n += 1 end end return n end
say("the big hall at once: %.0f ms, pieces %d, parts %d, textures %d, ceilings with light on them %d", (os.clock() - t0) * 1000, Halls.parts, count("BasePart"), count("Texture"), count("SurfaceGui"))
task.wait(0.5)
do
	local n, bare = 0, 0
	for _, d in walls:GetDescendants() do if d:IsA("MeshPart") then n += 1 if (d :: MeshPart).TextureID == "" then bare += 1 end end end
	say("columns and arches up: %d, without tiles on them: %d (%s)", n, bare, tostring((RS.Bodies.Pool:FindFirstChild("Column27") :: MeshPart).TextureID))
end
-- the water, looked at from above in a good many places
local rp = RaycastParams.new()
rp.FilterDescendantsInstances, rp.FilterType, rp.IgnoreWater = { workspace.Terrain }, Enum.RaycastFilterType.Include, false
local low, high, n, miss, sum = 9, -9, 0, 0, 0
for i = 2, 45 do for j = 2, 45 do
	local px, pz = at(i, j)
	local f = Pools.floor(px, pz)
	if f and f < -1 then
		local hit = workspace:Raycast(Vector3.new(px, 5, pz), Vector3.new(0, -14, 0), rp)
		if hit and hit.Material == Enum.Material.Water then low, high, n, sum = math.min(low, hit.Position.Y), math.max(high, hit.Position.Y), n + 1, sum + hit.Position.Y else miss += 1 end
	end
end end
say("water stands at %.2f to %.2f, %.2f on average (wanted %.2f) in %d places, none in %d", low, high, sum / math.max(1, n), Pools.water, n, miss)
-- walking about in there: what does it cost?
do
	local px, pz = at(5, 12)
	local way = Place.way(px, pz, at(28, 19)) or {}
	way = Place.way(px, pz, select(1, at(28, 19)), select(2, at(28, 19)), true) or {}
	local now, all, worst, frames, late, step, lampsCost, moodCost = 100, 0, 0, 0, 0, 1, 0, 0
	Halls.step(now, px, pz, 0, 0, true)
	Mood.load()
	while way[step] do
		local dx, dz = way[step][1] - px, way[step][2] - pz
		local d = math.sqrt(dx * dx + dz * dz)
		if d < 0.5 then step += 1 continue end
		px += dx / d * math.min(d, 23 / 60) pz += dz / d * math.min(d, 23 / 60) now += 1 / 60
		local c = os.clock()
		Halls.step(now, px, pz, dx / d * 23, dz / d * 23)
		local c2 = os.clock()
		Lamps.step(now, 1 / 60, Vector3.new(px, 3, pz))
		local c3 = os.clock()
		Mood.step(now, 1 / 60, Vector3.new(px, 3, pz))
		moodCost += os.clock() - c3 lampsCost += c3 - c2
		c = c2 - c
		all += c worst = math.max(worst, c) frames += 1 if c > 0.004 then late += 1 end
	end
	say("sprinting %.0f studs through the big one: building %.2f ms a frame, %.1f at most, over 4 ms in %d of %d; lamps %.2f ms (%d lit), light and water sounds %.3f ms", frames * 23 / 60, all / frames * 1000, worst * 1000, late, frames, lampsCost / frames * 1000, Lamps.lit, moodCost / frames * 1000)
	say("light in there: ambient %s, tint %s, bloom %s, brightest lamp %.2f", tostring(game.Lighting.Ambient), tostring((game.Lighting :: any).Grade.TintColor), tostring(Mood.state().bloom.Enabled), (function() local b = 0 for _, d in walls:GetDescendants() do if d:IsA("Light") then b = math.max(b, d.Brightness) end end return b end)())
end
-- pictures and recordings
local body2 = RS.Bodies.Remainder:Clone()
local need = Halls.samples()
for _, s in Ears.load(body2:FindFirstChild("RootPart", true)) do table.insert(need, s) end
table.insert(need, Mood.state().sky)
for _, s in Mood.state().laps do table.insert(need, s) end
for _, s in Mood.state().drips do table.insert(need, s) end
local bad = {}
pcall(function() game:GetService("ContentProvider"):PreloadAsync(need, function(id, status) if status ~= Enum.AssetFetchStatus.Success then table.insert(bad, id .. " " .. status.Name) end end) end)
task.wait(2)
for _, s in need do if s:IsA("Sound") and (s.Name == "Wade" or s.Name == "Laps" or s.Name == "Drip") then say("%s %s loaded %s, %.2f s", s.Name, s.SoundId, tostring(s.IsLoaded), s.TimeLength) end end
say("anything that didn't load: %s", #bad == 0 and "nothing" or table.concat(bad, ", "))
return table.concat(out, "\n")
