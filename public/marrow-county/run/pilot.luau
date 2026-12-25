-- Plays whole lines of moves for somebody: "go crate, take crowbar, fight nearest". It works the keys, the mouse and the
-- buttons, thirty times a second, exactly as a person would; nothing here changes a rule of the game. A line runs until
-- it's done, a new one takes over, or something stops it (guard.luau). Between lines the player only stands there, and the
-- page lets time go slower (loop.js); it never stops.
--
-- The other files each add to this one:  around (what's there, and finding a thing by its name), moves (getting about, doors,
-- picking up), fight, guard (what stops a line), report (how things stand, in words), map.
-- Each is a function that gets (P, V3).
return function(V3, parts)
	local Pilot = {}
	Pilot.__index = Pilot
	local UP = V3.new(0, 1, 0)
	local TURN = 0.0026 -- radians to a count of the mouse
	local pi = math.pi

	function Pilot.new(s)
		local P = setmetatable({
			s = s, e = s.e, dt = 1 / 30,
			clock = 0, -- seconds, only ever forward
			held = {}, -- keys down now
			keep = {}, -- keys that stay down when a line ends (an aim)
			verbs = {}, -- word -> function(P, cmd). cmd is below
			also = {}, -- another word for one of those
			guards = {}, -- each: function(P) -> why to stop, or nil. Asked every tick while a line runs, before the move
			watchers = {}, -- each: function(P). Every tick, line or no line, so things can be noticed between lines
			parts_ = {}, -- word -> part of a body, for "aim nearest legs"
			line = "", queue = {}, cmd = nil, co = nil, count = 0, began = 0,
			doing = "", -- a few words for the screen
			notes = {}, -- what's happened: { t = clock, n = which line it was in or after, words = "..." }, oldest first, at most 60. P:note("...") adds one
			ended = nil, -- { n, line, why, took }: how the last line ended (why: nil if it did it all)
			text = "", map_ = nil, fresh = { text = false, map = false, ended = false }, -- what the page hasn't been given yet
		}, Pilot)
		for _, name in { "around", "moves", "fight", "guard", "report", "map" } do
			if parts[name] then parts[name](P, V3) end
		end
		return P
	end

	-- Words -------------------------------------------------------------------------------------------------------------------
	-- cmd = { text = as typed, verb = the word, words = the rest of them, name = the rest in one string without the/to/at/a,
	--         n = the first number in it or nil, times = 1, or 5 for "x5" and "5 times", on = "head" | "legs" | "body" | nil }
	local SKIP = { the = true, to = true, at = true, a = true, an = true, it = true, of = true, my = true, ["for"] = true, please = true }
	local UNIT = { second = true, seconds = true, sec = true, secs = true, s = true, degrees = true, studs = true } -- after a number
	local ON = { head = "head", legs = "legs", leg = "legs", body = "body", chest = "body" }
	local AIMED = { aim = true, fire = true, hit = true, shove = true, stomp = true, fight = true, finish = true, backstab = true } -- the ones that go for a part of somebody
	function Pilot:parse(text)
		local cmds = {}
		text = string.lower(text)
		text = string.gsub(text, "%f[%a]then%f[%A]", ",")
		text = string.gsub(text, "%f[%a]and%f[%A]", ",")
		for piece in string.gmatch(text, "[^,;\n]+") do
			local c = { text = string.gsub(string.gsub(piece, "^%s+", ""), "%s+$", ""), words = {}, times = 1 }
			local names = {}
			piece = string.gsub(piece, "(%d+)%s*times", "x%1")
			local last = ""
			for w in string.gmatch(piece, "%S+") do
				local x = tonumber(string.match(w, "^x(%d+)$") or string.match(w, "^(%d+)x$") or "")
				if x then
					c.times = math.clamp(x, 1, 50)
				elseif not c.verb then
					c.verb = self.also[w] or w
				elseif ON[w] and AIMED[c.verb] then
					c.on = ON[w]
				elseif not SKIP[w] and not (UNIT[w] and tonumber(last)) then
					table.insert(names, w)
					c.n = c.n or tonumber(w)
				end
				last = w
			end
			c.words, c.name = names, table.concat(names, " ")
			if c.verb then
				if not self.verbs[c.verb] then return nil, 'I don\'t know the word "' .. c.verb .. '"' end
				table.insert(cmds, c)
			end
		end
		return cmds
	end

	-- a new line takes over from the old one. Gives back true, or false and what's wrong with it (then nothing's happened)
	function Pilot:say(text)
		if string.match(string.lower(text), "^%s*clear%s*$") or string.match(string.lower(text), "^%s*stop%s*$") then
			self:finish("cleared")
			return true
		end
		local cmds, wrong = self:parse(text)
		if not cmds then return false, wrong end
		if #cmds == 0 then return false, "Nothing to do" end
		if self.co then self:note("dropped the rest of: " .. self.line) end
		self:hands()
		self.line, self.queue, self.ended = text, cmds, nil
		self.count += 1
		self.began = self.clock
		self.co = coroutine.create(function()
			while #self.queue > 0 do
				local c = table.remove(self.queue, 1)
				self.cmd = c
				self.doing = c.text
				for i = 1, c.times do
					self.nth = i
					self.verbs[c.verb](self, c)
				end
			end
		end)
		return true
	end
	function Pilot:busy() return self.co ~= nil end

	-- the line's over: hands off. What there is to say about it goes to the page after this tick
	function Pilot:finish(why)
		if self.co then self.ended = { n = self.count, line = self.line, why = why, took = math.floor((self.clock - self.began) * 10) / 10 } self.over = true end
		self.co = nil
		self.queue, self.cmd = {}, nil
		self.doing = ""
		self:hands()
	end
	-- for a move that can't be done, or shouldn't be gone on with: ends the whole line and says why
	function Pilot:stop(why) error({ why = why }, 0) end
	function Pilot:note(words) table.insert(self.notes, { t = self.clock, n = self.count, words = words }) if #self.notes > 60 then table.remove(self.notes, 1) end end

	-- called by Session:tick, before the engine's own step
	function Pilot:step(dt)
		self.dt = dt
		self.clock += dt
		for _, w in self.watchers do w(self) end
		if not self.co then return end
		for _, g in self.guards do
			local why = g(self)
			if why then self:finish(why) return end
		end
		local co = self.co
		local ok, err = coroutine.resume(co)
		if self.co ~= co then return end
		if not ok then
			if type(err) == "table" and err.why then
				self:finish(err.why)
			else
				self.s:fault("moves: " .. tostring(err), "auto")
				self.s.log(debug.traceback(co, tostring(err)))
				self:finish("that move went wrong: " .. tostring(err))
			end
		elseif coroutine.status(co) == "dead" then
			self:finish(nil)
		end
	end
	-- called after the engine's step: how things stand, three times a second and whenever a line ends
	function Pilot:after()
		local over = self.over
		self.over = false
		self.ticks = (self.ticks or 0) + 1
		if over or self.ticks % 10 == 0 then
			local ok, text = pcall(function() return if self.status then self:status() else "" end)
			if not ok then self.s:fault("status: " .. tostring(text), "auto") elseif text ~= self.text then self.text, self.fresh.text = text, true end
		end
		if over then self.fresh.ended = true end
		if self.map and (over or self.ticks % 15 == 0) then
			local ok, map = pcall(function() return self:map() end)
			if not ok then self.s:fault("map: " .. tostring(map), "auto") self.map = nil elseif map then self.map_, self.fresh.map = map, true end
		end
		return over
	end
	-- for the page: text, map and ended are only there when they're new
	function Pilot:tell()
		local f = self.fresh
		self.fresh = { text = false, map = false, ended = false }
		return { n = self.count, busy = self.co ~= nil, doing = self.doing, left = #self.queue, text = if f.text then self.text else nil, map = if f.map then self.map_ else nil, ended = if f.ended then self.ended else nil }
	end

	-- Hands -------------------------------------------------------------------------------------------------------------------
	-- every one of these that takes time gives the tick up with coroutine.yield, so only use them inside a verb

	function Pilot:hold(k, down)
		if (self.held[k] == true) == down then return end
		self.held[k] = if down then true else nil
		if k == "M1" or k == "M2" then self.e:button(tonumber(string.sub(k, 2)), down) else self.e:key(k, down) end
	end
	function Pilot:hands()
		local all = {}
		for k in self.held do table.insert(all, k) end
		for _, k in all do if not self.keep[k] then self:hold(k, false) end end
	end
	function Pilot:wait(secs, each)
		local t = 0
		repeat
			if each and each(t) then return true end
			coroutine.yield()
			t += self.dt
		until t >= secs
		return false
	end
	function Pilot:tap(k, secs, each)
		self:hold(k, true)
		self:wait(secs or 0.08, each)
		self:hold(k, false)
		self:wait(0.07, each)
	end
	-- turns by this much, in radians: left and up are more than nought
	function Pilot:swing(yaw, pitch) self.e:mouse(-yaw / TURN, -pitch / TURN) end
	-- how far round (radians, left is more than nought) and up a place is from where you're looking
	function Pilot:off(at)
		local B = self.s.client("Body")
		local d = at - B.cf.Position
		local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
		return (math.atan2(-d.X, -d.Z) - B.yaw + pi) % (2 * pi) - pi, math.clamp(math.atan2(d.Y, math.max(flat, 0.3)), -1.3, 1.3) - B.pitch
	end
	-- one tick's worth of turning toward a place, at most `quick` radians a second. True once you're looking at it
	function Pilot:turn(at, quick)
		local yaw, pitch = self:off(at)
		local far = math.sqrt(yaw * yaw + pitch * pitch)
		local k = math.min(0.75, (quick or 14) * self.dt / math.max(far, 1e-3))
		if far > 0.002 then self:swing(yaw * k, pitch * k) end
		return far < 0.04
	end
	-- keeps turning till you're looking at it. `at` is a place, or a function that gives one
	function Pilot:look(at, secs, quick)
		return self:wait(secs or 1.2, function() return self:turn(if type(at) == "function" then at() else at, quick) end)
	end
	-- what the use key would do now: "TAKE CROWBAR", "OPEN DOOR", "" for nothing
	function Pilot:sees()
		local I = self.s.client("Interact")
		local c = I.active or I.choice
		return if c then c.verb .. (if c.label ~= "" then " " .. c.label else "") else ""
	end

	return Pilot
end
