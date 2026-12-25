-- The test player. It plays by the keys, the mouse and the buttons, exactly as somebody sat there would: it can look at
-- where things are (so could you), but everything it does goes in through the controls. It picks what to do next from how
-- things stand, so it can take over from anybody, at any moment.
return function(V3)
	local Auto = {}
	Auto.__index = Auto
	local FLAT, UP = V3.new(1, 0, 1), V3.new(0, 1, 0)
	local TURN = 0.0026 -- radians to a count of the mouse
	local pi = math.pi

	function Auto.new(s)
		return setmetatable({ s = s, e = s.e, held = {}, doing = "", co = nil, dt = 1 / 30, clock = 0, done = {}, raised = -1e9, seed = 11 }, Auto)
	end

	function Auto:rand(a, b)
		self.seed = self.seed * 48271 % 2147483647
		return a + (b - a) * self.seed / 2147483647
	end

	-- hands off everything
	function Auto:off()
		self.co = nil
		for k in self.held do
			if k == "M1" or k == "M2" then self.e:button(tonumber(string.sub(k, 2)), false) else self.e:key(k, false) end
		end
		table.clear(self.held)
		self.doing = ""
	end

	function Auto:step(dt)
		self.dt = dt
		self.clock += dt
		if not self.co or coroutine.status(self.co) == "dead" then
			self.co = coroutine.create(function() self:play() end)
		end
		local ok, err = coroutine.resume(self.co)
		if not ok then
			self.s:fault("test player: " .. tostring(err), "auto")
			self:off()
			self.s.log(debug.traceback(tostring(err)))
			-- and it thinks again in a while
			self.co = coroutine.create(function() self:wait(3) end)
		end
	end

	-- Hands ------------------------------------------------------------------------------------------------------------------------

	function Auto:hold(k, down)
		if (self.held[k] == true) == down then return end
		self.held[k] = if down then true else nil
		if k == "M1" or k == "M2" then self.e:button(tonumber(string.sub(k, 2)), down) else self.e:key(k, down) end
	end
	function Auto:wait(secs, each)
		local t = 0
		repeat
			if each and each(t) then return true end
			coroutine.yield()
			t += self.dt
		until t >= secs
		return false
	end
	function Auto:tap(k, secs, each)
		self:hold(k, true)
		self:wait(secs or 0.08, each)
		self:hold(k, false)
		self:wait(0.07, each)
	end
	-- a bit further round toward looking at a place. True once you are
	function Auto:turn(at, quick)
		local B = self.s.client("Body")
		local d = at - B.cf.Position
		local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
		local yaw = (math.atan2(-d.X, -d.Z) - B.yaw + pi) % (2 * pi) - pi
		local pitch = math.clamp(math.atan2(d.Y, math.max(flat, 0.3)), -1.3, 1.3) - B.pitch
		local most = (quick or 3) * self.dt
		local far = math.sqrt(yaw * yaw + pitch * pitch)
		local k = math.min(0.3, most / math.max(far, 1e-3))
		if quick and quick > 6 then k = math.min(0.7, most / math.max(far, 1e-3)) end
		if far > 0.002 then self.e:mouse(-yaw * k / TURN, -pitch * k / TURN) end
		return far < 0.05
	end
	function Auto:look(at, secs, quick)
		self:wait(secs or 1.5, function(t) return self:turn(if type(at) == "function" then at() else at, quick) and t > (secs or 1.5) * 0.6 end)
	end
	function Auto:sees()
		local I = self.s.client("Interact")
		local c = I.active or I.choice
		return if c then c.verb .. " " .. c.label else ""
	end
	function Auto:use(slot, name)
		local I = self.s.client("Interact")
		if I.bag.hand ~= slot then
			self:tap(({ "One", "Two", "Three", "Four" })[slot])
			self:wait(0.7)
		end
	end

	-- goes there on foot, by the way it'd be walked. stop: anything that would make it give up on it
	function Auto:walk(to, run, stop)
		local s = self.s
		local B, Nav = s.client("Body"), s.shared("Nav")
		local legs = Nav.path(B.feet, to, 0.8)
		if #legs == 0 then legs = { { at = to } } end
		local from = self.clock
		local ok = true
		for i, leg in legs do
			local best, since, tries = 1e9, self.clock, 0
			while true do
				local d = (leg.at - B.feet) * FLAT
				local far = d.Magnitude
				if far < (if i == #legs then 0.8 else 1.1) then break end
				if (stop and stop()) or self.clock - from > 45 or not s.me.alive then ok = false break end
				if far < best - 0.3 then best, since = far, self.clock end
				self:turn(B.cf.Position + d.Unit * 8 + UP * (if far < 4 then -1.2 else -0.4), 3.6)
				local yaw = (math.atan2(-d.X, -d.Z) - B.yaw + pi) % (2 * pi) - pi
				self:hold("W", math.abs(yaw) < 0.9)
				self:hold("LeftShift", run == true and far > 5 and math.abs(yaw) < 0.4)
				if self.clock - since > 1.1 then
					-- something's in the way. A door, most likely
					tries += 1
					since = self.clock
					if tries > 5 then ok = false break end
					self:hold("LeftShift", false)
					if string.find(self:sees(), "OPEN") then
						self:hold("W", false)
						self:tap("E")
						self:wait(0.8)
					else
						local k = if tries % 2 == 0 then "A" else "D"
						self:hold("W", tries > 2)
						self:hold(k, true)
						self:wait(0.45)
						self:hold(k, false)
					end
				end
				coroutine.yield()
			end
			if not ok then break end
		end
		self:hold("W", false)
		self:hold("LeftShift", false)
		return ok
	end

	-- What there is to be afraid of ------------------------------------------------------------------------------------------------

	function Auto:threat(within)
		local s = self.s
		local feet, best, near = s.client("Body").feet, nil, within or 60
		for _, w in s.server("Brain").all do
			if not w.dead and w.kind ~= "goat" then
				local d = (w.pos - feet).Magnitude
				if d < near then best, near = w, d end
			end
		end
		return best, near
	end
	-- whereabouts to aim at it, if it can be seen
	function Auto:mark(w, order)
		local s = self.s
		local Herd, B = s.client("Herd"), s.client("Body")
		local eye = B.cf.Position
		local was = self.e.cx
		self.e.cx = "client"
		local found, where = nil, nil
		for _, name in order do
			local p = Herd.part(w.id, name)
			if p and not B.cast(eye, (p - eye) * 0.97) then found, where = p, name break end
		end
		self.e.cx = was
		return found, where
	end

	local LEGS, HEAD, BODY = { "legL", "legR", "belly", "chest", "head" }, { "head", "chest", "belly" }, { "head", "chest" }
	function Auto:fight()
		local s = self.s
		local Gun = s.client("Gun")
		self:use(2)
		local lost = 0
		while true do
			local w, far = self:threat(70)
			if not w or not s.me.alive or s.me.down then break end
			if Gun.live == 0 and Gun.busy == "" then
				self:hold("M2", false)
				if Gun.pocket < 1 then
					-- nothing left to put in it
					self.doing = "Out of rounds: swinging the hammer"
					self:swing(w)
				else
					self.doing = "Loading the rifle"
					self:tap("M1")
					self:wait(0.5)
				end
			elseif Gun.busy == "load" then
				if far < 9 and Gun.live > 0 then
					self:tap("M2")
				else
					self:turn(w.pos + UP * 6, 4)
					self:hold("S", far < 11)
					coroutine.yield()
				end
			elseif Gun.jam > 0 then
				self.doing = "Clearing a jam"
				self:tap("M1")
				self:wait(0.3)
			else
				local floored = w.state == "down"
				local at, where = self:mark(w, if w.kind ~= "wendigo" then BODY elseif floored then HEAD else LEGS)
				if at then
					lost = 0
					self.doing = if floored then "It's down: aiming for its head" elseif w.kind == "wendigo" then "Shooting at its legs" else "Shooting"
					self:hold("M2", true)
					self:hold("S", far < 9)
					local on = self:turn(at, 9)
					if on and Gun.busy == "" and Gun.up then
						self:tap("M1", 0.06, function() local p = self:mark(w, { where }) if p then self:turn(p, 9) end end)
						self:wait(0.5, function() local p = self:mark(w, { where }) if p then self:turn(p, 9) end end)
					else
						coroutine.yield()
					end
				else
					lost += self.dt
					self:hold("S", false)
					self.doing = "Listening for it"
					self:turn(w.pos + UP * 5, 4)
					if lost > 1.5 then self:hold("M2", false) end
					if lost > 14 then break end
					coroutine.yield()
				end
			end
		end
		self:hold("S", false)
		self:hold("M2", false)
		self:wait(0.4)
	end
	function Auto:swing(w)
		self:use(1)
		local from = self.clock
		while not w.dead and self.s.me.alive and self.clock - from < 6 do
			local at = self:mark(w, { "head", "chest", "legL", "legR" })
			if at then self:turn(at, 8) end
			local far = (w.pos - self.s.client("Body").feet).Magnitude
			self:hold("S", far < 4)
			if far < 8 then self:tap("M1", 0.2) self:wait(0.5) else coroutine.yield() end
		end
		self:hold("S", false)
	end

	-- a board over a window: lifts it, and drives both nails. stop: anything that would make it leave off
	function Auto:board(id, stand, stop)
		local s = self.s
		local Doors, I = s.client("Doors"), s.client("Interact")
		local win = Doors.by[id]
		self.doing = "Going to the window"
		self:use(1)
		if not self:walk(stand, false, stop) then return false end
		local at = win.at.Position + UP * 5
		self:look(at, 0.8)
		if not string.find(self:sees(), "^BOARD") then return false end
		self.doing = "Boarding it up"
		self:tap("E")
		self:wait(0.6)
		local from = self.clock
		while I.boarding and self.clock - from < 16 do
			if stop and stop() then break end
			local b = I.boarding
			local bd
			for _, x in win.boards do if x.slot == b.slot then bd = x end end
			if bd then local p = Doors.nailAt(bd, b.which) self:wait(0.7, function() return self:turn(p, 5) end) end
			local was = b.blows
			self:tap("M1")
			self:wait(0.7, function() return I.boarding ~= b or b.blows ~= was end)
		end
		return I.boarding == nil
	end

	-- What to do with the night ------------------------------------------------------------------------------------------------------

	function Auto:play()
		if self.s.scene == "road" then self:road() else self:house() end
	end

	function Auto:dead()
		local s = self.s
		if s.me.alive and not s.me.down then return false end
		self.doing = if s.me.down then "Down. Crawling" else "Dead"
		if s.me.down and s.me.alive then
			self:hold("W", true)
			self:wait(1)
			self:hold("W", false)
		else
			self:wait(1)
		end
		return true
	end

	function Auto:house()
		local s, done = self.s, self.done
		if self:dead() then return end
		local B, Doors, Openings = s.client("Body"), s.client("Doors"), s.server("Openings")
		local function near() local w, far = self:threat(60) return w ~= nil and far < 26 and w.state ~= "root" end
		local w, far = self:threat(90)
		if w and w.kind == "wendigo" and w.state ~= "root" and done.watched ~= w.id then
			-- to the window, to see it. (And to be seen)
			done.watched = w.id
			self.doing = "Something's out there. Going to the window"
			self:use(2)
			self:walk(V3.new(-7, 13.6, 10.4), false, function() return w.dead or (w.pos - B.feet).Magnitude < 14 end)
			self.doing = "Watching it through the window"
			local from = self.clock
			while self.clock - from < 7 and not w.dead and s.me.alive do
				self:turn(self:mark(w, HEAD) or w.pos + UP * 9, 3)
				local d = (w.pos - B.feet).Magnitude
				self:hold("S", d < 13 and B.feet.Z > 4)
				if d < 9 then break end
				coroutine.yield()
			end
			self:hold("S", false)
			return
		elseif w and (far < 32 or w.kind == "wendigo" and w.state ~= "root" and self:mark(w, BODY)) then
			self:fight()
			return
		end
		if not done.looked then
			done.looked = true
			self.doing = "Looking round the hall"
			self:look(V3.new(-12, 17, 8), 1.3)
			self:look(V3.new(0, 18, -8), 1.2)
			self:look(V3.new(12, 17, 7), 1.3)
			self:look(V3.new(1.5, 17.5, 15), 1.2)
			return
		end
		if self.wants and self.clock > self.wants then
			self.wants = nil
			s:raise(-6, 44)
			self.raised = self.clock
		end
		local front = Openings.by[101]
		if front and front.open > 0.2 then
			self.doing = "Shutting the front door"
			if self:walk(V3.new(1.5, 13.6, 11.2), false, near) then
				self:look(front.at and front.at.Position and front.at.Position + UP * 4.5 or V3.new(1.5, 18, 15), 0.8)
				if string.find(self:sees(), "CLOSE") then self:tap("E") self:wait(1) end
			end
			return
		end
		for _, x in { { 104, V3.new(-7, 13.6, 11.6) }, { 103, V3.new(-14.2, 13.6, 11.6) }, { 105, V3.new(12.5, 13.6, 11.4) } } do
			local tries = done[x[1]] or 0
			if tries < 2 and s.me.counts.plank > 0 and s.me.counts.nails > 1 then
				done[x[1]] = tries + 1
				self:board(x[1], x[2], near)
				if not self.wants and self.raised < 0 then self.wants = self.clock end
				return
			end
		end
		-- nothing that needs doing: what's in the drawers, then, and what's outside
		if not self.wants and not s.server("Wendigos").one() and self.clock - self.raised > 70 then self.wants = self.clock + 5 done.watched = nil end
		if self:search(near) then return end
		local spots = { V3.new(1.5, 13.6, 9), V3.new(-10, 13.6, 6), V3.new(12, 13.6, 8), V3.new(-1, 13.6, -4), V3.new(9, 13.6, -9), V3.new(-10, 13.6, -8) }
		self.at = (self.at or 0) % #spots + 1
		self.doing = "Going round the house"
		self:walk(spots[self.at], false, near)
		self:look(spots[self.at] + V3.new(self:rand(-1, 1), 0, self:rand(-1, 1)) * 12 + UP * 4, 1.4)
		self:wait(1.5, function() return near() end)
	end

	-- the nearest thing nobody's been through yet
	function Auto:search(stop)
		local s = self.s
		local B, Nav = s.client("Body"), s.shared("Nav")
		self.tried = self.tried or {}
		local best, near = nil, 16
		for _, d in self.e.workspace.World.Dress:GetChildren() do
			if d:GetAttribute("Use") == "search" and not d:GetAttribute("Searched") and not self.tried[d] and d.CFrame.Position.Y > 13 and Nav.cell(d.CFrame.Position) // 100 == 1 then
				local far = (d.CFrame.Position - B.feet).Magnitude
				if far < near then best, near = d, far end
			end
		end
		if not best then return false end
		self.tried[best] = true
		local at = best.CFrame.Position
		local spot
		for k = 0, 15 do
			local a, r = k / 16 * 6.283, 2 + math.max(best.Size.X, best.Size.Z) / 2
			local q = V3.new(at.X + math.cos(a) * r, 13.7, at.Z + math.sin(a) * r)
			if Nav.cell(q) == Nav.cell(at) and (not spot or (q - B.feet).Magnitude < (spot - B.feet).Magnitude) then spot = q end
		end
		if not spot then return true end
		self.doing = "Seeing what's in the " .. best.Name
		if not self:walk(spot, false, stop) then return true end
		self:look(at, 0.9)
		if string.find(self:sees(), "SEARCH") then self:tap("E", 1.6) self:wait(0.6) end
		return true
	end

	-- down the road to the farmhouse
	function Auto:road()
		local s, done = self.s, self.done
		if self:dead() then return end
		local B = s.client("Body")
		local w, far = self:threat(16)
		if w and s.me.slots[1] then
			self.doing = "Fighting it off"
			self:swing(w)
			return
		elseif w and far < 12 then
			self.doing = "Shoving it, and running for it"
			local at = self:mark(w, HEAD)
			if at and far < 6 then self:look(at, 0.4, 8) self:tap("V") end
		end
		if not done.looked then
			done.looked = true
			self.doing = "Getting out of the car"
			self:look(B.feet + V3.new(-12, 4, -20), 1.4)
			self:look(B.feet + V3.new(14, 5, -20), 1.4)
			self:look(B.feet + V3.new(0, 4, -20), 1)
		end
		local plan = { V3.new(1.5, 0, 30), V3.new(1.5, 13.6, 19.5) }
		for i, to in plan do
			if (done.road or 0) < i then
				self.doing = if i == 1 then "Walking up the road to the farmhouse" else "Up the steps"
				local ok = self:walk(V3.new(to.X, if to.Y == 0 then s.Land.height(to.X, to.Z) else to.Y, to.Z), i == 1 and s.client("Body").effort < 0.5, function()
					local x, d = self:threat(10)
					return x ~= nil and self.clock - (self.shoved or -9) > 4 and d < 10
				end)
				if ok then done.road = i else self.shoved = self.clock end
				return
			end
		end
		if not done.hammer then
			done.hammer = true
			self.doing = "Picking up the hammer"
			for _, x in self.e.workspace.World.Items:GetChildren() do
				if x:GetAttribute("Porch") then
					self:walk(V3.new(x.CFrame.Position.X + 1.4, 13.6, 19), false)
					self:look(x.CFrame.Position, 1)
					if string.find(self:sees(), "TAKE") then self:tap("E") self:wait(0.7) end
					break
				end
			end
			return
		end
		-- and in, and from here on it's any other house
		self:house()
	end

	return Auto
end
