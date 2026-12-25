-- What there is round about, and finding a thing by what somebody calls it. See pilot.luau.
--
-- A thing: { key = something that's only this one's, kind = "threat" | "door" | "window" | "item" | "search" | "knot" | "bed" | "place" | ...,
--   name = "zombie 2", id = its number in the game, ref = the game's own table or part for it, at = function(self) -> where to look at,
--   feet = function(self) -> where it stands, far = studs from your feet, here = function(self) -> is it still there }
return function(P, V3)
	local FLAT = V3.new(1, 0, 1)
	-- everything, nearest first
	function P:things()
		local s, out = self.s, {}
		local B = s.client("Body")
		local function add(t) t.far = ((t:feet() - B.feet) * FLAT).Magnitude table.insert(out, t) end
		for id, w in s.server("Brain").all do
			if not w.dead then
				add({ key = "w" .. id, kind = "threat", name = w.kind, id = id, ref = w,
					at = function() return s.client("Herd").part(id, "head") or w.pos + V3.new(0, 5, 0) end,
					feet = function() return w.pos end, here = function() return not w.dead and s.server("Brain").all[id] == w end })
			end
		end
		table.sort(out, function(a, b) return a.far < b.far end)
		return out
	end
	-- by name; nil if there's no such thing
	function P:find(name)
		local all = self:things()
		if name == "" or name == "nearest" then
			for _, t in all do if t.kind == "threat" then return t end end
			return nil
		end
		for _, t in all do if string.find(t.name, name, 1, true) then return t end end
		return nil
	end
	-- the same, but the line stops if there isn't one
	function P:want(name)
		local t = self:find(name)
		if not t then self:stop('there\'s no "' .. name .. '" that I can see') end
		return t
	end
end
