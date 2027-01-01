-- lune run tests/light.luau : how bright floors, walls and ceilings come out on the screen, 0 to 255, with every lamp that reaches them.
-- The light is Roblox's Realistic: a lamp lights only what faces it, never the ceiling it hangs from.  Roblox does not say how strong its lamps are, and this has NOT been measured,
-- only reckoned from the old light (Soft), which was.  So it is tried with lamps half as strong and twice as strong as we think.
-- In the yellow rooms the lamps do nearly everything: light under them, dim between them, dark where they are dead, and next to nothing when the power is off.
local load = require("./load")
local Place, Pools, Rooms, Street, Power = load("shared/Place"), load("shared/Pools"), load("shared/Rooms"), load("shared/Street"), load("shared/Power")
local DRY, WIDE, NIGHT = 0.312, 0.272, 0.38 -- client Mood
local Glow = load("shared/Glow")
local function linear(v) return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
local function screen(v) return v >= 1 and 255 or math.floor(255 * (v <= 0.0031308 and v * 12.92 or 1.055 * v ^ (1 / 2.4) - 0.055)) end
local grid = {}
for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do for _, l in Rooms.at(px, pz).lamps do if l[3] > 0 then
	local g = Glow(l) g.x, g.z = l[1] + (g.off and g.off[1] or 0), l[2] + (g.off and g.off[2] or 0)
	local k = l[1] // 48 * 1000 + l[2] // 48
	grid[k] = grid[k] or {} table.insert(grid[k], g)
end end end end
local function bright(ambient, tile, x, y, z, nx, ny, nz, strong)
	local sum = 1.22 * linear(ambient)
	for i = x // 48 - 1, x // 48 + 1 do for j = z // 48 - 1, z // 48 + 1 do for _, g in grid[i * 1000 + j] or {} do
		local dx, dy, dz = g.x - x, g.y - y, g.z - z
		local d = math.sqrt(dx * dx + dy * dy + dz * dz)
		if d < g.range then
			local c = g.cone and math.clamp(((g.aim and -(dx * g.aim[1] + dy * g.aim[2] + dz * g.aim[3]) or dy) / d - g.cone[1]) / (g.cone[2] - g.cone[1]), 0, 1)
			local wide = (g.deep or g.round) and 1 or c and c * c * (3 - 2 * c) or math.clamp((dy / d - 0.17) / 0.25, 0, 1)
			sum += 1.38 * strong * g.power * wide * (1 - (d / g.range) ^ 4) ^ 2 * math.max(0, (dx * nx + dy * ny + dz * nz) / d) * linear(g.color[2])
		end
	end end end
	return sum * linear(tile / 255)
