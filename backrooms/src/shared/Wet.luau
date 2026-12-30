--!strict
-- Wet feet.  Come out of the water and onto the carpet, and you leave prints for a good while.  He can't hear and he can't smell, but he can see those.
-- Stand on the dry tiles for a bit before you go out and there is nothing to see.  Plain numbers only.
local Wet = {
	DRIES = 13, -- seconds on dry tiles until your feet are dry
	PRINTS = 26, -- and this many steps on the carpet, each fainter than the last
	LASTS = 42, -- seconds a good wet one can be seen
	STRIDE = 3.1, -- studs
}
export type Print = { x: number, z: number, yaw: number, side: number, t: number, wet: number }
export type Feet = { wet: number, x: number, z: number, side: number, last: { [number]: Print } }

function Wet.new(): Feet return { wet = 0, x = 0, z = 0, side = 1, last = {} } end

-- floor: how high the floor is where you stand if that is in a pool room (Pools.floor), or nil on the carpet.  Gives the print you leave, if you leave one
function Wet.step(f: Feet, now: number, dt: number, x: number, z: number, floor: number?): Print?
	if floor then
		f.wet = if floor < -1 then 1 else math.max(0, f.wet - dt / Wet.DRIES)
		f.x, f.z = x, z
		return nil
	end
	if f.wet <= 0.04 then return nil end
	local dx, dz = x - f.x, z - f.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < Wet.STRIDE then return nil end
	f.x, f.z = x, z
	if d > 12 then f.wet = 0 return nil end -- you are suddenly somewhere else
	f.side = -f.side
	local p = { x = x - dz / d * 0.5 * f.side, z = z + dx / d * 0.5 * f.side, yaw = math.atan2(-dx, -dz), side = f.side, t = now, wet = f.wet }
	f.wet -= 1 / Wet.PRINTS
	return p
end

-- how much of it is left to see, 0 to 1
function Wet.shows(p: Print, now: number): number
	return math.max(0, p.wet * (1 - (now - p.t) / Wet.LASTS))
end
return Wet
