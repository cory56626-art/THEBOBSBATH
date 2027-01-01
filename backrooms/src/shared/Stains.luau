--!strict
-- A little blood that was there before you: a handful of places in the whole building, dry and dark, and all of it flat little squares, like the blood at the end of a tape (client Blood).
-- Most of them lie where the lamps have never worked.  A few have a trail that goes up to a wall and ends there, as if whoever it was had walked on.
-- Only numbers; server Build puts them down.
local Rooms = require(script.Parent.Rooms)
local Place = require(script.Parent.Place)
local Ground = require(script.Parent.Ground)
local Office = require(script.Parent.Office)
local Scenes = require(script.Parent.Scenes)

local Stains = {}
Stains.MANY = 10
local APART = 190 -- studs between two of them
local OPEN = 2.1 -- and so much room round the middle of one
export type Square = { number } -- x, z, how wide, how high the top of it is, how dark (0 to 1)
export type Stain = { x: number, z: number, squares: { Square }, trail: number }

local function dice(seed: number): (number) -> number
	local s = seed % 65521
	return function(k: number): number
		s = (s * 1103 + 12345) % 65521
		return s / 65521 * k
	end
end
local WAYS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function lay(x: number, z: number, seed: number, trail: boolean): Stain
	local d = dice(seed)
	local one: Stain = { x = x, z = z, squares = {}, trail = 0 }
	local function put(a: number, b: number, wide: number)
		-- each a hair higher than the last, or they would flicker
		local n = #one.squares
		table.insert(one.squares, { a, b, wide, 0.007 + (n > 9 and n % 3 or n) * 0.006, d(1) })
	end
	put(x, z, 1.35 + d(0.3))
	for _ = 1, 5 do
		local a, r = d(2 * math.pi), 0.45 + d(0.65)
		put(x + math.cos(a) * r, z + math.sin(a) * r, 0.4 + d(0.55))
	end
	-- a few that fell a little further off
	for _ = 1, 3 do
		local a, r = d(2 * math.pi), 1.3 + d(0.7)
		put(x + math.cos(a) * r, z + math.sin(a) * r, 0.16 + d(0.16))
	end
	if trail then
		local way, far = nil, 99
		for _, w in WAYS do
			local r = Place.reach(x, z, w[1], w[2], 14)
			if r < 13.5 and r > 3.5 and r < far then way, far = w, r end
		end
		if way then
			local t = 1.5
			while t < far do
				local off = d(0.5) - 0.25
				put(x + way[1] * t + way[2] * off, z + way[2] * t + way[1] * off, 0.17 + d(0.2))
				one.trail += 1
				t += 0.55 + d(0.7)
			end
			-- the last one: half of it is under the wall
			put(x + way[1] * far, z + way[2] * far, 0.5)
			one.trail += 1
		end
	end
	return one
end

local list: { Stain }? = nil
function Stains.list(): { Stain }
	if list then return list end
	local out: { Stain } = {}
	local function free(x: number, z: number): boolean
		if not Place.clear(x - 0.1, z, x + 0.1, z, OPEN) or Place.nook(x, z) then return false end
		for _, s in Scenes.at do if math.abs(s.x - x) < 9 and math.abs(s.z - z) < 9 then return false end end
		for _, o in out do if (o.x - x) ^ 2 + (o.z - z) ^ 2 < APART * APART then return false end end
		return true
	end
	local P, N = Rooms.pieces, Rooms.side
	local function try(px: number, pz: number, ground: string): boolean
		Rooms.at(px, pz)
		local d = dice(px * 7919 + pz * 104729 + 17)
		for _ = 1, 30 do
			local s = Place.spot(px * N + math.floor(d(N)), pz * N + math.floor(d(N)))
			local x, z = s[1] + d(3) - 1.5, s[2] + d(3) - 1.5
			if Ground.at(x, z) == ground and (ground == "dry" or not Place.wet(x, z)) and free(x, z) then
				table.insert(out, lay(x, z, px * 31 + pz * 977 + 5, #out % 3 == 1))
				return true
			end
		end
		return false
	end
	-- one in the office, then where it is always dark, then anywhere
	try(8, 1, "dry")
	local dead, other = {}, {}
	for px = 0, P - 1 do for pz = 0, P - 1 do
		if not Office.of(px, pz) then table.insert(Rooms.dead(px, pz) and dead or other, { px, pz }) end
	end end
	local d = dice(4711)
	for i, q in { dead, other } do
		while #q > 0 and #out < (i == 1 and Stains.MANY - 3 or Stains.MANY) do
			local k = table.remove(q, math.floor(d(#q)) + 1) :: { number }
			try(k[1], k[2], "carpet")
		end
	end
	list = out
	return out
end
return Stains
