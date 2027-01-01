--!strict
-- The doors of the yellow rooms.  Rooms says where they are; this says whether they are shut, and every device and the server keep the same list.
-- A shut door stops every look.  It stops nobody who walks: people push it open (client Hinges), he opens it, and when he is after somebody he goes through it.
local Rooms = require(script.Parent.Rooms)
local Doors = { version = 0 }
local SHUT, OPEN, GONE = 0, 1, 9 -- OPEN and GONE: to this side (+x or +z), and with a minus to the other one
Doors.SHUT, Doors.OPEN, Doors.GONE = SHUT, OPEN, GONE
Doors.TRIED = 5 -- not a state: somebody has pulled at a locked one
Doors.WIDE, Doors.HIGH = 3.72, 8.42
-- door: its number.  state: as above.  hinge: -1 or 1, the end it hangs on.  flat: the wall runs along x
export type Door = { [any]: any }
local first: { [number]: number } = {} -- the ones somebody has touched: how they were before that
Doors.news = {} :: { { id: number, state: number, by: number } } -- what has happened since somebody last asked (server Main)

function Doors.get(id: number): Door?
	if id ~= id or id < 0 or id > 65535 or id % 1 ~= 0 then return nil end
	local d = Rooms.doors[id]
	if d then return d end
	-- its piece may not have been needed yet
	local flat, x, z = id % 2 == 1, id // 2 // 128, id // 2 % 128
	Rooms.at((flat and x or x - 1) // Rooms.side, (flat and z - 1 or z) // Rooms.side)
	return Rooms.doors[id]
end
-- its middle, and which way it looks
function Doors.at(d: Door): (number, number, number, number)
	return (d[1] + d[3]) / 2, (d[2] + d[4]) / 2, d.flat and 0 or 1, d.flat and 1 or 0
end
-- which side of it is that?
function Doors.side(d: Door, x: number, z: number): number
	local cx, cz, nx, nz = Doors.at(d)
	return (x - cx) * nx + (z - cz) * nz > 0 and 1 or -1
end
-- by: who did it, 0 is him
function Doors.set(id: number, state: number, by: number?): boolean
	local d = Doors.get(id)
	if not d or d.lock or d.state == state then return false end
	if first[id] == nil then first[id] = d.state end
	d.state = state
	Doors.version += 1
	if by then table.insert(Doors.news, { id = id, state = state, by = by }) end
	return true
end
-- as it was before anybody came
function Doors.again(id: number) Doors.set(id, math.abs(first[id] or 0) == OPEN and first[id] or SHUT, -1) end

-- all that isn't the way it was made, for somebody who has just come in
function Doors.text(): string
	local out = {}
	for id, was in first do
		local d = Rooms.doors[id]
		if d and d.state ~= was then table.insert(out, id .. ":" .. d.state) end
	end
	return table.concat(out, ",")
end
function Doors.read(text: string)
	for id, state in text:gmatch("(%d+):(%-?%d+)") do Doors.set(tonumber(id) :: number, tonumber(state) :: number) end
end
return Doors
