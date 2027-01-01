--!strict
-- The doors as the server sees them: who may open and shut one, and when a smashed one is whole again.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Doors = require(Shared:WaitForChild("Doors"))
local Place = require(Shared:WaitForChild("Place"))
local Keeper = {}
Keeper.__index = Keeper
local REACH = 9 -- studs from the middle of it
local AGAIN = 0.25 -- seconds between two times somebody does something to a door
local MENDS, FAR = 150, 170 -- a smashed one is back after so many seconds, once nobody is this near
type Spot = { x: number, z: number }

function Keeper.new()
	return setmetatable({ did = {} :: { [number]: number }, broken = {} :: { [number]: number }, look = 0 }, Keeper)
end
-- (the second thing it says: it is a locked one, and somebody has just pulled at it)
-- somebody wants it open, or shut.  others: where everybody is, and he: nobody gets a door shut on them
function Keeper:ask(who: number, x: number, z: number, id: unknown, now: number, others: { Spot }): (boolean, boolean?)
	if type(id) ~= "number" or now - (self.did[who] or 0) < AGAIN then return false end
	local d = Doors.get(id)
	if not d or math.abs(d.state) == Doors.GONE then return false end
	local cx, cz = Doors.at(d)
	if (x - cx) ^ 2 + (z - cz) ^ 2 > REACH * REACH then return false end
	local nx, nz = select(3, Doors.at(d))
	local s = Doors.side(d, x, z) * 0.9
	if not Place.clear(x, z, cx + nx * s, cz + nz * s) then return false end -- not through a wall
	if d.lock then
		self.did[who] = now
		return false, true
	end
	if d.state == Doors.SHUT then
		self.did[who] = now
		return Doors.set(id, Doors.OPEN * -Doors.side(d, x, z), who)
	end
	for _, p in others do
		if (p.x - cx) ^ 2 + (p.z - cz) ^ 2 < 1.7 * 1.7 then return false end
	end
	self.did[who] = now
	return Doors.set(id, Doors.SHUT, who)
end
-- now and then: new doors where there are only splinters, as long as nobody sees it happen
function Keeper:mend(now: number, people: { Spot })
	if now < self.look then return end
	self.look = now + 5
	for id, at in self.broken do
		if now - at < MENDS then continue end
		local d = Doors.get(id)
		local near = false
		if d then
			local x, z = Doors.at(d)
			for _, p in people do if (p.x - x) ^ 2 + (p.z - z) ^ 2 < FAR * FAR then near = true end end
		end
		if not near then
			self.broken[id] = nil
			Doors.again(id)
		end
	end
end
-- what has happened to doors since the last time
function Keeper:news(now: number): { { id: number, state: number, by: number } }
	local out = Doors.news
	Doors.news = {}
	for _, n in out do if math.abs(n.state) == Doors.GONE then self.broken[n.id] = now end end
	return out
end
function Keeper:forget(who: number) self.did[who] = nil end
return Keeper
