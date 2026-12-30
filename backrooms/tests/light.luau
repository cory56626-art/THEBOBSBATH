-- lune run tests/light.luau : how bright the floor, the walls and the columns of the pool rooms come out on the screen, 0 to 255, with every lamp that reaches them.
-- Roblox does not say how its lamps fade, so this is measured: pixels of a recording on an iPad (30 December), in rooms whose every lamp we know.  It comes within 7 in 100 of them.
-- What it said about the pool rooms as they were in that recording ("far too bright", and they were) is worked out too: if that no longer fails, this test is broken
local load = require("./load")
local Place, Pools, Rooms = load("shared/Place"), load("shared/Pools"), load("shared/Rooms")
local Glow = load("shared/Glow")
local GAIN, EDGE, WIDE, OFF, FLAT, FALL = 0.8, 0.17, 0.4, 4, 8, 2.75
local function linear(v) return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
local function screen(v) return v >= 1 and 255 or math.floor(255 * (v <= 0.0031308 and v * 12.92 or 1.055 * v ^ (1 / 2.4) - 0.055)) end
local function lamps(of)
	local out = {}
	for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do if Pools.of(px, pz) then for _, l in Rooms.at(px, pz).lamps do if l[3] > 0 and l.y then
		local g = of(l) g.x, g.z = l[1], l[2] table.insert(out, g)
	end end end end end
	return out
end
-- green, the brightest of the three, at a spot facing nx, ny, nz
local function bright(all, x, y, z, nx, ny, nz)
	local sum = 0.18 * linear(Glow.ambient[2]) / linear(0.42)
	x, y, z = x + nx * OFF, y + ny * OFF, z + nz * OFF
	for _, g in all do
		local dx, dy, dz = g.x - x, g.y - y, g.z - z
		local d = math.sqrt(dx * dx + dy * dy + dz * dz)
		if d < g.range then
			local wide = g.deep and 1 or math.max(0, (dy / d - EDGE) / (1 - EDGE)) ^ WIDE
			sum += GAIN * g.power * wide * (1 - (d / g.range) ^ FLAT) ^ FALL * g.color[2] / 0.957
		end
	end
	return sum * linear(Glow.tile[2] / 255)
end
local function try(name, of)
	local all, worst, least = lamps(of), 0, 255
	for i, a in Pools.areas do
		math.randomseed(4)
		local F, Wa = {}, {}
		while #F < 1500 do
			local x, z = math.random() * (a[3] - a[1]) + a[1], math.random() * (a[4] - a[2]) + a[2]
			if Pools.floor(x, z) then
				table.insert(F, bright(all, x, 0, z, 0, 1, 0))
				-- a wall or a column could stand right here, facing any of the four ways
				local s = math.random(4)
				table.insert(Wa, bright(all, x, 1 + math.random() * 7, z, s == 1 and 1 or s == 2 and -1 or 0, 0, s == 3 and 1 or s == 4 and -1 or 0))
			end
		end
		table.sort(F) table.sort(Wa)
		local function q(t, k) return screen(t[math.max(1, math.ceil(#t * k))]) end
		print(string.format("%-6s %-10s floor %3d darkest, %3d usually, %3d brightest; walls %3d, %3d, %3d", name, Pools.plans[i].name, q(F, 0.02), q(F, 0.5), q(F, 0.99), q(Wa, 0.02), q(Wa, 0.5), q(Wa, 0.99)))
		worst, least = math.max(worst, q(F, 0.99), q(Wa, 0.99)), math.min(least, q(F, 0.5), q(Wa, 0.5))
	end
	return worst, least
end
local was = try("then", function(l) return { y = l.y, power = l.deep and 0.35 or 0.16 + l.y * 0.027, range = l.deep and 40 or math.min(60, l.y + 19), color = { 0, 0.957, 0 }, deep = l.deep } end)
local worst, least = try("now", Glow)
-- the columns and arches have to wear the tiles too: without the picture they are plain white, and they were
local fs, roblox = require("@lune/fs"), require("@lune/roblox")
local tile, bare = "rbxassetid://" .. require("@lune/serde").decode("json", fs.readFile("assets/ids.json")).tile, 0
for _, p in roblox.deserializeModel(fs.readFile("assets/Pool.rbxm"))[1]:GetChildren() do if p.TextureContent.Uri ~= tile then bare += 1 print(p.Name .. " has no tiles on it") end end
local ok = bare == 0 and was == 255 and worst < 235 and least > 140
print(ok and "all right" or was < 255 and "this test cannot see it any more" or worst >= 235 and "too bright" or least <= 140 and "too dark" or "not right")
if not ok then require("@lune/process").exit(1) end
