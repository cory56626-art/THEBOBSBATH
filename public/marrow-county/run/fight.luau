-- Fighting: aiming, swinging, shoving, stomping, and seeing one off altogether. See pilot.luau.
-- All of it is the player's own buttons: M1 held back and let go, V, M2, and the feet. How long to hold a swing back, and how far
-- off to let it go, come from the same numbers the game swings by (client/Hands.luau, shared/Items.luau).
return function(P, V3)
	local V = P.verbs
	local FLAT, UP = V3.new(1, 0, 1), V3.new(0, 1, 0)
	local clamp, max, min, sqrt, exp = math.clamp, math.max, math.min, math.sqrt, math.exp
	local SLOT = { "One", "Two", "Three", "Four" }
	local GUNS = { rifle = "rifle", revolver = "gun38", pistol = "gun38", handgun = "gun38", shotgun = "gun12", gun = "" }
	local GUNVERB = { fire = true, aim = true }

	local function C(n) return P.s.client(n) end
	local function asClient(f, ...)
		local e = P.e
		local was = e.cx
		e.cx = "client"
		local a, b, c = f(...)
		e.cx = was
		return a, b, c
	end
	local function flat(v) return (v * FLAT).Magnitude end
	local function unit(v) v *= FLAT return if v.Magnitude > 0.01 then v.Unit else V3.new(0, 0, 1) end
	local function item(name) return P.s.shared("Items").all[if name == "" then "fists" else name] or P.s.shared("Items").all.fists end

	-- Who ----------------------------------------------------------------------------------------------------------------------

	local function floored(w) return w.state == "down" or w.state == "rise" end
	local function up(w) return not w.dead and not floored(w) end
	local function harmless(w) return w.k.tame == true end
	local function after(w) return w.prey ~= nil and w.state ~= "wander" and w.state ~= "curious" and w.state ~= "still" and w.state ~= "root" end
	local function dist(w) return flat(w.pos - C("Body").feet) end
	local function big(w) return w.k.firm == true or w.kind == "doorman" end -- a shove does nothing to it
	local function clean(name) return (string.gsub(string.gsub(name, "'s", ""), "%s+$", "")) end
	-- the thing somebody means by that name. fits: which of them will do; what: said if there's none
	local function who(name, fits, what)
		name = clean(name)
		if name == "nearest" or name == "it" then name = "" end
		if name ~= "" then
			local like = nil
			for _, t in P:things() do
				if t.kind == "threat" and (not fits or fits(t.ref)) then
					local n = string.lower(t.name)
					if n == name then return t end
					if not like and not string.find(name, "%d") and string.find(n, name, 1, true) then like = t end
				end
			end
			if like then return like end
			if fits then P:stop(what) end
			local t = P:want(name)
			if t.kind ~= "threat" then P:stop(t.name .. " isn't something to fight") end
			return t
		end
		local wendigo = false
		for _, t in P:things() do
			if t.kind == "threat" and not harmless(t.ref) and (not fits or fits(t.ref)) and (t.seen ~= false or after(t.ref)) then
				if t.ref.kind == "wendigo" then
					wendigo = true
				elseif t.far > 50 then -- (nobody named it, so don't go running after it)
					P:stop("nothing close to fight: " .. t.name .. " is " .. math.floor(t.far + 0.5) .. " studs off. Name it to go after it")
				else
					return t
				end
			end
		end
		P:stop(if wendigo then 'there\'s only the Wendigo; name it if you mean it' else what or "you don't see anything to fight")
	end
	local function called(w)
		for _, t in P:things() do if t.ref == w then return t.name end end
		return w.kind
	end

	-- whoever's been hit, till they're dead: then it's said, once
	local marked = {}
	local function mark(w) marked[w] = marked[w] or called(w) end
	local function tally(p)
		for w, name in marked do
			if w.dead then
				marked[w] = nil
				p:note("killed " .. name)
			elseif P.s.server("Brain").all[w.id] ~= w then
				marked[w] = nil
			end
		end
	end
	table.insert(P.watchers, tally)
	-- P.fighting: whoever's being fought just now, for anything that would otherwise stop a line for them
	table.insert(P.watchers, function(p) if not p.co then P.fighting = nil end end)

	-- Where ---------------------------------------------------------------------------------------------------------------------

	local PARTS = { head = { "head" }, legs = { "legL", "legR" }, body = { "chest", "belly" } }
	local ANY = { "head", "chest", "belly", "legL", "legR" }
	local ANYLEGS = { "legL", "legR", "belly", "chest", "head" }
	-- the bit of it to go for, and what that's called. seen: only if there's nothing between
	local function part(w, on, seen)
		local Herd, B = C("Herd"), C("Body")
		local eye = B.cf.Position
		local tall = w.kind == "wendigo" and not floored(w)
		local list = if on then PARTS[on] else (if tall then ANYLEGS else ANY)
		local best, name, far = nil, nil, 1e9
		for _, n in list do
			local at = Herd.part(w.id, n)
			if at and (not seen or not asClient(B.cast, eye, (at - eye) * 0.97)) then
				-- of two legs, the nearer
				local d = (at - eye).Magnitude
				if not best or (on == "legs" and d < far) then best, name, far = at, n, d end
				if on ~= "legs" then break end
			end
		end
		if not best and not seen then best, name = w.pos + UP * 4.5, "head" end
		return best, name
	end

	-- Swings ----------------------------------------------------------------------------------------------------------------------

	local last = {} -- how fast each is closing
	local function closing(w, d)
		local l = last[w]
		if not l or P.clock - l.t > 0.2 then
			l = { t = P.clock, d = d, v = 0 }
			last = { [w] = l }
		elseif P.clock > l.t then
			l.v += ((l.d - d) / (P.clock - l.t) - l.v) * 0.5
			l.t, l.d = P.clock, d
		end
		return l.v
	end
	-- a swing with what's in your hand, as you are now: how long to haul it back, how long it takes to get there once it's let
	-- go, how long before there's another, how far it gets, and what it does to a head
	local function heft(w)
		local B, Hands = C("Body"), C("Hands")
		local it = Hands.item
		local tired = 1 - 0.32 * clamp(B.effort, 0, 1) - 0.3 * B.arm
		local full = 90 / it.mass ^ 0.55 * tired * (if it.thrust then 1.5 else 1)
		local hurt = it.blunt * (w.k.blunt or 1) + it.blade * w.k.blade
		return {
			wind = (0.13 + 0.065 * it.mass) / tired, there = sqrt(3.5 / full), back = 0.2 + 0.09 * it.mass,
			long = if it.thrust then 1.9 + it.head else (if it.second then 1.16 else 1.31) + it.head + 0.75,
			hurt = hurt * 2.2, jar = (it.blunt * 1.3 + it.blade * 0.6) * 1.25 + w.shock > w.k.poise * 0.38,
			thrust = it.thrust == true,
		}
	end
	-- how much too far off it'll be when a swing let go of now would get there. Less than nought: it's in reach
	local function short(h, d, v)
		local lunge = if h.thrust then clamp((d - h.long + 0.7) * 5.5, 0, 7) else clamp((d - 2.2) * 5.5, 0, 11)
		return d - v * h.there - lunge * (1 - exp(-5 * h.there)) / 5 - h.long
	end
	-- A blow to the head comes down on it from above, or the shaft finds the chest first. Which way a swing goes is which way the
	-- mouse is moving when it's let go: so look a little over it while it's hauled back, and pull down as it goes
	local OVER = 0.2
	local function over(p, at)
		if not p.held.M1 or C("Hands").item.thrust then return at end
		return at + UP * (at - C("Body").cf.Position).Magnitude * OVER
	end
	-- works M1 for a full blow at it. off: how much too far it'd be. go: don't hold out for all of it. down: it's one from above.
	-- True once it's let go
	local eaten = 0
	local function arms(p, h, off, v, go, down)
		local s = C("Hands").swing
		if p.held.M1 then
			if s and s.phase == "wind" then
				eaten = 0
				if s.t >= h.wind * (if go then 0.74 else 1) - p.dt * 0.5 and off < 0 then
					if down and not h.thrust then p:swing(0, -OVER) end
					p:hold("M1", false)
					return true
				end
			elseif not s then
				eaten += p.dt
				if eaten > 0.35 then p:hold("M1", false) eaten = 0 end -- something else had that press
			end
		elseif off < max(1.5, v * (h.wind + 0.12)) then
			-- (pressed while the last one's still going, the next follows straight on)
			p:hold("M1", true)
			eaten = 0
		end
		return false
	end
	local function off(p) p:hold("W", false) p:hold("S", false) p:hold("LeftShift", false) end

	-- Feet ------------------------------------------------------------------------------------------------------------------------

	-- one tick of walking there, the way it'd be walked. False once it's plain you can't
	local way = nil
	local function step(p, to, run)
		local B = C("Body")
		if not way or p.clock - way.seen > 0.3 or flat(way.to - to) > 3 or p.clock - way.t > 1.5 then
			local legs = p.s.shared("Nav").path(B.feet, to, 0.8)
			if #legs == 0 then legs = { { at = to } } end
			local was = if way and p.clock - way.seen <= 0.3 then way else nil
			way = { to = to, t = p.clock, legs = legs, i = 1, since = if was then was.since else p.clock, from = if was then was.from else B.feet }
		end
		way.seen = p.clock
		if flat(B.feet - way.from) > 1.5 then way.from, way.since = B.feet, p.clock end
		while way.i < #way.legs and flat(way.legs[way.i].at - B.feet) < 1.1 do way.i += 1 end
		local d = (way.legs[way.i].at - B.feet) * FLAT
		local far = d.Magnitude
		if far > 0.3 then p:turn(B.cf.Position + d.Unit * 8 - UP * 0.5, 10) end
		local yaw = p:off(B.cf.Position + d)
		p:hold("S", false)
		p:hold("W", far > 0.4 and math.abs(yaw) < 0.9)
		p:hold("LeftShift", run == true and far > 6 and math.abs(yaw) < 0.4)
		local stuck = p.clock - way.since
		p:hold("A", stuck > 1 and stuck % 1.2 < 0.4)
		return stuck < 4
	end
	local function clear(w)
		local B = C("Body")
		local eye = B.cf.Position
		if not asClient(B.cast, eye, (w.pos + UP * 3.4 - eye) * 0.92) then return true end
		-- (round a door frame, or over a table: any of it will do; and if it's this close it can get at you)
		return part(w, nil, true) ~= nil or (dist(w) < 4 and w.state ~= "bash" and w.state ~= "climb" and w.state ~= "knock")
	end

	-- What's in your hands ----------------------------------------------------------------------------------------------------

	local function draw(p, slot, each)
		local bag, Hands = C("Interact").bag, C("Hands")
		if slot == bag.hand then return end
		p:hold("M1", false)
		p:tap(SLOT[slot], 0.05, each)
		local name = bag.tools[slot].name
		p:wait(1.4, function(t)
			if each then each(t) end
			return Hands.name == name and Hands.up >= 0.6
		end)
	end
	-- the best thing to hit it with
	local function club(p, w, each)
		local best, score, bag = nil, 0, C("Interact").bag
		for i = 1, 4 do
			local t = bag.tools[i]
			if t and t.name ~= "" then
				local it = item(t.name)
				if it.kind == "tool" and not it.gun then
					local s = (it.blunt + it.blade * w.k.blade) / (0.55 + 0.25 * it.mass) + (if i == bag.hand then 3 else 0)
					if s > score then best, score = i, s end
				end
			end
		end
		if best then
			draw(p, best, each)
		elseif bag.hand ~= 0 and bag.tools[bag.hand] and item(bag.tools[bag.hand].name).gun then
			p:tap(SLOT[bag.hand], 0.05, each) -- put away: there's only your fists
			p:wait(0.5, each)
		end
	end
	local function unaim(p)
		P.aiming, p.keep.M2 = nil, nil
		if p.held.M2 then
			p:wait(0.3 - (p.clock - (P.raised or 0))) -- (let go of too quick, that button's a shove)
			p:hold("M2", false)
			p:wait(0.1)
		end
	end
	local function gunOf(words)
		for _, w in words do if GUNS[w] then return GUNS[w] end end
		return nil
	end
	local function unGun(name)
		for g in GUNS do name = string.gsub(name, "%s*%f[%a]" .. g .. "%f[%A]", "") end
		return (string.gsub(string.gsub(name, "%f[%a]with%f[%A]", ""), "^%s+", ""))
	end
	-- a gun in your hands. want: which, or "" for whichever's got something in it
	local function arm(p, want, each)
		local bag, Guns = C("Interact").bag, p.s.shared("Guns")
		local best, score = nil, -1
		for i = 1, 4 do
			local t = bag.tools[i]
			if t and t.name ~= "" and item(t.name).gun and (not want or want == "" or t.name == want) then
				local s = (if t.load and Guns.read(t.load) > 0 then 2 else 0) + (if i == bag.hand then (if want then 1 else 3) else 0)
				if s > score then best, score = i, s end
			end
		end
		if not best then p:stop(if want and want ~= "" then "you haven't got that gun" else "you haven't got a gun") end
		draw(p, best, each)
	end

	-- Guns ------------------------------------------------------------------------------------------------------------------------

	-- what's being aimed at is followed while anything else is done in the line, unless that needs to look somewhere itself
	local swing = P.swing
	local steered = -9
	P.swing = function(self, yaw, pitch)
		steered = self.clock
		return swing(self, yaw, pitch)
	end
	local function follow(p, w, on)
		local at, name = part(w, on, true)
		at = at or part(w, on)
		p:turn(at, 16)
		return at, name
	end
	table.insert(P.watchers, function(p)
		local a = P.aiming
		if not a then return end
		if a.w.dead then P.aiming = nil return end
		if not p.co or p.clock - steered < 0.12 then return end
		local was = steered
		follow(p, a.w, a.on)
		steered = was
	end)
	local function raise(p)
		local Gun = C("Gun")
		if p.held.M2 and not Gun.up and Gun.busy ~= "clear" and p.clock - (P.raised or 0) > 0.4 then
			p:hold("M2", false) -- something brought it down: up again
		elseif not p.held.M2 and Gun.busy ~= "clear" then
			P.raised = p.clock
			p:hold("M2", true)
		end
	end
	-- looking right at it: whether a round let off now would go into it. And whether it'd be that bit of it
	local function on(p, w, at, name)
		local B, Herd = C("Body"), C("Herd")
		local yaw, pitch = p:off(at)
		local far = (at - B.cf.Position).Magnitude
		if sqrt(yaw * yaw + pitch * pitch) > max(0.012, 0.3 / far) then return false, false end
		local first = asClient(Herd.shot, B.cf.Position, B.cf.LookVector, far + 3)[1]
		return first == nil or first.id == w.id, first == nil or first.where == name or (string.sub(name or "", 1, 3) == "leg" and string.sub(first.where, 1, 3) == "leg")
	end
	local WORDS = { head = "its head", legs = "its legs", body = "its body" }
	-- one round into it. again: load it if there's nothing in it. each: what your feet do meanwhile
	local function shot(p, w, where, again, each)
		local Gun = C("Gun")
		local lost, waited, close = 0, 0, 0
		while not w.dead do
			if each then each() end
			local busy = Gun.busy
			if Gun.g == nil then p:stop("you haven't got a gun out") end
			if Gun.jam > 0 then
				follow(p, w, where)
				if busy == "" then p:hold("M1", not p.held.M1) end
				waited += p.dt
				if waited > 8 then p:stop("the gun's jammed and won't clear") end
			elseif busy == "load" then
				follow(p, w, where)
				p:hold("M2", false)
				if Gun.live > 0 and (not again or dist(w) < 14) then raise(p) end
			elseif busy == "" and Gun.live == 0 then
				p:hold("M1", false)
				if Gun.pocket < 1 then
					if again then return false end
					p:stop("the gun's empty, and there's nothing to put in it")
				elseif not again then
					p:stop("the gun's empty: reload")
				end
				follow(p, w, where)
				p:hold("M2", false)
				p:hold("R", not p.held.R)
			else
				p:hold("R", false)
				raise(p)
				local at, name = part(w, where, true)
				local hits, there = false, false
				if at then
					p:turn(at, 16)
					hits, there = on(p, w, at, name)
					-- some other part of it's in the way: give it a moment, and if any part will do, that'll do
					if hits and not there and busy == "" and Gun.aimed > 0.92 then close += p.dt end
				end
				if at and (not where or there or not hits) then
					lost = 0
					if busy == "" and Gun.up and Gun.aimed > 0.92 and hits and (there or close > 0.4) then
						mark(w)
						local live = Gun.live
						p:hold("M1", true)
						p:wait(0.5, function(t)
							follow(p, w, where)
							if each then each() end
							if t > 0.05 then p:hold("M1", false) end
							return t > 0.05 and (Gun.live ~= live or Gun.busy ~= "" or Gun.jam > 0)
						end)
						p:hold("M1", false)
						return true
					end
				else
					lost += p.dt
					p:hold("M1", false)
					if not at then p:turn(part(w, where), 10) end
					if lost > 3 then p:stop("no clear line to " .. (WORDS[where] or "it") .. " for 3 seconds") end
				end
			end
			coroutine.yield()
		end
		return true
	end

	V.aim = function(p, c)
		if c.name == "off" or c.name == "down" then unaim(p) p:wait(0.1) return end
		arm(p, gunOf(c.words))
		local name = unGun(c.name)
		local t = nil
		if name ~= "" or c.on then t = who(name) else
			for _, x in p:things() do if x.kind == "threat" and not harmless(x.ref) then t = x break end end
		end
		P.aiming = nil
		p.keep.M2 = true
		local Gun = C("Gun")
		local w = t and t.ref
		p:wait(1.5, function(at)
			raise(p)
			local ready = Gun.up and Gun.aimed > 0.92
			if not w then return ready end
			local a, n = follow(p, w, c.on)
			return ready and at > 0.2 and n ~= nil and on(p, w, a, n)
		end)
		if w then P.aiming = { w = w, on = c.on } end
	end
	local target = nil -- whoever the last of a "x3" was for
	V.fire = function(p, c)
		local name = unGun(c.name)
		if name == "ahead" then
			arm(p, gunOf(c.words))
			p:wait(1, function() raise(p) return C("Gun").aimed > 0.92 and C("Gun").busy == "" end)
			p:tap("M1", 0.06)
			return
		end
		if p.nth == 1 then
			target = nil
			if name == "" and P.aiming then
				target = { w = P.aiming.w, on = c.on or P.aiming.on }
			else
				local t = nil
				if name ~= "" then t = who(name) else
					for _, x in p:things() do if x.kind == "threat" and not harmless(x.ref) and part(x.ref, nil, true) then t = x break end end
					if not t then p:stop('nothing in sight to shoot at ("fire ahead" shoots anyway)') end
				end
				target = { w = t.ref, on = c.on }
			end
			arm(p, gunOf(c.words))
		end
		if not target or target.w.dead then return end
		shot(p, target.w, target.on)
		p:wait(0.04)
		tally(p)
		local next_ = p.queue[1]
		if (p.nth == c.times or target.w.dead) and not p.keep.M2 and not (next_ and GUNVERB[next_.verb]) then unaim(p) end
	end

	-- One thing at a time ---------------------------------------------------------------------------------------------------

	local function mine(p, c, fits, what)
		if p.nth == 1 then
			if P.aiming or p.held.M2 then unaim(p) end
			target = nil
			target = { w = who(c.name, fits, what).ref, on = c.on }
		end
		return if target and not target.w.dead then target.w else nil
	end
	-- V, once, and nothing held after
	local function press(p) p:hold("V", true) coroutine.yield() p:hold("V", false) end
	local function under(w)
		local Herd, B = C("Herd"), C("Body")
		local o, bit, at = asClient(Herd.floored, B.cf.LookVector, 4.8)
		return C("Interact").stomp and o ~= nil and o.id == w.id and flat(at - B.feet) < 4.6, bit
	end
	local function free()
		local H = C("Hands")
		return H.stomping == nil and H.shoving <= 0 and not (H.swing and H.swing.phase == "strike")
	end

	-- one tick of dealing with something on the floor. True when a boot's just gone up
	local over_ = { w = nil, t = 0, since = 0 }
	local function downed(p, w)
		local Hands, B = C("Hands"), C("Body")
		local at = part(w, "head")
		local d = flat(at - B.feet)
		p:turn(at, 16)
		off(p)
		local s = Hands.swing
		if p.held.M1 then
			-- there's one hauled back already: straight down with it
			if s and s.phase == "wind" then
				if s.t > heft(w).wind * 0.75 and d < 3.6 and B.cf.LookVector.Y < -0.3 then p:hold("M1", false) mark(w) return false end
			elseif not s then
				p:hold("M1", false)
			end
		elseif free() and not (s and s.phase == "wind") then
			local can, bit = under(w)
			if can then
				if over_.w ~= w or p.clock - over_.t > 1 then over_.since = p.clock end
				over_.w, over_.t = w, p.clock
				-- its head's worth four of its legs: a step nearer that, if it doesn't take long
				if bit == "head" or p.clock - over_.since > 0.6 then
					mark(w)
					p:hold("V", true)
					return true
				end
			end
		end
		p:hold("W", d > 1.5)
		return false
	end

	V.stomp = function(p, c)
		local w = mine(p, c, function(w) return not w.dead and floored(w) end, "there's nothing on the floor to stomp")
		if not w then return end
		local Hands = C("Hands")
		local done = p:wait(4, function()
			p:hold("V", false)
			if w.dead or not floored(w) then return true end
			return downed(p, w)
		end)
		if not done then off(p) p:stop("couldn't get over it to stomp") end
		coroutine.yield()
		p:hold("V", false)
		off(p)
		p:wait(0.7, function() return w.dead or Hands.stomping == nil or Hands.stomping.landed end)
		if p.nth == c.times or w.dead then p:wait(0.06) end
		tally(p)
	end
	V.shove = function(p, c)
		local w = mine(p, c, function(w) return not w.dead end)
		if not w then return end
		local Hands, Herd, B = C("Hands"), C("Herd"), C("Body")
		if dist(w) > 14 then p:stop("it's " .. math.floor(dist(w)) .. " studs off, too far to shove") end
		local ok = p:wait(3, function()
			if w.dead then return true end
			p:turn(part(w, "body"), 16)
			p:hold("W", dist(w) > 5)
			if not free() then return false end
			if floored(w) then return true end
			local first = asClient(Herd.front, B.cf.Position, B.cf.LookVector, 5.4)[1]
			return first ~= nil
		end)
		off(p)
		if w.dead then return end
		if not ok then p:stop("couldn't get close enough to shove it") end
		if floored(w) then return end
		mark(w)
		press(p)
		p:wait(0.3, function() p:turn(part(w, "body"), 12) return Hands.shoving > 0.15 end)
	end
	-- something that isn't alive: a full swing at it
	local function batter(p, at)
		local Hands = C("Hands")
		if at then p:look(at, 0.8) end
		p:hold("M1", true)
		p:wait(1.5, function() return Hands.swing ~= nil and Hands.swing.phase == "wind" and Hands.swing.t > (0.13 + 0.065 * Hands.item.mass) * 1.4 end)
		p:hold("M1", false)
		p:wait(0.5, function(t) return t > 0.05 and not (Hands.swing and Hands.swing.phase == "strike") end)
	end
	V.hit = function(p, c)
		local Hands = C("Hands")
		if p.nth == 1 then
			target = nil
			if P.aiming or p.held.M2 then unaim(p) end
			local name = clean(c.name)
			if name == "" then
				for _, x in p:things() do
					if x.kind == "threat" and not harmless(x.ref) and x.ref.kind ~= "wendigo" and x.far < 14 then target = { w = x.ref } break end
				end
				target = target or { at = false }
			else
				local x = p:want(name)
				target = if x.kind == "threat" then { w = x.ref } else { at = x.at, self = x }
			end
			if target.w and dist(target.w) > 25 then p:stop("it's " .. math.floor(dist(target.w)) .. " studs off, too far to hit") end
			if item(Hands.name).gun or Hands.name == "" then club(p, target.w or { k = { blade = 1 } }) end
		end
		local w = target.w
		if not w then batter(p, target.at and target.at(target.self)) return end
		if w.dead then return end
		local gone = p:wait(4, function()
			if w.dead then return true end
			local down = floored(w)
			local at = part(w, if down then "head" else c.on)
			local skull = not down and w.kind ~= "wendigo" and (c.on == nil or c.on == "head")
			p:turn(if skull then over(p, at) else at, 18)
			local d = flat(at - C("Body").cf.Position)
			local v, h = closing(w, d), heft(w)
			local far = if down then d - 3.6 else short(h, d, v)
			p:hold("W", far > -0.2 and d > 2.4)
			return arms(p, h, if down and C("Body").cf.LookVector.Y > -0.3 then 1 else far, v, false, skull)
		end)
		off(p)
		p:hold("M1", false)
		if not gone then p:stop("couldn't get in reach of it") end
		if w.dead then return end
		mark(w)
		p:wait(0.8, function(t)
			if not w.dead then p:turn(part(w, if floored(w) then "head" else c.on), 14) end
			return t > 0.05 and not (Hands.swing and Hands.swing.phase == "strike")
		end)
		tally(p)
	end

	-- The whole of it -------------------------------------------------------------------------------------------------------------

	-- How long till it can have hit you: it's got its arm back, or it's about to
	local function due(w, d)
		if w.state == "attack" then return if w.struck then 9 else w.strikeAt - w.t end
		if w.state == "hunt" and d < w.k.reach + 0.5 then return w.k.wind + w.cool + 0.03 end
		return 9
	end
	-- how far you'd get, going back from it for so long
	local function got(t) return if t < 0.25 then 16 * t * t else 1 + 8 * (t - 0.25) end

	local tired, cornered = false, 0
	-- one tick against somebody on their feet
	local function stand(p, w)
		local B, Hands = C("Body"), C("Hands")
		local at = part(w, if w.kind == "wendigo" then "legs" else "head")
		local d, dh = dist(w), flat(at - B.cf.Position)
		local v, h = closing(w, dh), heft(w)
		local s = Hands.swing
		local skull = w.kind ~= "wendigo"
		p:turn(if skull then over(p, at) else at, 20)
		p:hold("LeftShift", false)
		-- when would one land, if it's gone on with now
		local ours = h.there + (if not s then 0.04 + h.wind * 0.75
			elseif s.phase == "wind" then max(0, h.wind * 0.75 - s.t)
			elseif s.phase == "strike" then -min(s.t, h.there)
			else h.back - s.t + h.wind * 0.75)
		local far = short(h, dh, v)
		local its = due(w, d)
		local risky = its < 2 and (its < ours + 0.04 or not h.jar or far > 0.6)
		-- out of breath: back, facing it, till there's enough for a blow
		if B.effort > 0.95 then tired = true elseif B.effort < 0.68 then tired = false end
		if tired and p.held.S and B.speed < 1.5 then cornered += p.dt elseif not tired then cornered = 0 end
		if risky and not (s and s.phase == "strike" and h.jar) then
			local need = w.k.reach + 1.3 - d + (if its > 0.16 then 1 else 0)
			local shove = not big(w) and d < 5.4 and free() and its > 0.14
			if got(its) - (if p.held.S then 0 else 0.3) < need and shove then
				-- it's on top of you: get it off
				p:hold("M1", false)
				p:hold("S", false)
				p:hold("V", true)
				mark(w)
				return
			end
			p:hold("W", false)
			p:hold("S", true)
			-- and if it's in reach anyway, let it have it on the way out
			if arms(p, h, far, v, true, skull) then mark(w) end
			return
		end
		-- what's in your hands won't even rock it: get it over, and use your boots
		if not h.jar and not h.thrust and not big(w) and not tired and w.k.poise > 60 then
			p:hold("M1", false)
			p:hold("S", false)
			p:hold("W", d > 4.6)
			if free() and d < 5.2 and w.state ~= "rise" and #asClient(C("Herd").front, B.cf.Position, B.cf.LookVector, 5.4) > 0 then
				mark(w)
				p:hold("V", true)
			end
			return
		end
		if tired and cornered < 0.5 and d < 14 then
			p:hold("W", false)
			p:hold("S", w.k.run < 8 or d < 8)
			if not p.held.M1 and (w.k.run > 8 and d < 9) then arms(p, h, far, v, false, skull) end
			if p.held.M1 and arms(p, h, far, v, false, skull) then mark(w) end
			return
		end
		p:hold("S", false)
		-- the quick ones come to you; the rest are gone to
		local wait = w.k.run > 8 and v > 3 and d > 5
		p:hold("W", far > -0.3 and dh > 2.6 and not wait)
		if arms(p, h, far, v, its < 2 or w.k.run > 8, skull) then mark(w) p:hold("W", false) end
	end

	-- goal: the one that's to die, or nil for every one of them that's after you
	local function duel(p, goal, named)
		local Brain, Hands = p.s.server("Brain"), C("Hands")
		if P.aiming or p.held.M2 then unaim(p) end
		local began, quiet, cur, held_ = p.clock, 0, goal, 0
		tired, cornered = false, 0
		local function foes(within) -- (the ones you can't see come after all of those you can)
			local out = {}
			for _, w in Brain.all do
				if not w.dead and w ~= goal and not harmless(w) and (w.kind ~= "wendigo" or named == "wendigo") and after(w) then
					local d = dist(w)
					if d < within then
						if clear(w) then table.insert(out, { w = w, d = d }) elseif not goal then table.insert(out, { w = w, d = d, hid = 20 }) end
					end
				end
			end
			table.sort(out, function(a, b) return a.d + (a.hid or 0) < b.d + (b.hid or 0) end)
			return out
		end
		local first = goal
		if not first then
			local f = foes(25)[1]
			if not f then p:stop("nothing's after you") end
			first = f.w
		end
		club(p, first, function() p:turn(part(first, "head"), 14) end)
		local look, others = 0, {}
		while true do
			p:hold("V", false)
			if goal and goal.dead then break end
			look -= p.dt
			if look <= 0 then look, others = 0.1, foes(if goal then 9 else 25) end
			-- who to see to first: whoever's up and near, and then whoever's on the floor
			local best, score = goal, if goal then (if floored(goal) then 30 else dist(goal)) else 1e9
			for _, o in others do
				if not o.w.dead then
					local d = dist(o.w)
					local n = if floored(o.w) then (if d < 12 then 12 + d else 40 + d) else d + (if o.w.state == "attack" then -4 else 0) + (if goal then 1.5 else 0) + (o.hid or 0)
					if o.w == cur then n -= 1.5 end
					if n < score then best, score = o.w, n end
				end
			end
			if not best then
				off(p)
				p:hold("M1", false)
				quiet += p.dt
				if quiet > 0.3 then break end
			else
				quiet = 0
				if best ~= cur then way = nil end
				cur = best
				P.fighting = cur
				local d = dist(cur)
				if floored(cur) and d < 9 then
					downed(p, cur)
				elseif d < 13 and clear(cur) then
					p:hold("A", false)
					way = nil
					stand(p, cur)
				elseif after(cur) and cur.k.run > 8 and d < 40 and closing(cur, d) > 2 then
					off(p) -- it's coming
					p:turn(part(cur, "head"), 10)
				else
					p:hold("M1", false)
					local breaking = cur.state == "bash" or cur.state == "climb" or cur.state == "knock"
					if breaking then
						-- it's on its way in: wait for it, out of the way of whatever it's coming through
						off(p)
						p:hold("A", false)
						p:hold("S", d < 5)
						p:turn(part(cur, "head"), 10)
						held_ += p.dt
						if held_ > 12 then off(p) p:stop("it's " .. math.floor(d) .. " studs off, still breaking in") end
					elseif not step(p, cur.pos) then
						off(p)
						p:hold("A", false)
						p:stop("can't get to it from here")
					end
				end
			end
			if p.clock - began > 60 then p:stop("still at it after a minute") end
			coroutine.yield()
		end
		off(p)
		p:hold("A", false)
		p:hold("V", false)
		if p.held.M1 then p:hold("M1", false) end
		P.fighting = nil
		tally(p)
	end
	-- the same, with a gun
	local function gunfight(p, goal, want)
		arm(p, want, function() p:turn(part(goal, "head"), 14) end)
		P.fighting = goal
		while not goal.dead do
			local fine = shot(p, goal, nil, true, function()
				local d = dist(goal)
				p:hold("S", up(goal) and after(goal) and d < 11)
			end)
			if not fine then
				p:note("out of rounds")
				p:hold("S", false)
				unaim(p)
				return duel(p, goal, goal.kind)
			end
		end
		p:hold("S", false)
		P.fighting = nil
		tally(p)
		unaim(p)
	end

	V.fight = function(p, c)
		target = nil
		local gun, name = gunOf(c.words), clean(unGun(c.name))
		if name == "all" or name == "them all" or name == "everything" or name == "them" then
			if not gun then return duel(p, nil) end
			local some = false
			while true do
				local near, d = nil, 70
				for _, w in p.s.server("Brain").all do
					if not w.dead and after(w) and not harmless(w) and w.kind ~= "wendigo" and dist(w) < d then near, d = w, dist(w) end
				end
				if not near then if not some then p:stop("nothing's after you") end return end
				some = true
				gunfight(p, near, gun)
			end
		end
		local w = who(name).ref
		if gun then gunfight(p, w, gun) else duel(p, w, w.kind) end
	end
	V.finish = function(p, c)
		local w = who(c.name, function(w) return not w.dead and floored(w) end, "it isn't on the floor").ref
		duel(p, w, w.kind)
	end
	V.backstab = function(p, c)
		local w = who((string.gsub(string.gsub(c.name, "^up%s*", ""), "^on%s*", ""))).ref
		local B = C("Body")
		local function knows() return after(w) or w.sure > 0.5 end
		if P.aiming or p.held.M2 then unaim(p) end
		club(p, w)
		local stood = not B.crouched
		if stood then p:tap("C") end
		local began, let, risen = p.clock, false, false
		while not w.dead and not knows() and not let do
			local me = unit(B.feet - w.pos)
			local d, side = dist(w), me:Dot(w.face)
			local at = part(w, if w.kind == "wendigo" then "legs" else "head")
			local dh = flat(at - B.cf.Position)
			if side < 0 and d < 9 and clear(w) then
				local v, h = closing(w, dh), heft(w)
				local skull = w.kind ~= "wendigo"
				p:turn(if skull then over(p, at) else at, 12)
				local far = short(h, dh, v)
				p:hold("W", far > -0.5 and dh > 2.6)
				p:hold("A", false)
				-- up, and at it: within a few steps it'll feel you there however quiet you are, so the last of it's quick
				if not risen and dh < 8.6 and side < -0.5 then
					risen = true
					p:hold("C", B.crouched)
					if not p.held.M1 then p:hold("M1", true) end
				elseif risen then
					p:hold("C", false)
				end
				let = arms(p, h, far + 0.4, v, false, skull)
			else
				-- round behind it, keeping well out
				local to = w.pos - w.face * 3
				if side > -0.3 and d < 22 then
					local turn = if me.X * w.face.Z - me.Z * w.face.X > 0 then 1 else -1
					local a = 0.7 * turn
					local r = clamp(d, 8, 13)
					to = w.pos + V3.new(me.X * math.cos(a) + me.Z * math.sin(a), 0, me.Z * math.cos(a) - me.X * math.sin(a)) * r
				end
				p:hold("M1", false)
				if not step(p, to) then off(p) p:hold("A", false) p:stop("can't get round behind it") end
			end
			if p.clock - began > 45 then off(p) p:stop("couldn't get behind it") end
			coroutine.yield()
		end
		if not let then off(p) end
		p:hold("C", false)
		p:hold("A", false)
		if let then
			-- (and on in, right behind it: it'll know you're there as soon as you're close)
			mark(w)
			p:wait(0.6, function(t)
				if not w.dead then p:turn(part(w, "head"), 12) end
				return w.dead or t > 0.05 and not (C("Hands").swing and C("Hands").swing.phase == "strike")
			end)
			off(p)
		else
			p:hold("M1", false)
			if not w.dead then p:note("it noticed you coming") end
		end
		if stood and B.crouched then p:tap("C") end
		if not w.dead then duel(p, w, w.kind) end
		tally(p)
	end
	-- "sneak up zombie" is this; "sneak kitchen" only goes there quietly (moves.luau)
	local creep = V.sneak
	V.sneak = function(p, c)
		if c.words[1] ~= "up" and c.words[1] ~= "behind" and creep then return creep(p, c) end
		local words = table.move(c.words, 2, #c.words, 1, {})
		c.words, c.name = words, table.concat(words, " ")
		return V.backstab(p, c)
	end

	for a, b in { shoot = "fire", swing = "hit", attack = "fight", kill = "fight", push = "shove", kick = "stomp" } do P.also[a] = b end
end
