--!strict
--!native
-- The map in his head.  The place cut into 6 stud squares: how far it is to walk from any one to any other, and which can see each other.
-- Worked out ahead of time by tools/ways.luau, because it takes seconds; run that again whenever the rooms change.
local Shared = script.Parent.Parent:FindFirstChild("ReplicatedStorage") or game:GetService("ReplicatedStorage")
local Place = require(Shared:WaitForChild("Shared"):WaitForChild("Place"))

local SIZE = 6
local MX, MZ = math.floor(Place.width / SIZE), math.floor(Place.depth / SIZE)
local COUNT = MX * MZ
local Ways = { count = COUNT, x = table.create(COUNT, 0), z = table.create(COUNT, 0), near = table.create(COUNT) }
local far, view = buffer.create(COUNT * COUNT), buffer.create(COUNT * COUNT)
local X, Z = Ways.x, Ways.z
for i = 0, MX - 1 do
	for j = 0, MZ - 1 do
		local k = i * MZ + j + 1
		X[k], Z[k] = Place.push((i + 0.5) * SIZE, (j + 0.5) * SIZE, Place.girth + 0.1)
	end
end

function Ways.at(x: number, z: number): number
	return math.clamp(math.floor(x / SIZE), 0, MX - 1) * MZ + math.clamp(math.floor(z / SIZE), 0, MZ - 1) + 1
end
-- studs on foot (255: that far or more)
function Ways.far(a: number, b: number): number
	return buffer.readu8(far, (a - 1) * COUNT + b - 1)
end
function Ways.sees(a: number, b: number): boolean
	return buffer.readu8(view, (a - 1) * COUNT + b - 1) == 1
end

do
	-- far: one letter for every pair of squares a <= b; view: six yes-or-noes to a letter
	local data = require(script.Parent:WaitForChild("WaysData"))
	local CODE = {}
	local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, 64 do CODE[string.byte(abc, i)] = i - 1 end
	local f, v = buffer.fromstring(table.concat(data.far)), buffer.fromstring(data.view)
	local n = 0
	for a = 0, COUNT - 1 do
		for b = a, COUNT - 1 do
			local d = CODE[buffer.readu8(f, n)] * 4
			local s = bit32.extract(CODE[buffer.readu8(v, n // 6)], n % 6)
			buffer.writeu8(far, a * COUNT + b, d)
			buffer.writeu8(far, b * COUNT + a, d)
			buffer.writeu8(view, a * COUNT + b, s)
			buffer.writeu8(view, b * COUNT + a, s)
			n += 1
		end
	end
	for a = 1, COUNT do
		local list = {}
		for b in string.gmatch(data.near[a], "%d+") do table.insert(list, tonumber(b)) end
		Ways.near[a] = list
	end
end

-- the squares to go through from a to b, where standing in a square costs dear(square) times as much
function Ways.route(a: number, b: number, dear: (number) -> number): { number }
	local g, back, shut = { [a] = 0 }, {}, {}
	local open = { a }
	while #open > 0 do
		local bi, best = 1, math.huge
		for i, c in open do
			local f = g[c] + Ways.far(c, b)
			if f < best then best, bi = f, i end
		end
		local c = open[bi]
		open[bi] = open[#open]
		open[#open] = nil
		if c == b then break end
		if not shut[c] then
			shut[c] = true
			for _, n in Ways.near[c] do
				if not shut[n] then
					local q = g[c] + Ways.far(c, n) * dear(n)
					if q < (g[n] or math.huge) then
						if not g[n] then table.insert(open, n) end
						g[n], back[n] = q, c
					end
				end
			end
		end
	end
	local out, c = {}, b
	while c and c ~= a do
		table.insert(out, 1, c)
		c = back[c]
	end
	return out
end

return Ways