end
-- the green of the pictures (tools/materials.py), on average
local OVER = 2 ^ 0.1
local ok = true
-- the pool rooms, one line for each kind of light.  Lowest allowed (the darkest corner must still be there), middle from and to, and the brightest: sun on white tiles is the only thing that may be nearly white
local SHOULD = {
	day = { floor = { 40, 60, 215, 256 }, wall = { 40, 60, 190, 252 }, ceiling = { 35, 40, 120, 200 } },
	glow = { floor = { 20, 25, 90, 200 }, wall = { 20, 45, 190, 245 }, ceiling = { 20, 60, 200, 245 } },
	amber = { floor = { 15, 20, 110, 170 }, wall = { 15, 45, 190, 245 }, ceiling = { 15, 45, 200, 245 } },
	dim = { floor = { 30, 55, 190, 235 }, wall = { 30, 40, 160, 225 }, ceiling = { 30, 30, 90, 190 } },
	dark = { floor = { 15, 15, 80, 190 }, wall = { 15, 15, 130, 220 }, ceiling = { 15, 15, 150, 220 } },
}
for _, strong in { 0.5, 1, 2 } do
	for _, kind in { "day", "glow", "amber", "dim", "dark" } do
		math.randomseed(4)
		local t, a = { floor = {}, wall = {}, ceiling = {} }, Glow.kinds[kind].ambient[2]
		for i = 1, #Pools.areas do
			local q = Pools.areas[i]
			for x = q[1] + 1.5, q[3], 3 do for z = q[2] + 1.5, q[4], 3 do
				if Pools.light(x, z) ~= kind or not Pools.floor(x, z) or math.random() > 0.4 then continue end
				table.insert(t.floor, bright(a, Glow.tile[2], x, 0, z, 0, 1, 0, strong))
				local s = math.random(4)
				table.insert(t.wall, bright(a, Glow.tile[2], x, 1 + math.random() * 7, z, s == 1 and 1 or s == 2 and -1 or 0, 0, s == 3 and 1 or s == 4 and -1 or 0, strong))
				table.insert(t.ceiling, bright(a, Glow.tile[2], x, 11.9, z, 0, -1, 0, strong))
			end end
		end
		local words = {}
		for _, k in { "floor", "wall", "ceiling" } do
			table.sort(t[k])
			local function q(p) return screen(t[k][math.max(1, math.ceil(#t[k] * p))]) end
			local m = SHOULD[kind][k]
			table.insert(words, string.format("%s %3d %3d %3d", k, q(0.02), q(0.5), q(0.98)))
			if q(0.02) < m[1] * (strong < 1 and 0.8 or 1) or strong == 1 and (q(0.5) < m[2] or q(0.5) > m[3] or q(0.98) > m[4]) then ok = false words[#words] ..= " <- WRONG" end
		end
		print(string.format("lamps x%.1f  %-8s %s   (%d)", strong, kind, table.concat(words, "   "), #t.floor))
	end
end
-- the yellow rooms: on the floor and the walls, where it is light (Power.level), half dark, dark, and with the power off.  Lowest allowed, middle from and to, highest allowed
for _, strong in { 0.5, 1, 2 } do
	math.randomseed(4)
	local t = { light = {}, dim = {}, dark = {}, off = {} }
	for _ = 1, 9000 do
		local x, z = 20 + math.random() * 1400, 20 + math.random() * 1400
		if Pools.floor(x, z) or Street.inside(x, z) then continue end
		local lit, s = Power.level(x, z), math.random(4)
		local k = lit > 0.85 and "light" or lit > 0.25 and lit < 0.7 and "dim" or lit < 0.03 and "dark"
		if not k then continue end
		local function at(ambient, lamps)
			local wall = OVER * bright(ambient, 183, x, 1 + math.random() * 7, z, s == 1 and 1 or s == 2 and -1 or 0, 0, s == 3 and 1 or s == 4 and -1 or 0, lamps)
			return wall, OVER * bright(ambient, 125, x, 0, z, 0, 1, 0, lamps)
		end
		local a, b = at(DRY * (NIGHT + (1 - NIGHT) * lit), strong)
		table.insert(t[k], a) table.insert(t[k], b)
		a, b = at(DRY * NIGHT, 0)
		table.insert(t.off, a) table.insert(t.off, b)
	end
	local words = {}
	for _, w in { { "light", 60, 120, 205, 250 }, { "dim", 25, 50, 150, 240 }, { "dark", 8, 14, 45, 200 }, { "off", 8, 10, 28, 40 } } do
		local list = t[w[1]]
		table.sort(list)
		local lo, mid, hi = screen(list[math.ceil(#list * 0.02)]), screen(list[#list // 2]), screen(list[math.ceil(#list * 0.98)])
		local bad = strong == 1 and (lo < w[2] or mid < w[3] or mid > w[4] or hi > w[5])
		if bad then ok = false end
		table.insert(words, string.format("%s %d %d %d%s", w[1], lo, mid, hi, bad and " <- WRONG" or ""))
	end
	print(string.format("lamps x%.1f  yellow: %s", strong, table.concat(words, "   ")))
end
-- the street and the yard: dark between the lamps, but never so dark that you can't see where you walk, and nothing burnt out right under one
do
	local A, Y = Street.area, Street.yard
	math.randomseed(6)
	for _, strong in { 0.5, 1, 2 } do
		local words = {}
		for _, of in {
			{ "street carpet", WIDE, 163, function() return A[1] + 88 + math.random() * 50, A[2] + 6 + math.random() * 276 end, 2 ^ 0.1, 35, 40, 254 },
			{ "asphalt", WIDE, 78, function() return A[1] + 62 + math.random() * 20, A[2] + 6 + math.random() * 276 end, 2 ^ 0.1, 18, 30, 200 },
			{ "path", DRY, 130, function() return Y[1] + 52 + math.random() * 40, Y[2] + 2 + math.random() * 22 end, 2 ^ 0.1, 35, 60, 240 },
			{ "house", DRY, 163, function() return Y[1] + 2 + math.random() * 90, Y[2] + 59.2 end, 2 ^ 0.1, 40, 60, 244, wall = true },
		} do
			local t = {}
			for _ = 1, 1500 do
				local x, z = (of[4] :: any)()
				table.insert(t, (of[5] :: number) * bright(of[2], of[3], x, of.wall and 1 + math.random() * 7 or 0, z, 0, of.wall and 0 or 1, of.wall and -1 or 0, strong))
			end
			table.sort(t)
			local lo, mid, hi = screen(t[30]), screen(t[750]), screen(t[1470])
			local bad = strong == 1 and (lo < of[6] or mid < of[7] or hi > of[8])
			if bad then ok = false end
			table.insert(words, string.format("%s %d %d %d%s", of[1] :: string, lo, mid, hi, bad and " <- WRONG" or ""))
		end
		print(string.format("lamps x%.1f  %s", strong, table.concat(words, "   ")))
	end
end
-- the columns and arches have to wear the tiles too: without the picture they are plain white, and they were
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local ids = require("@lune/serde").decode("json", fs.readFile("assets/ids.json"))
for _, p in roblox.deserializeModel(fs.readFile("assets/Pool.rbxm"))[1]:GetChildren() do
	local s = p:FindFirstChildOfClass("SurfaceAppearance")
	if p.TextureContent.Uri ~= "rbxassetid://" .. ids.tile or not s or s.NormalMapContent.Uri ~= "rbxassetid://" .. ids.tile_n then ok = false print(p.Name .. " has no tiles on it") end
end
-- and the light has to be the one all of this is made for
local json = fs.readFile("default.project.json")
if not json:find('"Technology": "Future", "LightingStyle": "Realistic"', 1, true) then ok = false print("without a Technology Roblox loads the place as Soft") end
print(ok and "all right" or "not right")
if not ok then require("@lune/process").exit(1) end
