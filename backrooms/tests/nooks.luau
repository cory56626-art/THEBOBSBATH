-- cloud.py run tests/nooks.luau VERSION : the places to find on Roblox's own machines (its scripts are off here).
-- Is there a floor under all of it but the pits, do you really fall there, is what looks solid solid, are the shapes and their pictures there, what does it cost to put up?
local SSS, RS, SP = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer")
local out = {}
local function say(...) table.insert(out, string.format(...)) end
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
local Halls = require(SP.StarterPlayerScripts.Client.Halls)
local Place, Finds = require(RS.Shared.Place), require(RS.Shared.Finds)
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)
local bad = 0
for n, f in Finds.list do
	local cx, cz = f.x + f.w / 2, f.z + f.d / 2
	local t0 = os.clock()
	Halls.step(n, cx, cz, 0, 0, true)
	local took = (os.clock() - t0) * 1000
	local parts, meshes, tex, lights, kinds = 0, 0, 0, 0, {}
	for _, d in rooms:GetDescendants() do
		if d:IsA("BasePart") then parts += 1 end
		if d:IsA("MeshPart") then
			meshes += 1
			kinds[d.Name] = true
			if d.MeshId == "" then bad += 1 say("a shape without a shape: %s", d.Name) end
			if d.CanCollide then bad += 1 say("a shape you can bump into: %s", d.Name) end
		end
		if d:IsA("Texture") or d:IsA("SurfaceAppearance") then tex += 1 end
		if d:IsA("Light") then lights += 1 end
	end
	local pit = function(x, z) for _, q in f.pits or {} do if x > q[1] - 0.1 and x < q[3] + 0.1 and z > q[2] - 0.1 and z < q[4] + 0.1 then return true end end return false end
	local holes, falls, stands, agree, not_, low, first = 0, 0, 0, 0, 0, 0, ""
	for x = f.x + 0.7, f.x + f.w - 0.7, 1.5 do
		for z = f.z + 0.7, f.z + f.d - 0.7, 1.5 do
			local hit = workspace:Raycast(Vector3.new(x, 5.2, z), Vector3.new(0, -70, 0)) -- from the height of your eyes
			local y = hit and hit.Position.Y or -99
			local free = Place.clear(x, z, x, z, 0.01)
			if pit(x, z) then
				if y < -20 then falls += 1 elseif y < -0.2 then low += 1 first ..= string.format(" | in a pit there is %s at %.1f", hit.Instance.Name, y) end
				continue
			end
			if y < -0.2 then if free then holes += 1 first ..= string.format(" | no floor at %.1f %.1f", x - f.x, z - f.z) end continue end
			if y > 0.6 then stands += 1 end
			local near = free == (y <= 0.6) or y > 0.6 and y < 5.2 and not free
			for a = 0, 7 do
				if near then break end
				local qx, qz = x + math.sin(a * math.pi / 4) * 0.7, z + math.cos(a * math.pi / 4) * 0.7
				near = Place.clear(qx, qz, qx, qz, 0.01) == (y <= 0.6)
			end
			if near then agree += 1 else not_ += 1 first ..= string.format(" | %.1f %.1f: %s at %.2f, his map says %s", x - f.x, z - f.z, hit.Instance.Name, y, free and "free" or "not free") end
		end
	end
	-- (a ray that starts inside a wall doesn't see it: his map says no, the ray says floor)
	if holes > 0 or low > 0 or (f.pits and falls == 0) then bad += 1 end
	local names = {} for k in kinds do table.insert(names, k) end table.sort(names)
	say("%s: up in %.0f ms, %d parts, %d of them shapes, %d textures, %d lights; no floor %d, falls %d, stands on it %d, his map agrees %d, not %d %s", f.name, took, parts, meshes, tex, lights, holes, falls, stands, agree, not_, string.sub(first, 1, 300))
	say("   %s", table.concat(names, " "))
	-- out through every way in at the height of your chest
	for _, w in Finds.ways(f) do
		local hit = workspace:Raycast(Vector3.new(w[1] - w[3] * 3, 3, w[2] - w[4] * 3), Vector3.new(w[3] * 5, 0, w[4] * 5))
		if hit then bad += 1 say("   a way in is shut by %s", hit.Instance:GetFullName()) end
	end
end
local d = Finds.pits.door
local hit = workspace:Raycast(Vector3.new(d[1], 3, d[2] + 8), Vector3.new(0, 0, -7))
say("into the green light: %s", hit and "stopped by " .. hit.Instance.Name or "open")
if hit then bad += 1 end
say(bad == 0 and "all right" or "WRONG " .. bad)
return table.concat(out, "\n")
