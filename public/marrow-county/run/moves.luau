-- Moves that aren't fighting: getting about, doors, picking up, hands and pockets. See pilot.luau.
--
-- For the other files:  P:walk(to, near, how, face)   on foot, round whatever's in the way and in at the doors. True, or false and why
--                       P:reach(x, how)               to where a thing (around.luau) can be used from
--                       P:wield(i)                    has what's in that slot in your hand, and up
--                       P:load()                      feeds the gun, and waits till it's done
-- Those give back false and a reason if it can't be done; only the words themselves stop the line.
return function(P, V3)
	local V = P.verbs
	local rad, pi = math.rad, math.pi
	local FLAT, UP = V3.new(1, 0, 1), V3.new(0, 1, 0)
	local function wrap(a) return (a + pi) % (2 * pi) - pi end
	local function flat(v) return (v * FLAT).Magnitude end
	local function secs(c, or_) return math.clamp(c.n or or_, 0.05, 30) end
	local function body(p) return p.s.client("Body") end
	local function the(x) return if string.find(x.name, "%d$") then x.name else "the " .. x.name end

	-- What's what -------------------------------------------------------------------------------------------------------------

	-- a door or a window: what the player's side has for it, and what the server has
	local function wayOf(p, x)
		if x.kind ~= "door" and x.kind ~= "window" then return nil end
		return p.s.client("Doors").by[x.id], p.s.server("Openings").by[x.id]
	end
	local LOOSE = { threat = true, door = true, window = true, place = true, arch = true, bars = true }
	-- the part it is, if it's a part
	local function partOf(x)
		if LOOSE[x.kind] or not x.ref then return nil end
		local ok, on = pcall(function() return x.ref.Position and x.ref.Size and x.ref end)
		return if ok then on else nil
	end
	local function cast(p, from, d)
		local was = p.e.cx
		p.e.cx = "client"
		local hit = body(p).cast(from, d)
		p.e.cx = was
		return hit
	end
	-- nothing in between, the way the game asks it
	local function sight(p, at, on, eye)
		eye = eye or body(p).cf.Position
		local hit = cast(p, eye, at - eye)
		return hit == nil or (on ~= nil and hit.Instance == on) or (hit.Position - at).Magnitude < 1.1
	end
	local function middle(w) return w.at * V3.new(0, math.clamp((w.sill + w.head) / 2, 3.2, 5), 0) end
	local function where(p, x)
		local w = wayOf(p, x)
		if w then return middle(w) end
		local on = partOf(x)
		return if on then on.Position else x:at()
	end
	-- could you do something about it from here?
	local function handy(p, x, close)
		local B = body(p)
		local w, st = wayOf(p, x)
		if w then
			local cell, q = p.s.shared("Nav").near(B.feet), w.at:PointToObjectSpace(B.feet)
			if cell ~= st.way.a and cell ~= st.way.b then return false end
			return math.abs(q.Z) > 1.3 and math.abs(q.Z) < (close or 5) and math.abs(q.X) < w.width / 2 + (if close then 0.4 else 1.5)
		elseif x.kind == "threat" then
			return flat(x:feet() - B.feet) < 7
		elseif x.kind == "place" or x.kind == "arch" then
			return flat(x:feet() - B.feet) < 1.6
		end
		local on, at = partOf(x), where(p, x)
		if x.kind == "knot" then return (on.Position - B.cf.Position).Magnitude < (close or 7.5) and p.s.shared("Nav").near(B.feet) == p.s.shared("Nav").near(x:feet()) end
		local most = close or (if x.kind == "item" then 7 else 5 + (if on then on.Size.Magnitude * 0.3 else 0))
		return (at - B.cf.Position).Magnitude < most and sight(p, at, on)
	end
	-- where to stand for it
	local function stand(p, x, gap)
		local _, st = wayOf(p, x)
		if not st then return function() return x:feet() end end
		local Nav, feet = p.s.shared("Nav"), body(p).feet
		local w, here = st.way, p.s.shared("Nav").near(body(p).feet)
		local cell
		if here == w.a or here == w.b then
			cell = here
		elseif w.a == 0 or w.b == 0 then
			cell = if here // 100 == math.max(w.a, w.b) // 100 then math.max(w.a, w.b) else 0
		else
			cell = if flat(Nav.beside(w, w.a, 3) - feet) < flat(Nav.beside(w, w.b, 3) - feet) then w.a else w.b
		end
		local at = Nav.beside(w, cell, gap or 3)
		return function() return at end
	end

	-- Getting about -------------------------------------------------------------------------------------------------------------

	local FEET = { "W", "A", "S", "D", "LeftShift" }
	local function halt(p) for _, k in FEET do p:hold(k, false) end end
	-- a quick press
	local function tap(p, k) p:hold(k, true) p:wait(0.06) p:hold(k, false) end
	-- the keys that take you this way (a yaw), whichever way you're looking
	local function steer(p, yaw, run)
		local off = wrap(yaw - body(p).yaw)
		local c, s = math.cos(off), math.sin(off)
		p:hold("W", c > 0.38) p:hold("S", c < -0.38) p:hold("A", s > 0.38) p:hold("D", s < -0.38)
		p:hold("LeftShift", run and c > 0.75)
	end
	local function blocked(p, yaw, long)
		local f = V3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local r, feet = V3.new(-f.Z, 0, f.X), body(p).feet
		for _, h in { 1.5, 3.4 } do
			for _, side in { -0.8, 0.8 } do
				local hit = cast(p, feet + UP * h + r * side, f * long)
				if hit and math.abs(hit.Normal.Y) < 0.6 then return true end
			end
		end
		return false
	end
	local ROUND = { 0.5, -0.5, 1, -1, 1.5, -1.5 }
	-- sprinting leaves off before your breath's gone, and starts again once some of it's back
	local function wind(p)
		local e = body(p).effort
		if e > 0.9 then p.winded = true elseif e < 0.5 then p.winded = false end
		return not p.winded
	end
	local function up(p)
		local B = body(p)
		local ok = p:wait(6, function(t)
			if not B.bed then return true end
			if t % 0.5 < p.dt then p:hold("C", true) elseif t % 0.5 > 0.1 then p:hold("C", false) end
			return false
		end)
		p:hold("C", false)
		return ok
	end
	local function posture(p, down)
		local B = body(p)
		if B.crouched == down then return true end
		tap(p, "C")
		return p:wait(0.35, function() return B.crouched == down end) and not p:wait(0.1, function() return B.crouched ~= down end)
	end

	-- the farmhouse porch has railings, and the game's own way-finding is for things that don't mind them
	local STEPS = V3.new(1.5, 0, 25)
	local function porch(at) return at.Z > 15.2 and at.Z < 21.6 and at.X > -12.5 and at.X < 10.5 end

	-- the way there, for somebody who can open a door: a shut one's hardly out of the way, a boarded one's the last resort
	local function route(p, from, to)
		local was = {}
		for _, st in p.s.server("Openings").all do
			local w = st.way
			if w.cost < 900 and w.kind ~= "window" then
				was[w] = w.cost
				w.cost = if next(st.boards) then 500 elseif w.shut then 6 else 1
			end
		end
		local Nav = p.s.shared("Nav")
		local function long(at, list) local n = 0 for _, leg in list do n += flat(leg.at - at) at = leg.at end return n end
		local ok, legs = pcall(function()
			local c0 = Nav.near(from)
			if c0 == 0 or Nav.near(to) ~= 0 then return Nav.path(from, to, 1, "doors") end
			-- going out, the game takes whichever way out is nearest, wherever you're off to. This counts the rest of it as well
			local best, least = nil, 1e9
			for _, st in p.s.server("Openings").all do
				local w = st.way
				local inner = math.max(w.a, w.b)
				if math.min(w.a, w.b) == 0 and inner // 100 == c0 // 100 and w.kind ~= "window" and w.cost < 900 and w.width >= 2.4 then
					local a, b = Nav.beside(w, inner, 1.7), Nav.beside(w, 0, 1.7)
					local one, two = Nav.path(from, a, 1, "doors"), Nav.path(b, to, 1, "doors")
					local n = long(from, one) + w.cost + long(b, two)
					if n < least then
						least, best = n, one
						table.insert(best, { at = b, way = w })
						for _, leg in two do table.insert(best, leg) end
					end
				end
			end
			return best or Nav.path(from, to, 1, "doors")
		end)
		for w, cost in was do w.cost = cost end
		return if ok and #legs > 0 then legs else { { at = to } }
	end

	local function named(p, st)
		for _, t in p:things() do if (t.kind == "door" or t.kind == "window") and t.id == st.o.id then return t.name end end
		return "door"
	end
	-- a shut door on the way: opens it, without breaking step more than it has to. True, or false and why
	local function through(p, st, how)
		local I, w, B = p.s.client("Interact"), p.s.client("Doors").by[st.o.id], body(p)
		if next(st.boards) then return false, "the " .. named(p, st) .. " is boarded up" end
		local at, from = middle(w), p.clock
		while w.kind == "door" and not st.broken and st.open < 0.3 do
			p:turn(at, 14)
			local c = I.choice
			if c and c.way == w and not I.active then
				if c.key == "door" .. w.id then
					-- (thrown open at a run it's heard all over; anybody else eases up first)
					if how ~= "run" then halt(p) p:wait(0.3, function() p:turn(at, 14) return B.speed < 9.5 end) end
					tap(p, "E")
					if p:wait(0.4, function() return st.open >= 0.3 end) then return true end
				elseif string.find(c.key, "brace") then
					halt(p)
					return false, "something's trying to get in at the " .. named(p, st)
				end
			end
			local q = w.at:PointToObjectSpace(B.feet)
			if math.abs(q.Z) > 3 then steer(p, math.atan2(-(at - B.feet).X, -(at - B.feet).Z), false) else halt(p) end
			if p.clock - from > 3 then halt(p) return false, "the " .. named(p, st) .. " won't open" end
			coroutine.yield()
		end
		return true
	end

	-- to: a function that gives where to. near: one that says that'll do. how: "go", "run", "sneak". face: one that gives what to have
	-- in front of you by the time you're there
	function P:walk(to, near, how, face)
		local p, s = self, self.s
		local B, Nav, Openings = s.client("Body"), s.shared("Nav"), s.server("Openings")
		if near and near() then return true end
		if B.bed and not up(p) then return false, "you can't get up" end
		if how == "sneak" then posture(p, true) elseif how ~= "run" and B.crouched then posture(p, false) end
		local legs, tail, i, goal
		local function plan()
			goal, i = to(), 1
			legs = route(p, B.feet, goal)
			-- up on to the porch, or off it, by the steps
			local k, was = 1, B.feet
			while k <= #legs do
				local at = legs[k].at
				if not legs[k].way and porch(was) ~= porch(at) and math.abs((if porch(was) then was else at).X - STEPS.X) < 30 and Nav.cell(was) == 0 and was.Z > 15 then
					table.insert(legs, k, { at = STEPS })
					if porch(at) and was.Z < 24 then table.insert(legs, k, { at = V3.new(was.X, 0, 26) }) k += 1 end
					k += 1
				end
				was = at
				k += 1
			end
			tail = {}
			tail[#legs] = 0
			for n = #legs - 1, 1, -1 do tail[n] = tail[n + 1] + flat(legs[n + 1].at - legs[n].at) end
		end
		plan()
		local best, since, jog, dodge = 1e9, p.clock, p.clock, 1
		local ok, why = true, nil
		while true do
			if near and near() then break end
			if not s.me.alive or s.me.down then ok, why = false, "you're down" break end
			local g = to()
			if flat(g - goal) > 2 then
				best += flat(g - goal)
				plan()
			end
			local leg = legs[i]
			local d = (leg.at - B.feet) * FLAT
			local far = d.Magnitude
			if far < (if i == #legs then 0.6 else 1.3) then
				if i == #legs then break end
				i += 1
				continue
			end
			for k = i, math.min(i + 2, #legs) do
				local w = legs[k].way
				if w and w.shut and flat(w.pos - B.feet) < 6 then
					for _, st in Openings.all do
						if st.way == w then ok, why = through(p, st, how) end
					end
					since, jog = p.clock, p.clock
				end
			end
			if not ok then break end
			local left = far + tail[i]
			if left < best - 0.3 then best, since, jog = left, p.clock, p.clock end
			if p.clock - since > 4 then ok, why = false, "stuck" break end
			local yaw = math.atan2(-d.X, -d.Z)
			-- round what's in front of you
			if far > 1.5 and not leg.way then
				local long = math.min(2.6, far)
				if blocked(p, yaw, long) then
					for _, o in ROUND do
						if not blocked(p, yaw + o * dodge, long) then
							yaw += o * dodge
							if o < 0 then dodge = -dodge end
							break
						end
					end
				end
			end
			if p.clock - jog > 0.7 then
				-- caught on something: off to one side of it, and look again
				jog = p.clock
				dodge = -dodge
				p:hold("LeftShift", false)
				p:wait(0.35, function() steer(p, yaw + 1.7 * dodge, false) end)
				plan()
				coroutine.yield()
				continue
			end
			local at = face and left < 8 and face()
			if at and not sight(p, at, nil) then at = nil end
			if at then p:turn(at, 9) else p:turn(B.cf.Position + V3.new(-math.sin(yaw), -0.08, -math.cos(yaw)) * 8, 9) end
			steer(p, yaw, how == "run" and left > 4 and wind(p))
			coroutine.yield()
		end
		halt(p)
		return ok, why
	end

	-- somewhere else to have a go at it from
	local function sideways(p, x, how)
		local Nav, B = p.s.shared("Nav"), body(p)
		local w, st = wayOf(p, x)
		if w then
			local q = w.at:PointToObjectSpace(B.feet)
			local spot = w.at * V3.new((if q.X > 0 then -0.6 else 0.6), 0, if q.Z > 0 then 2.4 else -2.4)
			return p:walk(function() return spot end, nil, how, function() return middle(w) end)
		end
		local on, at = partOf(x), where(p, x)
		local cell, list = Nav.near(x:feet()), {}
		local r = 2.6 + (if on then math.max(on.Size.X, on.Size.Z) / 2 else 0)
		for k = 0, 11 do
			local q = V3.new(at.X + math.cos(k * pi / 6) * r, B.feet.Y, at.Z + math.sin(k * pi / 6) * r)
			if Nav.near(q) == cell and flat(q - B.feet) > 1.5 and sight(p, at, on, q + UP * 4.6) then table.insert(list, q) end
		end
		table.sort(list, function(a, b) return flat(a - B.feet) < flat(b - B.feet) end)
		for k = 1, math.min(2, #list) do
			p:walk(function() return list[k] end, nil, how, function() return at end)
			if handy(p, x) then return true end
		end
		return false
	end

	function P:reach(x, how, close)
		if handy(self, x, close) then return true end
		local ok, why = self:walk(stand(self, x, close and math.min(3, close - 0.5)), function() return handy(self, x, close) end, how or "go", function() return where(self, x) end)
		if handy(self, x, close) then return true end
		if x.kind == "place" or x.kind == "arch" then return ok and flat(x:feet() - body(self).feet) < 4, why end
		if (ok or why == "stuck") and x.kind ~= "threat" and (x:feet() - body(self).feet).Magnitude < 14 and sideways(self, x, how) then return true end
		return false, if ok or why == "stuck" then "I can't get to " .. the(x) else why
	end

	-- directly away from something, till there's a good way between you
	local function away(p, x, n)
		local B = body(p)
		local far0, from, turned = flat(x:feet() - B.feet), p.clock, 0
		if B.bed then up(p) end
		p:wait(n or 6, function()
			local d = (B.feet - x:feet()) * FLAT
			if not n and d.Magnitude > math.max(26, far0 + 12) then return true end
			local yaw = math.atan2(-d.X, -d.Z)
			for _, o in { 0, 0.5, -0.5, 1, -1, 1.4, -1.4 } do
				if not blocked(p, yaw + o, 5) then yaw += o break end
			end
			p:turn(B.cf.Position + V3.new(-math.sin(yaw), -0.05, -math.cos(yaw)) * 8, 11)
			steer(p, yaw, wind(p))
			return false
		end)
		halt(p)
		p:note(string.format("%d studs from %s now", math.floor(flat(x:feet() - B.feet)), the(x)))
	end

	local DIRS = { forward = "W", forwards = "W", ahead = "W", back = "S", backward = "S", backwards = "S", left = "A", right = "D" }
	local function plain(p, k, n, run)
		p:hold(k, true)
		p:wait(n, function() if run then p:hold("LeftShift", wind(p)) end end)
		halt(p)
	end
	local function goer(how)
		return function(p, c)
			local w = c.words[1]
			if how == "sneak" and (tonumber(c.name) or DIRS[w] or c.name == "") then posture(p, true) end
			if c.name == "" or tonumber(c.name) then return plain(p, "W", secs(c, 1), how == "run") end
			if DIRS[w] and (#c.words == 1 or tonumber(c.words[2])) then return plain(p, DIRS[w], secs(c, 1), how == "run") end
			if w == "away" then
				local rest = string.gsub(string.gsub(string.gsub(c.name, "^away%s*", ""), "^from%s*", ""), "%s*%d+$", "")
				return away(p, p:want(rest), if tonumber(c.words[#c.words]) then c.n else nil)
			end
			local x = p:want(c.name)
			local ok, why = p:reach(x, how)
			if not ok then p:stop(why or "I can't get to " .. the(x)) end
			if x.kind ~= "place" and x.kind ~= "arch" then p:look(function() return where(p, x) end, 0.5) end
		end
	end
	V.go, V.run, V.sneak = goer("go"), goer("run"), goer("sneak")
	V.leave = function(p, c) away(p, p:want(c.name), nil) end
	V.forward = function(p, c) plain(p, "W", secs(c, 1)) end
	V.back = function(p, c) plain(p, "S", secs(c, 1)) end
	V.left = function(p, c) plain(p, "A", secs(c, 0.6)) end
	V.right = function(p, c) plain(p, "D", secs(c, 0.6)) end

	-- The use key -------------------------------------------------------------------------------------------------------------------

	-- is what the use key would do about this thing?
	local function mine(p, x, c)
		if not c or c.low or c.key == "climb" then return false end
		local w = wayOf(p, x)
		if w then return c.way == w end
		if c.way then return false end
		if x.kind == "knot" then return c.key == "seal" end
		local on = partOf(x)
		if not on then return (c.at - x:at()).Magnitude < 1.5 end
		return (c.at - on.Position).Magnitude < (if c.key == "take" or c.key == "search" then 0.3 else on.Size.Magnitude / 2 + 0.6)
	end
	-- presses it, for as long as that wants. True if it was seen through
	local function press(p, c)
		local I = p.s.client("Interact")
		if not c.hold then tap(p, "E") return true end
		local on = false
		p:wait(0.4, function() return body(p).speed < 2.5 end) -- (it lets go of it if you're still walking)
		p:hold("E", true)
		local ok = p:wait(math.min(c.hold, 20) + 0.6, function(t)
			if I.active then on = true end
			return on and I.active == nil
		end)
		p:hold("E", false)
		return ok
	end
	-- goes to it, faces it till that key means it, and presses. want(c): is that the thing to do to it; did(): has it worked
	local function use(p, x, how, want, did, long)
		local I = p.s.client("Interact")
		local why
		for try = 1, 2 do
			if try == 1 then
				local ok, no = p:reach(x, how)
				if not ok then return false, no end
			else
				sideways(p, x, how)
			end
			local w = wayOf(p, x)
			local c
			if did and did() then return true end
			if p:wait(if try == 1 then 0.8 else 1.4, function(t)
				local at = where(p, x)
				if w and t > 0.3 then at = w.at * V3.new((if t % 0.6 > 0.3 then 0.3 else -0.3) * w.width, if t % 0.4 > 0.2 then 5.4 else 3.4, 0) end
				p:turn(at, 14)
				c = I.choice
				return I.active == nil and mine(p, x, c) and (not want or want(c))
			end) then
				press(p, c)
				if not did or p:wait(long or 1, did) then return true end
				why = "tried " .. the(x) .. ", but nothing came of it"
			else
				local sees = p:sees()
				why = "can't get at " .. the(x) .. (if sees ~= "" then " (it only says " .. sees .. ")" else "")
			end
		end
		return false, why
	end
	local function must(p, ok, why) if not ok then p:stop(why or "that didn't work") end end

	-- what's on you, to see what's changed
	local function pockets(p)
		local all = {}
		for k, n in p.s.me.counts do all[k] = n end
		for i = 1, 4 do local t = p.s.me.slots[i] if t then all[t.name] = (all[t.name] or 0) + 1 end end
		return all
	end
	local function label(p, name)
		local item = p.s.shared("Items").all[name]
		return if item then string.lower(item.label) else name
	end
	local MANY = { plank = true, flare = true, weight = true, saw = true, knife = true, rags = true }
	local function gained(p, was)
		local list = {}
		for k, n in pockets(p) do
			local more = n - (was[k] or 0)
			if more > 0 then table.insert(list, if more > 1 then more .. " " .. label(p, k) .. (if MANY[k] then "s" else "") else label(p, k)) end
		end
		table.sort(list)
		return table.concat(list, ", ")
	end
	local function lost(p, was)
		local now, list = pockets(p), {}
		for k, n in was do if n > (now[k] or 0) then table.insert(list, label(p, k)) end end
		return table.concat(list, ", ")
	end

	local function takeOne(p, x, how)
		local on = partOf(x)
		local was, count = pockets(p), if on then on:GetAttribute("Count") else nil
		local function gone()
			if on then return on.Parent == nil or on:GetAttribute("Count") ~= count end
			return not x:here()
		end
		local ok, why = use(p, x, how, function(c) return c.key == "take" end, gone)
		if not ok then
			local name = on and on:GetAttribute("Item")
			local item = name and p.s.shared("Items").all[name]
			if item and item.stack and (p.s.me.counts[name] or 0) >= item.stack then why = "no room for more " .. label(p, name) .. (if MANY[name] then "s" else "") end
			return false, why
		end
		p:wait(0.12) -- (for your side to hear about it)
		local got, left = gained(p, was), lost(p, was)
		p:note("took " .. (if got ~= "" then (if tonumber(string.sub(got, 1, 1)) then got else "the " .. got) else the(x)) .. (if left ~= "" then ", and put down the " .. left else ""))
		return true
	end
	local searching
	V.take = function(p, c)
		local name = string.gsub(c.name, "^up%s+", "")
		local all = name == "" or name == "all" or name == "everything"
		local Nav, Items, B = p.s.shared("Nav"), p.s.shared("Items"), body(p)
		local tried, n, same = {}, 0, nil
		if not all then
			local x = p:want(name)
			if x.kind == "search" then return searching(p, x) end
			if x.kind ~= "item" then p:stop("you can't take " .. the(x)) end
			local on = partOf(x)
			local item = on and Items.all[on:GetAttribute("Item") or ""]
			must(p, takeOne(p, x))
			if item and item.kind == "tool" or string.find(name, "%d$") then return end
			tried[x.key], n, same = true, 1, string.gsub(x.name, "%s+%d+$", "")
		end
		while n < 14 do
			local x
			for _, t in p:things() do
				if t.kind == "item" and t.far < 12 and not tried[t.key] and (all or string.gsub(t.name, "%s+%d+$", "") == same) and Nav.near(t:feet()) == Nav.near(B.feet) then x = t break end
			end
			if not x then break end
			tried[x.key] = true
			n += 1
			local ok, why = takeOne(p, x)
			if not ok then p:note(why) if not all then break end end
		end
		if n == 0 then p:stop("nothing to take here") end
	end

	searching = function(p, x)
		local on = partOf(x)
		if on and on:GetAttribute("Searched") then return p:note(the(x) .. " has been searched already") end
		local was = pockets(p)
		must(p, use(p, x, nil, function(c) return c.key == "search" end, function() return on ~= nil and on:GetAttribute("Searched") == true end))
		p:wait(0.12)
		local got = gained(p, was)
		p:note(if got == "" then "nothing in " .. the(x) else "found in " .. the(x) .. ": " .. got)
	end
	V.search = function(p, c)
		local x
		if c.name == "" then
			for _, t in p:things() do if t.kind == "search" and not (partOf(t) and partOf(t):GetAttribute("Searched")) then x = t break end end
			if not x then p:stop("nothing to search here") end
		else
			x = p:want(c.name)
		end
		if x.kind ~= "search" then p:stop("you can't search " .. the(x)) end
		searching(p, x)
	end

	-- anything else there's a use for: a bed, a barrel, a chest, the bell rope
	local function other(p, x)
		local I = p.s.client("Interact")
		local verb
		must(p, use(p, x, nil, function(c) verb = c.verb .. (if c.label ~= "" then " " .. c.label else "") return true end))
		p:wait(0.15)
		p:note("did it: " .. string.lower(verb))
	end
	local function swing(p, x, to)
		local I = p.s.client("Interact")
		local w, st = wayOf(p, x)
		local word = if to then "open" else "shut"
		if not w then return other(p, x) end
		if w.kind ~= "door" then p:stop("you can't " .. word .. " " .. the(x)) end
		if st.broken then
			if to then return p:note(the(x) .. " is off its hinges") end
			p:stop(the(x) .. " is off its hinges")
		end
		local function is() return (st.open >= 0.3) == to end
		if is() then return p:note(the(x) .. " is " .. word .. " already") end
		if next(st.boards) then p:stop(the(x) .. " is boarded up") end
		must(p, p:reach(x))
		if to and p:wait(0.5, function() p:turn(middle(w), 14) return I.choice ~= nil and I.choice.way == w end) and string.find(I.choice.key, "brace") then
			-- there's something at it: open it in its face
			if I.second and I.second.verb == "OPEN" then tap(p, "V") else p:stop("something's trying to get in at " .. the(x)) end
			must(p, p:wait(0.8, is), the(x) .. " won't open")
		else
			must(p, use(p, x, nil, function(c) return c.key == (if to then "door" else "shut") .. w.id end, is))
		end
		p:note(the(x) .. " " .. word)
	end
	local function door(p, c) return p:want(if c.name == "" then "door" else c.name) end
	V.open = function(p, c)
		local x = door(p, c)
		if x.kind == "search" then searching(p, x) else swing(p, x, true) end
	end
	V.shut = function(p, c) swing(p, door(p, c), false) end

	-- Hands and pockets -----------------------------------------------------------------------------------------------------------------

	local SLOT = { "One", "Two", "Three", "Four" }
	function P:wield(i)
		local I, H, t = self.s.client("Interact"), self.s.client("Hands"), self.s.me.slots[i]
		if not t then return false, "nothing in slot " .. i end
		if I.bag.hand == i and H.name == t.name and H.up > 0.6 then return true end
		if I.active then self:wait(3, function() return I.active == nil end) end
		if I.bag.hand ~= i then tap(self, SLOT[i]) end
		return self:wait(1.5, function() return I.bag.hand == i and H.name == t.name and H.up > 0.6 end), "couldn't get the " .. label(self, t.name) .. " out"
	end
	-- the slot something's in, by what it's called; best: a function that says how good it is, instead
	local function slotOf(p, name, best)
		local Items, found, top = p.s.shared("Items"), nil, 0
		local inHand = p.s.client("Interact").bag.hand
		for i = 1, 4 do
			local t = p.s.me.slots[i]
			local item = t and Items.all[t.name]
			if item then
				local k = if best then best(item) or 0 elseif name == "gun" then (if item.gun then 1 else 0) else (if t.name == name then 3 elseif string.find(string.lower(item.label), name, 1, true) or string.find(t.name, name, 1, true) then 2 else 0)
				if k > 0 and i == inHand then k += 0.01 end
				if k > top then found, top = i, k end
			end
		end
		return found
	end
	local function hold(p, name)
		if name == "nothing" or name == "fists" then
			local h = p.s.client("Interact").bag.hand
			if SLOT[h] and p.s.me.slots[h] then tap(p, SLOT[h]) p:wait(0.3) end
			return
		end
		local i = slotOf(p, name)
		if not i then p:stop("you haven't got a " .. name) end
		must(p, p:wield(i))
	end
	V.hand = function(p, c)
		if not c.n then return hold(p, if c.name == "" then "gun" else c.name) end
		must(p, p:wield(math.clamp(c.n, 1, 4)))
	end
	V.drop = function(p, c)
		if c.name ~= "" then if tonumber(c.name) then must(p, p:wield(math.clamp(c.n, 1, 4))) else hold(p, c.name) end end
		local me = p.s.me
		local i = p.s.client("Interact").bag.hand
		local t = me.slots[i]
		if not t then p:stop("nothing in your hand to drop") end
		tap(p, "G")
		must(p, p:wait(0.6, function() return me.slots[i] ~= t end), "couldn't drop it")
		p:note("dropped the " .. label(p, t.name))
	end

	-- feeds the gun, and waits till that's done. True, or false and why
	function P:load()
		local p, me, Items = self, self.s.me, self.s.shared("Items")
		local G, I, B = p.s.client("Gun"), p.s.client("Interact"), body(p)
		if not G.g then
			-- one there's something for, sooner than one there isn't
			local i = slotOf(p, nil, function(item) return if item.gun then 1 + math.min(1, me.counts[item.gun.ammo] or 0) else 0 end)
			if not i then return false, "you haven't got a gun" end
			local ok, why = p:wield(i)
			if not ok then return false, why end
			if not p:wait(0.8, function() return G.g ~= nil end) then return false, "the gun isn't up" end
		end
		local name = label(p, G.g.name)
		local began, tried = G.live, 0
		p:hold("M2", false)
		while tried < 6 do
			p:wait(12, function() return G.busy == "" or G.busy == "load" end)
			if G.busy ~= "load" then
				local need = G.need()
				if not need then break end
				tried += 1
				if need == "short" and B.bleed > 0.02 then return false, "you're bleeding: bandage first" end
				tap(p, "R")
				p:wait(0.4, function() return G.busy ~= "" end)
			end
			p:wait(25, function() return G.busy ~= "load" and G.busy ~= "clear" end)
		end
		if G.jam > 0 then return false, "the " .. name .. " is jammed" end
		if G.live == 0 then return false, "no rounds left for the " .. name end
		return true, string.format("the %s has %d in it, %d spare%s", name, G.live, G.pocket, if G.live == began then " (nothing to add)" else "")
	end
	V.load = function(p)
		local ok, words = p:load()
		if not ok then p:stop(words) end
		p:note(words)
	end

	-- one go with the key that sees to you. True once it's been seen through
	local function see(p)
		local I, G = p.s.client("Interact"), p.s.client("Gun")
		if not I.active then
			-- (with a gun that wants something in your hands, that key's for the gun)
			if G.g and (G.need() or G.busy ~= "") then
				local h = I.bag.hand
				tap(p, SLOT[h])
				p:wait(0.4, function() return G.g == nil end)
			end
			tap(p, "R")
			if not p:wait(0.3, function() return I.active ~= nil end) then return false end
		end
		p:wait(4, function() return I.active == nil end)
		p:wait(0.15)
		return true
	end
	-- what that key would see to, as the game has it
	local function ails(p)
		local B, n = body(p), p.s.me.counts
		local function has(k) return (n[k] or 0) > 0 end
		if B.bleed > 0.02 then return "hurt" elseif B.hp < 65 and has("medbox") then return "hurt" elseif (B.ankle > 0.2 or B.arm > 0.2) and has("tape") then return "hurt" end
		if B.water_ < 0.7 and has("water") then return "drink" elseif B.food < 0.72 and has("food") then return "eat" end
		return nil
	end
	V.bandage = function(p)
		local B, n = body(p), p.s.me.counts
		local h = p.s.client("Interact").bag.hand
		if ails(p) ~= "hurt" then
			if B.hp < 65 then p:stop("no first aid tin to patch yourself up with") end
			if B.ankle > 0.2 or B.arm > 0.2 then p:stop("no tape to strap it with") end
			return p:note("nothing that needs a bandage")
		end
		for _ = 1, 5 do
			if ails(p) ~= "hurt" then break end
			if not see(p) then p:stop("can't bandage just now") end
		end
		if SLOT[h] and p.s.me.slots[h] then p:wield(h) end
		p:note(if B.bleed > 0.02 then "still bleeding" else string.format("seen to: %d health", math.floor(B.hp)))
		if B.bleed > 0.02 and (n.rags or 0) == 0 then p:stop("no bandages, and it won't stop bleeding") end
	end
	local function feed(word, count, what)
		return function(p, c)
			if c.name ~= "" and c.name ~= what and not tonumber(c.name) then -- (a barrel, say. Anything else it'd be out of your pockets)
				local x = p:want(c.name)
				if x.kind == "drink" then return other(p, x) end
			end
			local B, n = body(p), p.s.me.counts
			local h, had = p.s.client("Interact").bag.hand, n[count] or 0
			if had < 1 then p:stop("no " .. what .. " on you") end
			if (if word == "eat" then B.food >= 0.72 else B.water_ >= 0.7) then return p:note(if word == "eat" then "not hungry yet" else "not thirsty yet") end
			for _ = 1, 5 do
				if (n[count] or 0) < had or not ails(p) then break end
				if not see(p) then break end
			end
			if SLOT[h] and p.s.me.slots[h] then p:wield(h) end
			if (n[count] or 0) >= had then p:stop("couldn't " .. word .. " just now") end
			p:note((if word == "eat" then "ate" else "drank") .. ", " .. (n[count] or 0) .. " " .. what .. " left")
		end
	end
	V.eat, V.drink = feed("eat", "food", "food"), feed("drink", "water", "water")

	V.torch = function(p, c)
		local H = p.s.client("Hands")
		local to = if c.name == "on" then true elseif c.name == "off" then false else not H.light
		if H.light ~= to then
			tap(p, "F")
			if not p:wait(0.4, function() return H.light == to end) then p:stop("the torch won't go " .. (if to then "on" else "off")) end
		end
	end
	V.crouch = function(p) posture(p, true) end
	V.stand = function(p)
		if body(p).bed then up(p) end
		if not posture(p, false) then p:stop("there's no room to stand up here") end
	end
	V.breath = function(p, c) p:hold("Q", true) p:wait(secs(c, 2)) p:hold("Q", false) end
	V.still = function(p, c) halt(p) p:wait(secs(c, 2)) end
	V.wait = function(p, c) p:wait(secs(c, 1)) end
	V.watch = function(p, c) p:tap("T", c.n and math.clamp(c.n, 0.05, 20) or 0.08) end

	-- Boards ----------------------------------------------------------------------------------------------------------------------------

	V.board = function(p, c)
		local I, D, B, me = p.s.client("Interact"), p.s.client("Doors"), body(p), p.s.me
		local x = p:want(if c.name == "" then "window" else c.name)
		local w, st = wayOf(p, x)
		if not w then p:stop("you can't board up " .. the(x)) end
		if not I.boarding then
			if w.width <= 2 or w.slots == 0 then p:stop(the(x) .. " can't be boarded") end
			local loose = false
			for _, b in st.boards do if b.nails == 1 then loose = true end end
			if not loose and D.count(w) >= w.slots then return p:note(the(x) .. " is boarded right up already") end
			if (me.counts.nails or 0) < (if loose then 1 else 2) then p:stop("not enough nails") end
			if not loose and (me.counts.plank or 0) < 1 then p:stop("no planks") end
			local i = slotOf(p, nil, function(item) return item.nails end)
			if not i then p:stop("nothing to drive a nail with") end
			if w.kind == "door" and not st.broken and st.open >= 0.3 then swing(p, x, false) end
			must(p, p:reach(x, "go", 3.6))
			must(p, p:wield(i))
			if not p:wait(1.2, function()
				p:turn(middle(w), 14)
				return if w.kind == "door" and not st.broken then I.use == "BOARD" else I.choice ~= nil and I.choice.way == w and I.choice.verb == "BOARD"
			end) then
				p:stop("can't board " .. the(x) .. (if I.lack then " (" .. I.lack .. ")" elseif p:sees() ~= "" then " (it only says " .. p:sees() .. ")" else ""))
			end
			tap(p, if w.kind == "door" and not st.broken then "M1" else "E")
			if not p:wait(1.2, function() return I.boarding ~= nil end) then p:stop("the plank wouldn't go up: something's in the way") end
		end
		local n, nails = D.count(w), me.counts.nails
		local from, last = p.clock, -9
		while I.boarding and p.clock - from < 20 do
			local b = I.boarding
			local bd
			for _, y in b.way.boards do if y.slot == b.slot then bd = y end end
			if bd then
				local at = D.nailAt(bd, b.which)
				local on = p:turn(at, 14)
				-- along to that end of it, if it's out of reach
				local far = (at - B.cf.Position).Magnitude
				if far > 5 then
					local d = (at - B.feet) * FLAT
					local out = bd.part.CFrame.LookVector
					d = d - out * d:Dot(out) * (if d.Magnitude > 3 then 0.6 else 1)
					steer(p, math.atan2(-d.X, -d.Z), false)
				else
					halt(p)
				end
				if far < 5.35 and (on or p.clock - last > 0.6) and not b.waiting and p.clock - last > 0.12 then
					last = p.clock
					p:hold("M1", true)
				else
					p:hold("M1", false)
				end
			end
			coroutine.yield()
		end
		p:hold("M1", false)
		halt(p)
		if I.boarding then p:stop("couldn't get the plank nailed") end
		p:wait(0.1)
		local up_ = 0
		for _, b in st.boards do if b.nails >= 2 then up_ += 1 end end
		if (me.counts.nails or 0) >= nails or up_ == 0 then p:stop("the plank came down again") end
		p:note(string.format("%s: %d board%s up. Left: %d planks, %d nails", the(x), up_, if up_ == 1 then "" else "s", me.counts.plank or 0, me.counts.nails or 0))
	end

	-- Knots, beds, walls -----------------------------------------------------------------------------------------------------------------

	V.seal = function(p, c)
		local I = p.s.client("Interact")
		local x = p:want(if c.name == "" then "knot" else c.name)
		must(p, p:reach(x))
		if not p:wait(1, function() p:turn(x:at(), 14) return I.choice ~= nil and I.choice.key == "seal" end) then p:stop(the(x) .. " can't be sealed yet: it has to be broken, and the house held") end
		local id = x.house or p.s.shared("Nav").near(x:feet()) // 100
		must(p, press(p, I.choice) and p:wait(1, function() return I.house[id] == "sealed" end), "couldn't finish sealing it")
		p:note("sealed " .. the(x))
	end
	V.sleep = function(p, c)
		local B, R = body(p), p.s.client("Rest")
		if not B.bed then
			local x = p:want(if c.name == "" or tonumber(c.name) then "bed" else c.name)
			if x.kind ~= "bed" or p.s.client("Interact").house[x.house or p.s.shared("Nav").near(x:feet()) // 100] ~= "sealed" then p:stop("can't sleep here till the house's knot is sealed") end
			if B.bleed > 0.02 then p:stop("you're bleeding: bandage first") end
			if not use(p, x, nil, function(ch) return ch.key == "bed" end, function() return B.bed ~= nil end) then p:stop("can't lie down: something's in the house or after you, or you can't get at the bed") end
		end
		local began, went = p.s.server("Director").day, false
		p:wait(if c.n then c.n else 90, function(t)
			if R.trying or R.night then went = true end
			return not B.bed or B.bed.up or went and not (R.trying or R.night) or t > 8 and not went
		end)
		p:note(if p.s.server("Director").day ~= began then "slept till morning" elseif went then "awake again" else "lying down, but it isn't late enough to sleep")
	end
	local function rise(p)
		if not body(p).bed then return p:note("you're up already") end
		if not up(p) then p:stop("can't get up") end
	end
	V.get = function(p, c) if c.name == "up" or c.name == "out" or c.name == "out bed" then rise(p) else V.take(p, c) end end
	V.rise = rise

	V.climb = function(p, c)
		local B, I = body(p), p.s.client("Interact")
		local function over() return p:wait(5, function() return not B.climb and not B.ladder end) end
		if c.name ~= "" and not tonumber(c.name) then
			local x = p:want(c.name)
			local w, st = wayOf(p, x)
			if w then
				if next(st.boards) then p:stop(the(x) .. " is boarded up") end
				if w.kind == "window" and st.glass then p:stop("there's glass in " .. the(x)) end
				must(p, p:walk(stand(p, x, 1.9), nil, "go", function() return middle(w) end))
				p:look(middle(w), 0.6)
			else
				must(p, p:reach(x, "go", if x.kind == "ladder" then nil else 3.4))
				if p:wait(0.8, function() p:turn(where(p, x), 14) return I.choice ~= nil and I.choice.key == "ladder" end) then
					local down = string.find(I.choice.verb, "DOWN") ~= nil
					tap(p, "E")
					p:wait(1, function() return B.ladder ~= nil end)
					p:hold(if down then "S" else "W", true)
					p:wait(12, function() return not B.ladder and not B.climb end)
					halt(p)
					return p:note(if down then "climbed down" else "climbed up")
				end
			end
		end
		-- up to it, if it's a step off
		if not p:wait(0.5, function() p:hold("W", B.ledge() == nil) return B.ledge() ~= nil end) then halt(p) p:stop("nothing to climb here") end
		halt(p)
		tap(p, "Space")
		if not p:wait(0.4, function() return B.climb ~= nil end) then p:stop("nothing to climb here") end
		over()
	end

	V.listen = function(p, c)
		local B, I = body(p), p.s.client("Interact")
		if c.name ~= "" and not tonumber(c.name) then must(p, p:reach(p:want(string.gsub(c.name, "%s*%d+$", "")))) end
		-- the nearest wall there's nothing else to do about
		local list, eye = {}, B.cf.Position
		for k = 0, 15 do
			local yaw = B.yaw + k * pi / 8
			local d = V3.new(-math.sin(yaw), 0, -math.cos(yaw))
			local hit = cast(p, eye, d * 14)
			if hit and math.abs(hit.Normal.Y) < 0.3 and (hit.Instance:FindFirstAncestor("Shell") or hit.Instance:FindFirstAncestor("Openings")) then table.insert(list, { at = hit.Position, far = (hit.Position - eye).Magnitude, n = hit.Normal }) end
		end
		table.sort(list, function(a, b) return a.far < b.far end)
		local function hears() return I.choice ~= nil and I.choice.key == "listen" end
		for k = 1, math.min(4, #list) do
			local x = list[k]
			if x.far > 3 then p:walk(function() return x.at + x.n * 2 end, function() return (x.at - B.cf.Position).Magnitude < 3 end, "go", function() return x.at end) end
			if p:wait(0.9, function() p:turn(x.at, 14) return hears() end) then
				p:hold("E", true)
				p:wait(secs(c, 4))
				p:hold("E", false)
				return
			end
		end
		p:stop("no wall to listen at")
	end

	V.use = function(p, c)
		local I = p.s.client("Interact")
		if c.name == "" or tonumber(c.name) then
			local ch = I.choice
			if not ch then p:stop("nothing to use here") end
			local what = p:sees()
			if c.n then p:tap("E", secs(c, 1)) else press(p, ch) end
			p:wait(0.15)
			return p:note("did it: " .. string.lower(what))
		end
		local x = p:want(c.name)
		local _, st = wayOf(p, x)
		if st then swing(p, x, st.open < 0.3) elseif x.kind == "item" then must(p, takeOne(p, x)) elseif x.kind == "search" then searching(p, x) elseif x.kind == "knot" then V.seal(p, c) else other(p, x) end
	end

	-- Looking -----------------------------------------------------------------------------------------------------------------------------

	local function round(p, yaw, pitch)
		local B = body(p)
		local y, x = B.yaw + rad(yaw), math.clamp(B.pitch + rad(pitch), -1.3, 1.3)
		p:wait(1.2, function()
			local a, b = y - B.yaw, x - B.pitch
			local far = math.sqrt(a * a + b * b)
			if far < 0.02 then return true end
			local k = math.min(0.75, 14 * p.dt / far)
			p:swing(a * k, b * k)
			return false
		end)
	end
	V.turn = function(p, c)
		local w = c.words[1]
		if w == "right" then round(p, -(c.n or 90), 0)
		elseif w == "round" or w == "around" or w == "back" then round(p, c.n or 180, 0)
		elseif not w or w == "left" or tonumber(w) then round(p, c.n or 90, 0)
		else V.look(p, c) end
	end
	V.look = function(p, c)
		local w, n = c.words[1], c.n or 15
		if #c.words <= 2 and (w == "up" or w == "down") then round(p, 0, if w == "up" then n else -n)
		elseif w == "level" or w == "ahead" then round(p, 0, -math.deg(body(p).pitch))
		elseif w == "behind" then round(p, 180, 0)
		elseif not w or w == "left" or w == "right" or w == "round" or w == "around" or w == "back" then V.turn(p, c)
		else local x = p:want(c.name) p:look(function() return where(p, x) end) end
	end

	for a, b in {
		slot = "hand", equip = "hand", hold = "hand", switch = "hand", mend = "bandage", heal = "bandage", reload = "load", light = "torch", flashlight = "torch",
		jump = "climb", vault = "climb", duck = "crouch", face = "look", sprint = "run", walk = "go", follow = "go", creep = "sneak", close = "shut", nail = "board",
		grab = "take", pick = "take", loot = "search", flee = "leave", rest = "sleep", forwards = "forward", backward = "back", backwards = "back",
	} do P.also[a] = b end
end
