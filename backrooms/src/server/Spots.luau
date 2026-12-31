--!strict
-- The owner's test menu (src/client/Menu.luau): places to go straight to.  Only the owner of the game gets the list, and only the owner is moved.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Pools = require(Shared:WaitForChild("Pools"))
local Street = require(Shared:WaitForChild("Street"))

export type Spot = { name: string, x: number?, z: number?, yaw: number? }
local Spots = { list = {} :: { Spot } }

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

function Spots.owner(player: Player): boolean
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end
function Spots.names(player: Player): { string }?
	if not Spots.owner(player) then return nil end
	local out = {}
	for _, s in Spots.list do table.insert(out, s.name) end
	return out
end
return Spots
