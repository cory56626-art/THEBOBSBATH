--!strict
-- The electricity.  Every piece of the building (Rooms) has its own: it can go off, and somebody can turn it on again at the breaker box on one of its walls.
-- The server decides (server Switch) and everybody is told in one line of text, one letter for each piece.  A few pieces never have any; the pool rooms always do.
-- Here is also how light it is in any place, which decides how far off he can see you, and how well you see anything.
local Rooms = require(script.Parent.Rooms)
local Pools = require(script.Parent.Pools)
local Place = require(script.Parent.Place)
local Glow = require(script.Parent.Glow)
local Power = { version = 0 }
local P, S, C = Rooms.pieces, Rooms.piece, Rooms.cell
local REACH = 30 -- studs a lamp makes it light round itself
Power.count = P * P

-- since when, on the clock of whoever asks
local off: { [number]: number }, back: { [number]: number } = {}, {}
function Power.at(x: number, z: number): number return math.clamp(x // S, 0, P - 1) * P + math.clamp(z // S, 0, P - 1) + 1 end
function Power.always(k: number): boolean return Pools.of((k - 1) // P, (k - 1) % P) ~= nil end
function Power.never(k: number): boolean return Rooms.dead((k - 1) // P, (k - 1) % P) end
function Power.out(k: number): boolean return off[k] ~= nil end
function Power.set(k: number, on: boolean, now: number)
	if on == (off[k] == nil) or Power.always(k) then return end
	off[k], back[k] = if on then nil else now, if on then now else nil
	Power.version += 1
end
function Power.text(): string
	local out = table.create(P * P, "1")
	for k in off do out[k] = "0" end
	return table.concat(out)
end
-- what the server says.  The first time it was already like that
function Power.read(text: string, now: number)
	for k = 1, P * P do
		local on = string.byte(text, k) ~= 48
		if on ~= (off[k] == nil) then Power.set(k, on, now) end
	end
end

-- how much of its light a lamp gives.  seed: 0 to 1, no two lamps do it at the same moment.  They stutter and die, and they stutter when they come back
function Power.glow(k: number, seed: number, now: number): number
	local o, b = off[k], back[k]
	if o then
		local t = now - o
		if t > 0.25 + 1.1 * seed then return 0 end
		return math.noise(t * 13, seed * 77) > -0.06 and 1 or 0.12
	elseif b then
		local t = now - b - 0.9 * seed
		if t < 0 then return 0 end
		if t < 0.7 then return math.noise(t * 11, seed * 91) > 0.02 and 0.85 or 0.06 end
		if now - b > 3 then back[k] = nil end
	end
	return 1
end

-- the lamps that work, sorted by the square they hang over
type Spot = { x: number, z: number, s: number, k: number }
local N = Rooms.side * P
local bins: { [number]: { Spot } } = {}
local read: { [number]: boolean } = {}
local function learn(px: number, pz: number)
	local k = px * P + pz + 1
	if read[k] then return end
	read[k] = true
	local m = Rooms.at(px, pz)
	if not m then return end
	for _, l in m.lamps do
		if l[3] <= 0 or l.battery then continue end -- (the little lantern in a crawl space lights only that)
		local how = Glow(l)
		-- a big lamp high up reaches further; one of the yellow rooms counts as 1
		local s = math.clamp(how.power * how.range / Power.USUAL, 0.3, 2) * (l[3] == 2 and 0.7 or 1)
		local q = l[1] // C * N + l[2] // C
		bins[q] = bins[q] or {}
		table.insert(bins[q], { x = l[1], z = l[2], s = s, k = k })
	end
end
do local y = Glow({ 0, 0, 1 }) Power.USUAL = y.power * y.range end

-- how light it is there: 0 pitch dark, 1 as light as it gets.  With walls in the way
function Power.level(x: number, z: number): number
	local sum = 0
	local i0, i1 = math.max(0, (x - REACH) // C), math.min(N - 1, (x + REACH) // C)
	local j0, j1 = math.max(0, (z - REACH) // C), math.min(N - 1, (z + REACH) // C)
	for px = i0 // Rooms.side, i1 // Rooms.side do for pz = j0 // Rooms.side, j1 // Rooms.side do learn(px, pz) end end
	for i = i0, i1 do
		for j = j0, j1 do
			local list = bins[i * N + j]
			if not list then continue end
			for _, l in list do
				if off[l.k] then continue end
				local d = math.sqrt((l.x - x) ^ 2 + (l.z - z) ^ 2)
				if d < REACH and (d < 6 or Place.clear(x, z, l.x, l.z)) then
					sum += l.s * (1 - d / REACH) ^ 1.5
					if sum > 1.35 then return 1 end
				end
			end
		end
	end
	return sum / 1.35
end
-- the same for the middle of a square of 12 studs, worked out once for as long as no switch is thrown
local kept: { [number]: number }, keptFor = {}, -1
function Power.about(x: number, z: number): number
	if keptFor ~= Power.version then kept, keptFor = {}, Power.version end
	local i, j = math.clamp(x // C, 0, N - 1), math.clamp(z // C, 0, N - 1)
	local v = kept[i * N + j]
	if not v then
		v = Power.level((i + 0.5) * C, (j + 0.5) * C)
		kept[i * N + j] = v
	end
	return v
end

-- the breaker box of a piece: on a plain piece of wall with some room in front of it, as near the middle as there is one.  x, z: on the wall.  nx, nz: away from it
export type Box = { x: number, z: number, nx: number, nz: number, k: number }
local boxes: { [number]: Box | false } = {}
function Power.box(k: number): Box?
	local b = boxes[k]
	if b ~= nil then return b or nil end
	local px, pz = (k - 1) // P, (k - 1) % P
	local m = Rooms.at(px, pz)
	local best, pick = -math.huge, false :: any
	if m and m.style ~= "pool" and m.style ~= "street" and not Power.never(k) then
		for _, w in m.walls do
			local dx, dz = w[3] - w[1], w[4] - w[2]
			if w.low or w.crawl or w.door or w.place or math.min(dx, dz) > 0.61 or math.max(dx, dz) < 7 then continue end
			local flat = dx > dz -- runs along x
			local long = math.max(dx, dz)
			for _, side in { -1, 1 } do
				for _, t in { 0.5, 0.25, 0.75 } do
					if long * math.min(t, 1 - t) < 2.5 then continue end
					local x, z = flat and w[1] + long * t or (side < 0 and w[1] or w[3]), flat and (side < 0 and w[2] or w[4]) or w[2] + long * t
					local nx, nz = flat and 0 or side, flat and side or 0
					if x // S ~= px or z // S ~= pz or x < 2 or z < 2 or x > Rooms.width - 2 or z > Rooms.depth - 2 then continue end
					if Rooms.wet(x + nx * 3, z + nz * 3) and m.style ~= "office" or not Place.clear(x + nx * 1.9, z + nz * 1.9, x + nx * 5, z + nz * 5, 1.5) then continue end
					-- nothing else may be hanging there, and the wall has to go on behind it on both sides
					local open = math.min(30, Place.reach(x + nx * 0.5, z + nz * 0.5, nx, nz, 30))
					local score = open - 0.35 * math.sqrt((x - (px + 0.5) * S) ^ 2 + (z - (pz + 0.5) * S) ^ 2)
					if score > best then best, pick = score, { x = x, z = z, nx = nx, nz = nz, k = k } end
				end
			end
		end
	end
	boxes[k] = pick
	return pick or nil
end
return Power
