--!strict
-- The test menu (src/client/Menu.luau): places and people to go straight to.  Only the owner of the game gets the list and is moved, and whoever the owner has let in.
-- Who that is isn't written down here: it is kept by the game (the store below), where only the owner can change it (tools/testers.py).
local Storage = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Shared = Storage:WaitForChild("Shared")
local Pools = require(Shared:WaitForChild("Pools"))
local Street = require(Shared:WaitForChild("Street"))
local Finds = require(Shared:WaitForChild("Finds"))
local Office = require(Shared:WaitForChild("Office"))
local Place = require(Shared:WaitForChild("Place"))

export type Spot = { name: string, x: number?, z: number?, yaw: number?, him: boolean?, dark: string?, odd: boolean?, nook: boolean?, friend: boolean?, turns: boolean?, still: boolean?, comes: boolean?, tapes: boolean? }
local Spots = { list = {} :: { Spot }, beyond = {} :: { Spot } }

-- the plan (PoolMaps), the square in it, and which way you look: 0 up the plan, 90 left, -90 right
local function pool(name: string, plan: string, i: number, j: number, look: number)
	for k, p in Pools.plans do
		if p.name == plan then
			local a = Pools.areas[k]
			table.insert(Spots.list, { name = name, x = a[1] + (i + 0.5) * 6, z = a[2] + (j + 0.5) * 6, yaw = math.rad(look) })
		end
	end
end
pool("Big hall", "great", 15, 24, -100)
pool("White well room", "great", 3, 27, 0)
pool("Flooded room", "great", 8, 24, -90)
pool("Long passage", "great", 2, 12, -90)
pool("Square pool", "ring", 5, 11, -90)
pool("Column forest", "columns", 9, 10, -135)
pool("Small rooms", "rooms", 8, 8, -135)
table.insert(Spots.list, { name = "Yellow rooms" }) -- anywhere, the way you wake up there
table.insert(Spots.list, { name = "The street", x = Street.area[1] + 72, z = Street.area[2] + 22, yaw = math.rad(180) })
table.insert(Spots.list, { name = "The house", x = Street.yard[1] + 74, z = Street.yard[2] + 16, yaw = math.rad(159) })
-- the places to find, from where the pictures of them were taken: x and z from their own corner
local function place(name: string, of: string, x: number, z: number, look: number)
	local f = Finds[of]
	table.insert(Spots.list, { name = name, x = f.x + x, z = f.z + z, yaw = math.rad(look) })
end
place("The pits", "pits", 36, 80.5, 21)
place("Under the pits", "green", 33, 6.5, 180)
place("The arches", "arches", 15, 90, -2)
place("The pile", "heap", 45, 67, 0)
place("The courtyard", "court", 42, 137.5, 0)
table.insert(Spots.list, { name = "The office", x = Office.x + 250, z = Office.z + 148, yaw = 0 })
table.insert(Spots.list, { name = "Office, the front", x = Office.x + 10, z = Office.z + 263, yaw = math.rad(-90) })
table.insert(Spots.list, { name = "Office, the TV", x = Office.telly[1], z = Office.telly[2] + 8, yaw = 0 })
table.insert(Spots.list, { name = "Next odd room", odd = true }) -- one of the rooms with something in them (Scenes), another one each time
table.insert(Spots.list, { name = "Next crawl space", nook = true }) -- the nearest one, and then the next
table.insert(Spots.list, { name = "Remainder, now", him = true }) -- you stay where you are, and he comes
table.insert(Spots.list, { name = "Familiar, now", friend = true }) -- and somebody you know joins
table.insert(Spots.list, { name = "Familiar, turn now", friend = true, turns = true }) -- and has had enough of it
table.insert(Spots.list, { name = "Still Life, far away", still = true }) -- in the office, at the other end of a long hallway
table.insert(Spots.list, { name = "Still Life, comes for you", still = true, comes = true }) -- and he doesn't wait to be looked at
table.insert(Spots.list, { name = "Blackout here", dark = "here" })
table.insert(Spots.list, { name = "Blackout everywhere", dark = "all" })
if require(Shared:WaitForChild("Films")).ready then table.insert(Spots.list, { name = "Give me every tape", tapes = true }) end -- as if you had filmed them all
-- where the green light can take you
for _, s in Spots.list do
	if s.name == "The arches" or s.name == "The pile" or s.name == "The courtyard" or s.name == "The street" or s.name == "Big hall" or s.name == "Column forest" then table.insert(Spots.beyond, s) end
