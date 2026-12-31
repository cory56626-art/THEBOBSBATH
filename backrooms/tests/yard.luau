-- cloud.py run tests/yard.luau VERSION : the street and the house on Roblox's own machines (its scripts are off here).
-- Is there a floor under all of it, is what looks solid solid, can you see through the doorways, what does it cost to put up?
local SSS, RS, SP = game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage"), game:GetService("StarterPlayer")
local out = {}
local function say(...) table.insert(out, string.format(...)) end
local rooms = Instance.new("Folder")
rooms.Name = "Rooms"
require(SSS.Server.Build)(rooms)
rooms.Parent = workspace
local C = SP.StarterPlayerScripts.Client
local Halls, Glass = require(C.Halls), require(C.Glass)
local Place, Street = require(RS.Shared.Place), require(RS.Shared.Street)
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)
local bad = 0
-- how high the top of whatever is there is.  From above the walls, so nothing starts inside anything
local function top(x: number, z: number): (number?, string)
	local hit = workspace:Raycast(Vector3.new(x, Street.of(x // 144, z // 144) == "hall" and 47 or 9, z), Vector3.new(0, -60, 0))
	return hit and hit.Position.Y, hit and hit.Instance.Name or "nothing"
end
local function look(name: string, x: number, z: number)
	local t0 = os.clock()
	Halls.step(#out + 1, x, z, 0, 0, true)
	local took = (os.clock() - t0) * 1000
	local parts, meshes, tex, lights = 0, 0, 0, 0
	for _, d in rooms:GetDescendants() do
		if d:IsA("BasePart") then parts += 1 end
		if d:IsA("MeshPart") then meshes += 1 if d.MeshId == "" then bad += 1 say("a shape without a shape: %s", d.Name) end end
		if d:IsA("Texture") or d:IsA("SurfaceAppearance") then tex += 1 end
		if d:IsA("Light") then lights += 1 end
	end
	say("%s: up in %.0f ms, %d parts, %d of them shapes, %d textures, %d lights", name, took, parts, meshes, tex, lights)
	-- the floor, and whatever stands on it
	local holes, stands, agree, not_, high, first = 0, 0, 0, 0, 0, ""
	for dx = -60, 60, 2.5 do
		for dz = -60, 60, 2.5 do
			local px, pz = x + dx, z + dz
			local y, what = top(px, pz)
			if not y then
				holes += 1
				first ..= string.format(" | nothing under %.1f %.1f", px, pz)
			else
				if y > 0.6 then stands += 1 end
				if y > -0.2 and y < 0.6 then high = math.max(high, y) end
				-- where his map says it is free, it has to be free, and where something stands his map has to know.  Half a stud off is fine
				local free = Place.clear(px, pz, px, pz, 0.01)
				if free == (y <= 0.6) then agree += 1 continue end
				local near = false
				for a = 0, 7 do
					local qx, qz = px + math.sin(a * math.pi / 4) * 0.6, pz + math.cos(a * math.pi / 4) * 0.6
					if Place.clear(qx, qz, qx, qz, 0.01) == (y <= 0.6) then near = true break end
				end
				if near then agree += 1 else not_ += 1 first ..= string.format(" | %.1f %.1f: %s at %.2f, his map says %s", px, pz, what, y, free and "free" or "not free") end
			end
		end
	end
	if holes > 0 or not_ > 2 then bad += 1 end
	say("   no floor %d, stands on it %d, his map agrees %d, not %d %s; floors up to %.2f", holes, stands, agree, not_, first, high)
end
look("the street, south", 648, 790)
look("the fridges", 648, 832)
look("the street, north", 648, 950)
look("the house", 648, 1036)
local t0 = os.clock()
for i = 1, 200 do Glass.step(Vector3.new(630 + i * 0.1, 4.5, 1036)) end
say("the window costs %.3f ms a frame", (os.clock() - t0) * 1000 / 200)
say(bad == 0 and "all right" or "WRONG " .. bad)
return table.concat(out, "\n")
