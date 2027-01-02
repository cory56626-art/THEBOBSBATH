--!strict
-- The television in the training room of the office: where its glass is, who is near enough to see it, and where you can sit down.  The server (Films) and every screen (client Telly) go by the same numbers.
local Office = require(script.Parent.Office)
local Place = require(script.Parent.Place)
local Telly = {}
local X, Z, YAW = Office.telly[1], Office.telly[2], Office.telly[3]
-- the glass, seen from the spot the cart stands on (tools/telly_shapes.py): its middle, and its size
Telly.at = CFrame.new(X, 0, Z) * CFrame.Angles(0, YAW, 0)
Telly.glass = Telly.at * CFrame.new(0.42, 4.92, -1.035) -- it looks the way the cart does
Telly.wide, Telly.high = 2.96, 2.22
Telly.slot = Telly.at * CFrame.new(-0.62, 1.62, -1.1) -- where the tape goes in
Telly.NEAR = 9 -- studs: as far as you can reach to put one in
Telly.FAR = 48 -- and as far off as somebody who still watches

export type Seat = { x: number, z: number, yaw: number }
Telly.seats = {} :: { Seat }
for _, s in Office.seats do table.insert(Telly.seats, { x = s[1], z = s[2], yaw = s[3] }) end
Telly.LOW = 0.62 -- how much further down your eyes are when you sit
-- where you are when you sit on it, and where you get up to
function Telly.sits(s: Seat): CFrame return CFrame.new(s.x, 3, s.z) * CFrame.Angles(0, s.yaw, 0) * CFrame.new(0, 0, 0.15) end
function Telly.up(s: Seat): CFrame return CFrame.new(s.x, 3.2, s.z) * CFrame.Angles(0, s.yaw, 0) * CFrame.new(0, 0, -2.6) end

-- is somebody with their eyes there, looking that way, watching?
function Telly.sees(x: number, z: number, yaw: number): boolean
	local g = Telly.glass.Position
	local dx, dz = g.X - x, g.Z - z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > Telly.FAR or dx * Telly.glass.LookVector.X + dz * Telly.glass.LookVector.Z > -0.5 then return false end -- too far, or behind it
	local off = (math.atan2(-dx, -dz) - yaw + math.pi) % (2 * math.pi) - math.pi
	return math.abs(off) < math.rad(62) and Place.clear(x, z, g.X + Telly.glass.LookVector.X * 0.5, g.Z + Telly.glass.LookVector.Z * 0.5)
end
return Telly
