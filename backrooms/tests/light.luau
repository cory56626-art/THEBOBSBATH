-- lune run tests/light.luau : how bright floors, walls and ceilings come out on the screen, 0 to 255, with every lamp that reaches them.
-- The light is Roblox's Realistic since version 145: a lamp lights only what faces it, never the ceiling it hangs from.  Roblox does not say how strong its lamps are, and
-- this has NOT been measured yet, only reckoned from the old light (Soft), which was.  So it is tried with lamps half as strong and twice as strong as we think:
-- even then nothing may burn out and nothing may drown.  That is why about half the light everywhere is the even one that comes from nowhere (ambient).
local load = require("./load")
local Place, Pools, Rooms = load("shared/Place"), load("shared/Pools"), load("shared/Rooms")
local Glow = load("shared/Glow")
local function linear(v) return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
local function screen(v) return v >= 1 and 255 or math.floor(255 * (v <= 0.0031308 and v * 12.92 or 1.055 * v ^ (1 / 2.4) - 0.055)) end
local grid = {}
for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do for _, l in Rooms.at(px, pz).lamps do if l[3] > 0 then
	local g = Glow(l) g.x, g.z = l[1], l[2]
	local k = l[1] // 48 * 1000 + l[2] // 48
	grid[k] = grid[k] or {} table.insert(grid[k], g)
end end end end
local function bright(ambient, tile, x, y, z, nx, ny, nz, strong)
	local sum = 1.22 * linear(ambient)
	for i = x // 48 - 1, x // 48 + 1 do for j = z // 48 - 1, z // 48 + 1 do for _, g in grid[i * 1000 + j] or {} do
		local dx, dy, dz = g.x - x, g.y - y, g.z - z
		local d = math.sqrt(dx * dx + dy * dy + dz * dz)
		if d < g.range then
			local wide = g.deep and 1 or math.clamp((dy / d - 0.17) / 0.25, 0, 1)
			sum += 1.38 * strong * g.power * wide * (1 - (d / g.range) ^ 4) ^ 2 * math.max(0, (dx * nx + dy * ny + dz * nz) / d) * linear(g.color[2])
		end
	end end end
	return sum * linear(tile / 255)
end
-- the green of the pictures (tools/materials.py), on average
local YELLOW = { ambient = 0.6, floor = 125, wall = 183, ceiling = 222, over = 2 ^ 0.1 }
local POOL = { ambient = Glow.ambient[2], floor = Glow.tile[2], wall = Glow.tile[2], ceiling = Glow.tile[2], over = 1 }
local ok = true
for _, strong in { 0.5, 1, 2 } do
	for i = 0, #Pools.areas do
		local of, a = i == 0 and YELLOW or POOL, Pools.areas[i] or { 300, 300, 700, 700 }
		math.randomseed(4)
		local t = { floor = {}, wall = {}, ceiling = {} }
		while #t.floor < 1200 do
			local x, z = math.random() * (a[3] - a[1]) + a[1], math.random() * (a[4] - a[2]) + a[2]
			if (i == 0) ~= (Pools.floor(x, z) ~= nil) then
				table.insert(t.floor, of.over * bright(of.ambient, of.floor, x, 0, z, 0, 1, 0, strong))
				local s = math.random(4)
				table.insert(t.wall, of.over * bright(of.ambient, of.wall, x, 1 + math.random() * 7, z, s == 1 and 1 or s == 2 and -1 or 0, 0, s == 3 and 1 or s == 4 and -1 or 0, strong))
				table.insert(t.ceiling, of.over * bright(of.ambient, of.ceiling, x, 9, z, 0, -1, 0, strong))
			end
		end
		local words = {}
		for _, k in { "floor", "wall", "ceiling" } do
			table.sort(t[k])
			local function q(p) return screen(t[k][math.max(1, math.ceil(#t[k] * p))]) end
			table.insert(words, string.format("%s %3d %3d %3d", k, q(0.02), q(0.5), q(0.98)))
			if q(0.5) > 250 or q(0.5) < 120 or strong == 1 and (q(0.98) > 247 or q(0.5) < 135 or q(0.5) > 210) then ok = false words[#words] ..= " <- WRONG" end
		end
		print(string.format("lamps x%.1f  %-8s %s", strong, i == 0 and "yellow" or Pools.plans[i].name, table.concat(words, "   ")))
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
