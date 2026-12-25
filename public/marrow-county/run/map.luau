-- A small map from above, of what's been seen: for ../map.js to draw. See pilot.luau.
-- All in studs, x east and z south, one decimal. yaw and a are degrees round from north, left more than nought, as the game has it.
--   { x, z, yaw, r = how far out it's worth drawing, room = where you are,
--     houses = { { name, x0, z0, x1, z1 } }: the outsides of buildings near;  rooms = { { name, x0, z0, x1, z1, 1 if you're in it } }: ones you've seen
--     walls = { x0, z0, x1, z1, x0, ... },  ways = { { "d" | "w" | "a" | "b", x0, z0, x1, z1, boards, 1 if it's broken, name } }: a door's line is where its leaf is now
--     road = { { x, z, x, z, ... }, ... },  things = { { kind, x, z, name } },  foes = { { name, x, z, a, 1 if it's after you, 1 if it's on the floor, 1 if it's a goat } } }
return function(P, V3)
	local floor, max, min, abs = math.floor, math.max, math.min, math.abs
	local function d1(n) return floor(n * 10 + 0.5) / 10 end
	local LETTER = { door = "d", window = "w", arch = "a", bars = "b" }
	local SHOW = { item = true, search = true, drink = true, ladder = true, bench = true, bed = true, chest = true, knot = true, bell = true, chain = true, thing = true }

	-- a building's walls with the gaps left out, in the world, each with the rooms either side of it. Worked out once
	local function walls(self, b)
		if b.walls then return b.walls end
		local out = {}
		for _, w in b.nav.built.walls do
			local t0, long = 0, if w.along == "x" then w.x1 - w.x0 else w.z1 - w.z0
			local function put(from, to)
				if to - from < 0.1 then return end
				local p, q
				if w.along == "x" then p, q = V3.new(w.x0 + from, 0, w.z0), V3.new(w.x0 + to, 0, w.z0) else p, q = V3.new(w.x0, 0, w.z0 + from), V3.new(w.x0, 0, w.z0 + to) end
				p, q = b.nav.cf * p, b.nav.cf * q
				table.insert(out, { a = b.house * 100 + w.neg, b = b.house * 100 + w.pos, d1(p.X), d1(p.Z), d1(q.X), d1(q.Z) })
			end
			for _, s in w.spans do put(t0, s.t0) t0 = max(t0, s.t1) end
			put(t0, long)
		end
		b.walls = out
		return out
	end
	local function box(b, r)
		local p, q = b.nav.cf * V3.new(r.x0, 0, r.z0), b.nav.cf * V3.new(r.x1, 0, r.z1)
		return d1(min(p.X, q.X)), d1(min(p.Z, q.Z)), d1(max(p.X, q.X)), d1(max(p.Z, q.Z))
	end

	function P:map()
		local s = self.s
		if not s.ready then return nil end
		local all = self:things()
		local B = s.client("Body")
		local x, z = B.feet.X, B.feet.Z
		local cell = self:cell()
		local reach = if cell > 0 then 24 else 40
		local far = reach * 1.45 -- (into the corners)
		local map = { x = d1(x), z = d1(z), yaw = floor(math.deg(B.yaw) % 360), r = reach, room = self:placeName(cell), houses = {}, rooms = {}, walls = {}, ways = {}, road = {}, things = {}, foes = {} }
		local function near(px, pz, by) return abs(px - x) < far + (by or 0) and abs(pz - z) < far + (by or 0) end

		for id, b in self.builds do
			local h = b.nav
			if near(h.at.X, h.at.Z, h.wide) then
				local n = { b.name, box(b, h.built) }
				table.insert(map.houses, n)
				local any = false
				for _, r in b.rooms do
					if r.seen then
						any = true
						local t = { r.name, box(b, r.room) }
						if r.cell == cell then t[6] = 1 end
						table.insert(map.rooms, t)
					end
				end
				if any then
					local function known(c) local r = self.rooms[c] return r ~= nil and r.seen == true end
					for _, w in walls(self, b) do
						if known(w.a) or known(w.b) then for i = 1, 4 do table.insert(map.walls, w[i]) end end
					end
				end
				for _, t in b.ways do
					if t.seen then
						local w = t.way
						local p, q = w.at * V3.new(-w.width / 2, 0, 0), w.at * V3.new(w.width / 2, 0, 0)
						if t.kind == "door" and not t.broken and w.leaf then
							local leaf = s.client("Doors").leafAt(w)
							p, q = leaf * V3.new(-w.size.X / 2, 0, 0), leaf * V3.new(w.size.X / 2, 0, 0)
						end
						table.insert(map.ways, { LETTER[t.kind], d1(p.X), d1(p.Z), d1(q.X), d1(q.Z), t.boards, if t.broken or (t.kind == "window" and not t.glass) then 1 else 0, if t.kind == "window" then "window " .. t.num elseif t.kind == "arch" then "" else t.name })
					end
				end
			end
		end

		if cell == 0 then
			for _, line in self.roads do
				local run = nil
				for i, p in line do
					if near(p.X, p.Z, 14) then
						if not run then
							run = {}
							table.insert(map.road, run)
							local was = line[i - 1]
							if was then table.insert(run, floor(was.X)) table.insert(run, floor(was.Z)) end
						end
						table.insert(run, floor(p.X))
						table.insert(run, floor(p.Z))
					elseif run then
						table.insert(run, floor(p.X))
						table.insert(run, floor(p.Z))
						run = nil
					end
				end
			end
		end

		local n = 0
		for _, t in all do
			if t.kind == "threat" or t.kind == "goat" then
				-- (seen lately, or near enough to hear, or it's after you)
				if (t.far < 120 and self.clock - t.last < 10 or t.far < 40 or t.knows) and #map.foes < 16 then
					local p, f = t.w.pos, t.w.face
					table.insert(map.foes, { t.name, d1(p.X), d1(p.Z), if f then floor(math.deg(math.atan2(-f.X, -f.Z)) % 360) else 0, if t.knows then 1 else 0, if t.down then 1 else 0, if t.kind == "goat" then 1 else 0 })
				end
			elseif n < 32 and (SHOW[t.kind] or t.name == "porch" or t.name == "bridge") then
				local p = t:at()
				if near(p.X, p.Z) then
					n += 1
					table.insert(map.things, { t.kind, d1(p.X), d1(p.Z), t.name })
				end
			end
		end
		return map
	end
end
