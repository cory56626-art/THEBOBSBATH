-- The level as a grid: which cells you can walk on, line of sight, and collision for the Pacer's body.
-- Cells are (x, z), 0-based; idx(x, z) = z * W + x + 1. World position of a cell's centre: ((x + 0.5) * cell, ...).
-- Pure Luau.

local Grid = {}
Grid.__index = Grid

local FLOOR, CABINET = 1, 4

function Grid.new(data: any)
	local g = setmetatable({
		W = data.W, H = data.H, cell = data.cell, tiles = data.tiles, data = data, pitch = data.pitch,
		cabinetAt = {} :: { [number]: any }, frontOf = {} :: { [number]: any },
	}, Grid)
	for _, c in data.cabinets do
		g.cabinetAt[c.idx] = c
		g.frontOf[c.front] = g.frontOf[c.front] or {}
		table.insert(g.frontOf[c.front], c)
	end
	-- the cells a wanderer can be in: floor, and the inside of a cabinet
	g.space = {}
	g.floors = {}
	for i = 1, g.W * g.H do
		local t = g.tiles[i]
		if t == FLOOR then
			table.insert(g.space, i)
			table.insert(g.floors, i)
		elseif t == CABINET then
			table.insert(g.space, i)
		end
	end
	-- 4-neighbour links through the space (a cabinet links only to the cell in front of it)
	g.links = {}
	for _, i in g.space do
		local x, z = g:xz(i)
		local l = {}
		if g.tiles[i] == CABINET then
			table.insert(l, g.cabinetAt[i].front)
		else
			for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local nx, nz = x + d[1], z + d[2]
				if g:walkable(nx, nz) then
					table.insert(l, g:idx(nx, nz))
				end
			end
			for _, c in g.frontOf[i] or {} do
				table.insert(l, c.idx)
			end
		end
		g.links[i] = l
	end
	return g
end

function Grid.idx(self: any, x: number, z: number): number
	return z * self.W + x + 1
end

function Grid.xz(self: any, i: number): (number, number)
	return (i - 1) % self.W, (i - 1) // self.W
end

function Grid.inside(self: any, x: number, z: number): boolean
	return x >= 0 and z >= 0 and x < self.W and z < self.H
end

function Grid.tile(self: any, x: number, z: number): number
	if x < 0 or z < 0 or x >= self.W or z >= self.H then
		return 0
	end
	return self.tiles[z * self.W + x + 1]
end

function Grid.walkable(self: any, x: number, z: number): boolean
	return self:tile(x, z) == FLOOR
end

function Grid.walkableIdx(self: any, i: number): boolean
	return self.tiles[i] == FLOOR
end

function Grid.opaque(self: any, x: number, z: number): boolean
	return self:tile(x, z) ~= FLOOR
end

function Grid.cellOf(self: any, wx: number, wz: number): (number, number)
	return math.floor(wx / self.cell), math.floor(wz / self.cell)
end

function Grid.idxAt(self: any, wx: number, wz: number): number
	local x, z = self:cellOf(wx, wz)
	return self:idx(math.clamp(x, 0, self.W - 1), math.clamp(z, 0, self.H - 1))
end

function Grid.center(self: any, x: number, z: number): (number, number)
	return (x + 0.5) * self.cell, (z + 0.5) * self.cell
end

function Grid.centerIdx(self: any, i: number): (number, number)
	local x, z = self:xz(i)
	return (x + 0.5) * self.cell, (z + 0.5) * self.cell
end

