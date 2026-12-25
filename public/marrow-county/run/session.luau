-- One go at the game: raises the county, brings the player in through the title the way a person would, sets a scene, then
-- steps time and says what there is to see. What tests/play.luau does, kept going a frame at a time.
return function(Capture, Auto, V3, CF, Pilot)
	local Session = {}
	Session.__index = Session
	local DT = 1 / 30
	local FLAT = V3.new(1, 0, 1)

	Session.scenes = {
		{ id = "house", title = "The farmhouse, at night, and a Wendigo outside" },
		{ id = "road", title = "The start of the game: the road, at dusk" },
	}

	function Session.new(e, scene, log)
		local s = setmetatable({ e = e, scene = scene or "house", clock = 0, said = {}, faults = {}, stage = 0, held = {}, idle = 1e9, shown = 0, log = log or print }, Session)
		e.identity = CF.new()
		e.onFault = function(text, cx) s:fault(text, cx) end
		local modules = {}
		local game_ = e.game
		s.rs, s.sss = game_:GetService("ReplicatedStorage"), game_:GetService("ServerScriptService").Server
		function s.server(n) local k = "s" .. n if not modules[k] then modules[k] = e:require(s.sss[n], "server") end return modules[k] end
		function s.client(n) local k = "c" .. n if not modules[k] then modules[k] = e:require(s.rs.Client[n], "client") end return modules[k] end
		function s.shared(n, cx) local k = (cx or "server") .. n if not modules[k] then modules[k] = e:require(s.rs.Shared[n], cx or "server") end return modules[k] end
		s.capture = Capture.new(e)
		s.watch = { hurts = 0, unseen = 0, told = 0, strays = 0, on = false, last = -99, off = {} }
		return s
	end

	function Session:say(...)
		local t = { string.format("%.1f", self.clock) }
		for _, x in { ... } do table.insert(t, tostring(x)) end
		table.insert(self.said, table.concat(t, " "))
	end

	-- every script error, once, with where it was; and how many times it's happened since
	function Session:fault(text, cx)
		text = tostring(text)
		local first = string.match(text, "^[^\n]+") or text
		self.seen = self.seen or {}
		self.seen[first] = (self.seen[first] or 0) + 1
		local n = self.seen[first]
		if n == 1 or n == 10 or n == 100 or n == 1000 then
			table.insert(self.faults, string.format("%.1f [%s] %s%s", self.clock, cx or self.e.cx, string.sub(first, 1, 400), if n > 1 then string.format(" (x%d)", n) else ""))
		end
		if n == 1 then self.log("FAULT [" .. tostring(cx or self.e.cx) .. "] " .. string.sub(text, 1, 1200)) end
	end

	-- Coming in -------------------------------------------------------------------------------------------------------------

	function Session:button(label)
		for _, d in self.e.player.PlayerGui:GetDescendants() do
			if d:IsA("TextButton") and d.Text == label then return d end
		end
		return nil
	end
	function Session:press(d)
		local e = self.e
		local was = e.cx
		e.cx = "client"
		e.signal(e.unwrap(d), "Activated"):Fire()
		e.cx = was
	end

	-- does the next bit of getting ready. Answers with true once it's all there, or with what it's doing and how far on it is
	function Session:advance()
		local e = self.e
		self.stage += 1
		local n = self.stage
		if n == 1 then
			return false, "Reading the county's rules", 0.1
		elseif n == 2 then
			local Land = self.shared("Land")
			self.Land = Land
			e.land, e.landMaterial = Land.height, Land.material
			e.flash = function() return self.client("Sky").flash end
			-- the pretend engine asks Land for the ground directly, so nothing's carved
			self.server("Build").terrain = function() end
			return false, "Raising the county", 0.2
		elseif n == 3 then
			e:start(self.sss.Main, "server")
			return false, "Starting the player's side", 0.6
		elseif n == 4 then
			e:join()
			local Net = self.shared("Net")
			e.signal(e.unwrap(Net.Report), "OnServerEvent"):Connect(function(_, kind, text)
				if kind == "fault" then
					self:fault(text, "client")
				elseif kind ~= "page" and kind ~= "ready" and kind ~= "told" and kind ~= "chosen" and kind ~= "survey" and kind ~= "device" then
					self:say(kind, string.sub(tostring(text), 1, 200))
				end
			end)
			e:start(e.game:GetService("StarterPlayer").StarterPlayerScripts.Boot.Main, "client")
			return false, "Loading", 0.75
		elseif not self.inside then
			for _ = 1, 3 do self:tick() end
			local d = self:button("GO IN") or self:button("GO BACK IN")
			if d then
				for _ = 1, 3 do self:tick() end
				self:press(d)
				self.inside = n
			elseif n > 700 then
				error("the title never let anybody in")
			end
			return false, "Loading", 0.8
		elseif n < self.inside + 10 then
			for _ = 1, 3 do self:tick() end
			return false, "Going in", 0.9
		elseif n == self.inside + 10 then
			self:guard()
			self.me = self.server("People").all[e.player]
			self:set(self.scene)
			return false, "Setting the scene", 0.95
		end
		self.ready = true
		self.clock = 0
		self.auto = Auto.new(self)
		self.pilot = Pilot.new(self)
		return true, "Ready", 1
	end

	-- is each body near you where the server says it is, and did anything hit you that you couldn't see?
	function Session:gapOf(w)
		local o = self.client("Herd").all[w.id]
		if not o then return 99, "no body" end
		if o.level == 4 or o.mesh.Parent == nil then return 98, "hidden" end
		local feet = math.min(o.w.feet[1].at.Y, o.w.feet[2].at.Y)
		return math.max(((o.w.x - w.pos) * FLAT).Magnitude, math.abs(feet - w.pos.Y) - 1), "its body is somewhere else"
	end
	function Session:guard()
		local Brain, watch = self.server("Brain"), self.watch
		local was = Brain.hurt
		Brain.hurt = function(player, by, damage, from, how)
			if player == self.e.player then
				local ok, gap, why = pcall(self.gapOf, self, by)
				watch.hurts += 1
				if ok and gap > 3 then
					watch.unseen += 1
					self:fault(string.format("Hit by something not there: %s really at %.0f,%.0f,%.0f (%s)", by.kind, by.pos.X, by.pos.Y, by.pos.Z, why), "check")
				end
			end
			return was(player, by, damage, from, how)
		end
		watch.on = true
	end
	function Session:check()
		local me = self.client("Body").feet
		local off = self.watch.off
		for _, w in self.server("Brain").all do
			if not w.dead and (w.pos - me).Magnitude < 20 and w.state ~= "down" and w.state ~= "rise" and w.t > 0.5 and not (w.kind == "lodger" and w.state == "root") then
				local gap, why = self:gapOf(w)
				if gap > 3 then
					self.watch.strays += 1
					off[w.id] = (off[w.id] or 0) + 1
					if off[w.id] == 6 then -- (a fifth of a second of it; less is only it catching up)
						self:fault(string.format("A %s's body is %.0f studs from where it really is (%s, %s)", w.kind, gap, w.state, why), "check")
					end
				else
					off[w.id] = nil
				end
			end
		end
	end

	-- Scenes ------------------------------------------------------------------------------------------------------------------

	function Session:hour(to)
		local Director, Day = self.server("Director"), self.shared("Day")
		local s = Day.untilHour((self.e.now + 1000) - Director.began, to)
		Director.began -= s
		self.e.workspace:SetAttribute("Began", Director.began)
	end
	function Session:put(x, z, y)
		local r = self.e.player.Character.HumanoidRootPart
		local Nav = self.shared("Nav")
		r.CFrame = CF.new(x, y or ((if Nav.cell(V3.new(x, 14, z)) > 0 then 13.6 else self.Land.height(x, z)) + 2.95), z) * r.CFrame.Rotation
	end
	function Session:face(at)
		local B = self.client("Body")
		local d = at - B.cf.Position
		B.yaw = math.atan2(-d.X, -d.Z)
		B.pitch = math.atan2(d.Y, math.sqrt(d.X * d.X + d.Z * d.Z))
	end
	function Session:run(secs)
		for _ = 1, math.max(1, math.floor(secs / DT + 0.5)) do self:tick() end
	end
	function Session:set(scene)
		local e, me = self.e, self.me
		if scene == "house" then
			local People, Guns = self.server("People"), self.shared("Guns")
			-- as if you'd come in from the road and seen to the three who were standing in here. Everybody else is where the
			-- game put them, and whatever comes next is up to its own Director (unless the script player's driving: whose())
			local Brain, was = self.server("Brain"), e.cx
			e.cx = "server"
			for _, w in Brain.all do if w.cell // 100 == 1 then Brain.remove(w) end end
			e.cx = was
			self:hour(20.6)
			local rifle = People.tool("rifle", 1, Guns.load(Guns.all.rifle.holds, 0, 0, 1))
			me.slots = { { name = "hammer", wear = 1 }, rifle }
			me.hand = 1
			me.counts.plank, me.counts.nails, me.counts.round762, me.counts.food, me.counts.water = 4, 16, 10, 1, 1
			me.torch = true
			People.sendBag(me)
			self:put(1.5, 8)
			self:run(0.4)
			self:face(V3.new(1.5, 17.5, 15))
			self:run(1.2)
		end
	end
	-- something for whoever's at the window to look at
	function Session:raise(x, z)
		local Wendigos = self.server("Wendigos")
		if Wendigos.one() then return nil end
		local at = V3.new(x, self.Land.height(x, z), z)
		local was = self.e.cx
		self.e.cx = "server"
		local g = Wendigos.raise(at, V3.new(0, 0, -1))
		self.e.cx = was
		if g then self:say("a Wendigo comes up out of the ground, out in the yard") end
		return g
	end

	-- Hands -------------------------------------------------------------------------------------------------------------------

	function Session:key(code, down) self:mine() self.e:key(code, down) end
	function Session:mouse(dx, dy) self:mine() self.e:mouse(dx, dy) end
	function Session:click(n, down) self:mine() self.e:button(n, down) end
	-- somebody's at the controls: whoever was driving takes their hands off
	function Session:mine()
		self.idle = 0
		if self.auto then self.auto:off() end
	end
	local touches = { began = "TouchStarted", moved = "TouchMoved", ended = "TouchEnded" }
	function Session:touch(kind, id, x, y)
		self:mine()
		local e = self.e
		self.fingers = self.fingers or {}
		local f = self.fingers[id]
		if not f then f = { id = id, UserInputType = e.Enum.UserInputType.Touch, KeyCode = 0 } self.fingers[id] = f end
		f.Position = V3.new(x, y, 0)
		if kind == "ended" then self.fingers[id] = nil end
		e:fire("UserInputService", touches[kind], f, false)
	end
	-- a button on the screen, by what's written on it, or by its place in the list of them
	function Session:tap(label)
		self:mine()
		local d = self:button(label)
		if d then self:press(d) end
		return d ~= nil
	end
	-- a line of moves, in words (pilot.luau). True, or false and what's wrong with it
	function Session:give(text)
		self.driving = false
		if self.auto then self.auto:off() end
		return self.pilot:say(text)
	end
	function Session:drive(on)
		if on and self.pilot then self.pilot:finish("the test player has the controls") end
		self.driving = on
		if on then self.idle = 1e9 elseif self.auto then self.auto:off() end
		self:whose()
	end
	-- whose night it is. At the farmhouse the script player brings its own Wendigo, and there's nobody else about; anybody
	-- playing it by hand gets the game's own night, with everything where the game put it
	function Session:whose()
		local script = self.driving == true and self.scene == "house"
		if script == (self.scripts == true) then return end
		self.scripts = script
		self.server("Director").calm = script
		if script then
			local Brain, was = self.server("Brain"), self.e.cx
			self.e.cx = "server"
			for _, w in Brain.all do Brain.remove(w) end
			self.e.cx = was
		end
	end

	-- Time --------------------------------------------------------------------------------------------------------------------

	-- true if a line of moves ended with this one
	function Session:tick()
		local e = self.e
		local pilot = if self.ready then self.pilot else nil
		if pilot then pilot:step(DT) end
		if self.ready then
			self:whose()
			self.idle += DT
			if self.driving and self.idle > 5 then self.auto:step(DT) end
		end
		e:frame(DT)
		self.clock += DT
		if self.me then
			local me = self.server("People").all[e.player]
			if me and me ~= self.me then
				self.me = me
				self:say("up again")
				if self.auto then self.auto.done = {} end
			end
		end
		if self.watch.on then self:check() end
		return pilot ~= nil and pilot:after()
	end

	function Session:info()
		local e, me = self.e, self.me
		local Body, Interact, Goal, Director = self.client("Body"), self.client("Interact"), self.client("Goal"), self.server("Director")
		local Gun = self.client("Gun")
		local herd = {}
		for id, w in self.server("Brain").all do
			local far = (w.pos - Body.feet).Magnitude
			if far < 300 then
				table.insert(herd, { id = id, kind = w.kind, state = if w.dead then "dead" else w.state, x = math.floor(w.pos.X * 10) / 10, y = math.floor(w.pos.Y * 10) / 10, z = math.floor(w.pos.Z * 10) / 10, hp = math.floor(w.hp), far = math.floor(far) })
			end
		end
		table.sort(herd, function(a, b) return a.far < b.far end)
		for i = #herd, 25, -1 do herd[i] = nil end
		local c = Interact.active or Interact.choice
		local tool = me.slots[me.hand]
		local bag = {}
		for k, n in me.counts do if n > 0 then table.insert(bag, k .. " " .. n) end end
		table.sort(bag)
		return {
			hp = math.floor(me.hp), alive = me.alive, down = me.down, food = math.floor(me.food * 100) / 100, water = math.floor(me.water * 100) / 100,
			place = self:where(), day = Director.day, hour = math.floor(Director.hour * 100) / 100,
			hand = if tool then tool.name else "nothing", bag = bag, goal = Goal.head, goalLine = Goal.line,
			sees = if c then (if c.label ~= "" then c.verb .. " " .. c.label else c.verb) else nil, bracing = Interact.bracing ~= nil, boarding = Interact.boarding ~= nil,
			x = math.floor(Body.feet.X * 10) / 10, y = math.floor(Body.feet.Y * 10) / 10, z = math.floor(Body.feet.Z * 10) / 10,
			auto = self.driving == true and self.idle > 5, doing = self.auto and self.auto.doing or "", yaw = math.floor(math.deg(Body.yaw) * 100) / 100, pitch = math.floor(math.deg(Body.pitch) * 100) / 100, live = Gun.live, spare = Gun.pocket, gun = Gun.busy, jam = Gun.jam, up = Gun.up == true, pilot = if self.pilot then self.pilot:tell() else nil, hurts = self.watch.hurts, unseen = self.watch.unseen, strays = self.watch.strays, herd = herd,
		}
	end
	function Session:where()
		local Body, Nav, Plans = self.client("Body"), self.shared("Nav"), self.shared("Plans")
		local cell = Nav.cell(Body.feet + V3.new(0, 1, 0))
		if cell > 0 then
			local plan = Plans[cell // 100]
			local room = plan and plan.rooms[cell % 100]
			if plan then return (if room then room.name .. ", " else "") .. string.lower(plan.title or plan.name) end
		end
		return "outside"
	end

	-- everything the page needs to draw this moment
	function Session:frame(hud)
		local who = {}
		for _, o in self.client("Herd").all do who[self.e.unwrap(o.mesh)] = o.kind end
		local sea = self.shared("Sea").level(self.e.now + 1000 - (self.e.workspace:GetAttribute("Began") or self.e.now + 1000))
		local Sky = self.client("Sky")
		local f = self.capture:take({ rain = Sky.rain, wind = Sky.wind, t = self.clock, sea = sea, who = who, info = if self.ready then self:info() else nil, said = self.said, faults = self.faults, flash = Sky.flash, hud = hud })
		self.said, self.faults = {}, {}
		return f
	end

	return Session
end