end

function Spots.owner(player: Player): boolean
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end
local store: any = nil
pcall(function() store = game:GetService("DataStoreService"):GetDataStore("BackroomsTesters") end)
local allowed: { [number]: boolean } = {}
local quiet: { [number]: boolean } = {} -- the ones who don't want their chat kept
local asked = -math.huge
-- looks who is on the list.  This can take a moment, and nobody is let in if Roblox doesn't answer
function Spots.look()
	if not store or os.clock() - asked < 10 then return end
	asked = os.clock()
	local ok, kept, still = pcall(function() return store:GetAsync("list"), store:GetAsync("quiet") end)
	if not ok then
		asked = -math.huge
		return
	end
	table.clear(allowed)
	if type(kept) == "table" then for _, id in kept do if type(id) == "number" then allowed[id] = true end end end
	if type(still) == "table" then for _, id in still do if type(id) == "number" then quiet[id] = true end end end
end
-- may what this one writes in the chat go into the notes?  Only the owner and the testers, and only as long as they don't mind
function Spots.keeps(player: Player): boolean return Spots.may(player) and not quiet[player.UserId] end
function Spots.hush(player: Player, on: boolean)
	quiet[player.UserId] = on or nil
	if not store then return end
	pcall(function()
		store:UpdateAsync("quiet", function(was)
			local out = {}
			for _, id in type(was) == "table" and was or {} do if id ~= player.UserId then table.insert(out, id) end end
			if on then table.insert(out, player.UserId) end
			return out
		end)
	end)
end
function Spots.may(player: Player): boolean return Spots.owner(player) or allowed[player.UserId] == true end
function Spots.names(player: Player): { string }?
	if not Spots.owner(player) then Spots.look() end
	if not Spots.may(player) then return nil end
	local out = {}
	for _, s in Spots.list do table.insert(out, s.name) end
	return out
end
-- the heading each of them is under
function Spots.kinds(): { string }
	local out = {}
	for _, s in Spots.list do table.insert(out, (s.him or s.friend or s.still) and "Monsters" or s.dark and "Power" or s.tapes and "Tapes" or "Places") end
	return out
end
-- is there a floor?  Not over one of the pits, and not in one of the deep wells
local function solid(x: number, z: number): boolean
	local f = Finds.at(x, z)
	if not f or f.name ~= "pits" then return (Pools.floor(x, z) or 0) > -4 end
	for _, q in f.floors do
		if x - f.x > q[1] + 0.9 and x - f.x < q[3] - 0.9 and z - f.z > q[2] + 0.9 and z - f.z < q[4] - 0.9 then return true end
	end
	return false
end
-- a place to stand next to somebody, and which way to look to see them.  nil: there is no room
function Spots.beside(x: number, z: number): (number?, number, number)
	-- (they may be in a crawl space: then in front of it)
	local nook = Place.nook(x, z)
	if nook then
		local d = nook.door_
		return d[1] + d[3] * 6, d[2] + d[4] * 6, math.atan2(d[3], d[4])
	end
	for _, far in { 5, 4, 6.5, 8, 3 } do
		for i = 0, 11 do
			local a = i * math.pi / 6
			local sx, sz = x + math.sin(a) * far, z + math.cos(a) * far
			if Place.clear(x, z, sx, sz) and Place.clear(x, z, sx, sz, Place.girth) and solid(sx, sz) then return sx, sz, math.atan2(sx - x, sz - z) end
		end
	end
	return nil, 0, 0
end
return Spots