-- the macro room a cell belongs to
function Grid.roomOf(self: any, i: number): number
	local x, z = self:xz(i)
	local n = self.data.rooms and math.sqrt(#self.data.rooms) or 1
	local ri, rj = math.min(n - 1, x // self.pitch), math.min(n - 1, z // self.pitch)
	return rj * n + ri + 1
end

-- Line of sight between two world points: walks the cells the segment crosses (Amanatides-Woo). Any opaque cell
-- on the way, other than the end cell, blocks it. Passing exactly through a corner checks both side cells.
function Grid.los(self: any, ax: number, az: number, bx: number, bz: number): boolean
	local s = self.cell
	local x, z = math.floor(ax / s), math.floor(az / s)
	local tx, tz = math.floor(bx / s), math.floor(bz / s)
	if x == tx and z == tz then
		return true
	end
	local dx, dz = bx - ax, bz - az
	local stepX = if dx > 0 then 1 elseif dx < 0 then -1 else 0
	local stepZ = if dz > 0 then 1 elseif dz < 0 then -1 else 0
	local tMaxX = if stepX ~= 0 then (((if stepX > 0 then x + 1 else x) * s) - ax) / dx else math.huge
	local tMaxZ = if stepZ ~= 0 then (((if stepZ > 0 then z + 1 else z) * s) - az) / dz else math.huge
	local tDX = if stepX ~= 0 then s / math.abs(dx) else math.huge
	local tDZ = if stepZ ~= 0 then s / math.abs(dz) else math.huge
	for _ = 1, 400 do
		if math.abs(tMaxX - tMaxZ) < 1e-9 then
			-- through a corner: both side cells must be clear
			if self:opaque(x + stepX, z) or self:opaque(x, z + stepZ) then
				return false
			end
			x += stepX
			z += stepZ
			tMaxX += tDX
			tMaxZ += tDZ
		elseif tMaxX < tMaxZ then
			x += stepX
			tMaxX += tDX
		else
			z += stepZ
			tMaxZ += tDZ
		end
		if x == tx and z == tz then
			return true
		end
		if self:opaque(x, z) then
			return false
		end
	end
	return false
end

-- a body of radius r could travel straight from a to b
function Grid.clearPath(self: any, ax: number, az: number, bx: number, bz: number, r: number): boolean
	local dx, dz = bx - ax, bz - az
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return true
	end
	local px, pz = -dz / d * r, dx / d * r
	return self:los(ax, az, bx, bz) and self:los(ax + px, az + pz, bx + px, bz + pz)
		and self:los(ax - px, az - pz, bx - px, bz - pz) and self:walkable(self:cellOf(bx, bz))
end

-- push a circle of radius r out of every opaque cell it overlaps; returns the new position and whether it hit
function Grid.collide(self: any, x: number, z: number, r: number): (number, number, boolean)
	local s = self.cell
	local hit = false
	for _ = 1, 2 do
		local cx, cz = math.floor(x / s), math.floor(z / s)
		for gx = cx - 1, cx + 1 do
			for gz = cz - 1, cz + 1 do
				if self:opaque(gx, gz) then
					local minX, maxX, minZ, maxZ = gx * s, (gx + 1) * s, gz * s, (gz + 1) * s
					local nx, nz = math.clamp(x, minX, maxX), math.clamp(z, minZ, maxZ)
					local ddx, ddz = x - nx, z - nz
					local d2 = ddx * ddx + ddz * ddz
					if d2 < r * r then
						hit = true
						if d2 > 1e-8 then
							local d = math.sqrt(d2)
							x = nx + ddx / d * r
							z = nz + ddz / d * r
						else
							-- centre inside the cell: push out along the shallowest side
							local l, rr, t, b = x - minX, maxX - x, z - minZ, maxZ - z
							local m = math.min(l, rr, t, b)
							if m == l then
								x = minX - r
							elseif m == rr then
								x = maxX + r
							elseif m == t then
								z = minZ - r
							else
								z = maxZ + r
							end
						end
					end
				end
			end
		end
	end
	return x, z, hit
end

-- how many of a floor cell's 4 neighbours are walkable (3+ = a junction)
function Grid.exits(self: any, x: number, z: number): number
	local n = 0
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		if self:walkable(x + d[1], z + d[2]) then
			n += 1
		end
	end
	return n
end

return Grid
