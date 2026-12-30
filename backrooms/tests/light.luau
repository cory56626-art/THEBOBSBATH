-- lune run tests/light.luau : how much light all the lamps together throw on the floor, the walls and the ceiling of the pool rooms, next to the yellow rooms, which are right.
-- Nobody outside Roblox knows exactly how its lamps fade, so three ways are tried, and all of them have to come out all right.  Too much, and the whole picture is white
local load = require("./load")
local Place, Pools, Rooms = load("shared/Place"), load("shared/Pools"), load("shared/Rooms")
local Glow = load("shared/Glow")
local FADE = {
	{ "even", function(d, R) return math.max(0, 1 - d / R) end },
	{ "soft", function(d, R) return math.max(0, 1 - (d / R) ^ 2) ^ 2 end },
	{ "steep", function(d, R) return math.max(0, 1 - (d / R) ^ 4) ^ 2 / (1 + (d / 6) ^ 2) end },
}
local function lum(c) return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3] end
local function linear(r, g, b) local o = {} for i, v in { r, g, b } do v /= 255 o[i] = v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end return o end
local lamps = {}
for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do for _, l in Rooms.at(px, pz).lamps do if l[3] > 0 then
	local g = Glow(l) g.x, g.z = l[1], l[2] g.wet = Pools.of(px, pz) ~= nil table.insert(lamps, g)
end end end end
-- the picture you would get of a spot: its own color times the light on it
local function look(eye, fade, tone, ambient)
	local lit = {}
	for _, g in lamps do local d = math.sqrt((g.x - eye[1]) ^ 2 + (g.z - eye[2]) ^ 2) if d < 100 * g.far and (d < 26 or Place.clear(eye[1], eye[2], g.x, g.z)) then g.d = d table.insert(lit, g) end end
	table.sort(lit, function(a, b) return a.d < b.d end)
	while #lit > 38 do table.remove(lit) end
	local function at(x, y, z, nx, ny, nz)
		local sum = { ambient[1], ambient[2], ambient[3] }
		for _, g in lit do
			local dx, dy, dz = g.x - x, g.y - y, g.z - z
			local d = math.sqrt(dx * dx + dy * dy + dz * dz)
			local face = (dx * nx + dy * ny + dz * nz) / math.max(d, 0.1)
			if d < g.range and face > 0 and (g.deep or dy / d > math.cos(math.rad(80))) then local v = g.power * fade(d, g.range) * face for i = 1, 3 do sum[i] += v * g.color[i] end end
		end
		return lum({ sum[1] * tone[1], sum[2] * tone[2], sum[3] * tone[3] })
	end
	local floor, wall = 0, 0
	for k = 0, 7 do
		local a = k * math.pi / 4
		local x, z = eye[1] + 9 * math.cos(a), eye[2] + 9 * math.sin(a)
		floor = math.max(floor, at(x, 0, z, 0, 1, 0))
		wall = math.max(wall, at(x, 5, z, -math.cos(a), 0, -math.sin(a)))
	end
	return floor, wall, #lit
end
local bad = 0
for _, f in FADE do
	local function many(spots, tone, ambient, name)
		local F, Wa, n = {}, {}, 0
		for _, s in spots do local a, b, c = look(s, f[2], tone, ambient) table.insert(F, a) table.insert(Wa, b) n += c end
		table.sort(F) table.sort(Wa)
		local function q(t, k) return t[math.max(1, math.ceil(#t * k))] end
		print(string.format("%-6s %-10s floor %.2f usually, %.2f at most; walls %.2f usually, %.2f at most; %d lamps", f[1], name, q(F, 0.5), q(F, 1), q(Wa, 0.5), q(Wa, 1), n / #spots))
		return q(F, 0.5), q(F, 1), q(Wa, 0.5), q(Wa, 1)
	end
	math.randomseed(4)
	local yellow = {}
	while #yellow < 60 do local s = Place.spot(math.random(5, 114), math.random(5, 114)) if not Place.wet(s[1], s[2]) then table.insert(yellow, s) end end
	local _, yf, _, yw = many(yellow, linear(201, 180, 108), linear(0.47 * 255, 0.37 * 255, 0.18 * 255), "yellow")
	for i, a in Pools.areas do
		local spots = {}
		while #spots < 40 do local x, z = math.random() * (a[3] - a[1]) + a[1], math.random() * (a[4] - a[2]) + a[2] if Pools.floor(x, z) then table.insert(spots, { x, z }) end end
		local am = Glow.ambient
		local _, pf, _, pw = many(spots, linear(table.unpack(Glow.tile)), linear(am[1] * 255, am[2] * 255, am[3] * 255), Pools.plans[i].name)
		if pf > 1.1 * yf or pw > 1.25 * yw then bad += 1 print("  TOO BRIGHT") end
	end
end
print(bad == 0 and "all right" or bad .. " too bright")
if bad > 0 then require("@lune/process").exit(1) end
