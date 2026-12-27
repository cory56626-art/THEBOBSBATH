-- lune run tools/ways.luau : measures the whole place for src/server/Ways.luau.  Run it whenever the rooms change
local fs = require("@lune/fs")
local load = require("../tests/load")
local Place = load("shared/Place")
local SIZE = 6
local MX, MZ = math.floor(Place.width / SIZE), math.floor(Place.depth / SIZE)
local COUNT = MX * MZ
local X, Z = {}, {}
for i = 0, MX - 1 do for j = 0, MZ - 1 do local k = i * MZ + j + 1 X[k], Z[k] = Place.push((i + 0.5) * SIZE, (j + 0.5) * SIZE, Place.girth + 0.1) end end
-- how far every little square of the walking grid is from one of them, in fifths of a square
local grid = Place.grid
local NX, NZ, free = grid.nx, grid.nz, grid.free
local STEPS = { { 1, 0, 5 }, { -1, 0, 5 }, { 0, 1, 5 }, { 0, -1, 5 }, { 1, 1, 7 }, { 1, -1, 7 }, { -1, 1, 7 }, { -1, -1, 7 } }
local cost = table.create(NX * NZ, 0)
local function flood(from: number)
	for i = 1, NX * NZ do cost[i] = 1e9 end
	cost[from] = 0
	local rows: { { number } } = { [0] = { from } }
	local at, left = 0, 1
	while left > 0 do
		local row = rows[at]
		if row then
			for _, c in row do
				left -= 1
				if cost[c] == at then
					local i, j = (c - 1) // NZ, (c - 1) % NZ
					for _, s in STEPS do
						local p, q = i + s[1], j + s[2]
						if p >= 0 and q >= 0 and p < NX and q < NZ then
							local e = p * NZ + q + 1
							local g = at + s[3]
							if free[e] and g < cost[e] and (s[3] == 5 or (free[i * NZ + q + 1] and free[p * NZ + j + 1])) then
								cost[e] = g
								local r = rows[g]
								if r then table.insert(r, e) else rows[g] = { e } end
								left += 1
							end
						end
					end
				end
			end
			rows[at] = nil :: any
		end
		at += 1
	end
end

local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local cell, dist, near, letters, bits, n, bit = {}, {}, {}, {}, {}, 0, 0
for k = 1, COUNT do cell[k] = grid.cell(X[k], Z[k]) end
for a = 1, COUNT do
	flood(cell[a])
	local list = {}
	for b = 1, COUNT do
		local d = cost[cell[b]] * grid.step / 5
		assert(d < 1e6, "there is no way between two squares")
		if a ~= b and math.abs(X[a] - X[b]) < 9 and math.abs(Z[a] - Z[b]) < 9 and d <= 11 then table.insert(list, b) end
		if b >= a then
			local q = math.clamp(math.round(d / 4), 0, 63)
			table.insert(letters, string.sub(abc, q + 1, q + 1))
			if Place.clear(X[a], Z[a], X[b], Z[b]) then bit += 2 ^ (n % 6) end
			n += 1
			if n % 6 == 0 then table.insert(bits, string.sub(abc, bit + 1, bit + 1)) bit = 0 end
		end
	end
	near[a] = '"' .. table.concat(list, " ") .. '"'
end
table.insert(bits, string.sub(abc, bit + 1, bit + 1))
local text, parts = table.concat(letters), {}
for i = 1, #text, 60000 do table.insert(parts, '"' .. string.sub(text, i, i + 59999) .. '"') end
fs.writeFile("src/server/WaysData.luau", "-- made by tools/ways.luau\nreturn {\n\tfar = {\n" .. table.concat(parts, ",\n") .. ",\n\t},\n\tview = \"" .. table.concat(bits) .. "\",\n\tnear = { " .. table.concat(near, ", ") .. " },\n}\n")
print(COUNT, "squares measured")
