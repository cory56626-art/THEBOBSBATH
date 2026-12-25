-- What stops a line of moves before it's done, with why in a few plain words; and P:threats(), who's about and what they're
-- up to. It also notes what happens, line or no line. See pilot.luau.
return function(P, V3)
	local FLAT, UP = V3.new(1, 0, 1), V3.new(0, 1, 0)
	local pi = math.pi
	local EYES = 200 -- studs: further off than this nothing's listed

	-- Who's about -------------------------------------------------------------------------------------------------------------

	-- what each kind's called. ONE: there's hardly ever a second, so the first of them has no number
	local CALL = { resident = "zombie", fresh = "runner", crusted = "crusted" }
	local ONE = { wendigo = "Wendigo", doorman = "Doorman" }
	local FAR = { wendigo = true, doorman = true, dowser = true, crusted = true, stander = true, lodger = true, wrack = true } -- worth hearing about from further off
	local names, counted = {}, {} -- id -> name, for good; what it's called -> how many so far

	local function name(w)
		local n = names[w.id]
		if not n then
			local call = CALL[w.kind] or w.kind
			counted[call] = (counted[call] or 0) + 1
			n = if ONE[w.kind] and counted[call] == 1 then call else call .. " " .. counted[call]
			names[w.id] = n
		end
		return n
	end
	-- the same, to go in a sentence: "zombie 2", "the Wendigo"
	local function the(w)
		local n = name(w)
		return if ONE[w.kind] and n == w.kind then "the " .. ONE[w.kind] else n
	end

	-- what's kept about it by whatever lives for it, for the kinds that have their own
	local OWN = { wendigo = "Wendigos", stander = "Copse", lodger = "Lodgers", goat = "Goats" }
	local function own(s, w)
		local all = OWN[w.kind] and s.server(OWN[w.kind]).all
		return all and all[w.id]
	end
	-- in a wall, or being a tree: nobody could know it's there
	local function hidden(w) return w.state == "root" and (w.kind == "stander" or (w.kind == "lodger" and w.mood == "root")) end

	local AFTER = { hunt = true, attack = true, charge = true, hold = true }
	-- is it hunting you, or looking for you?
	local function knows(s, w)
		if w.dead or w.k.tame or w.game then return false end
		local g = own(s, w)
		local mine = w.prey == s.me.player or (g and g.prey == s.me)
		if mine then return w.state ~= "wander" and w.state ~= "still" and w.state ~= "work" end
		return AFTER[w.state] == true or (w.siege and w.state ~= "still") or false
	end

	local function goat(s, w)
		local g = own(s, w)
		if w.state == "hold" then return "caught by something"
		elseif w.state == "down" or w.state == "rise" then return "on the floor"
		elseif g and g.bit then return "bitten, and shaking"
		elseif w.state == "stalk" and w.mood == "hunt" then return "running off" end
		return "standing about"
	end
	local PLAIN = {
		attack = "attacking", charge = "charging at you", bash = "breaking in", climb = "climbing in", knock = "knocking at the door", stagger = "reeling",
		down = "on the floor", rise = "getting up", still = "standing still", root = "standing still", wander = "wandering about", work = "busy",
	}
	local function plain(s, w, sure)
		if w.k.tame then return goat(s, w) end
		local st = w.state
		if w.game then return if st == "hold" then "eating a goat" else "after a goat" end
		if st == "hunt" then
			if w.mood == "cower" then return "keeping back from your gun" end
			return if w.mood ~= "stalk" and (w.seen < 1 or w.siege) then "coming at you" else "looking for you"
		elseif st == "curious" then
			return if w.mood == "rear" then "screaming" elseif w.light then "looking at a flare" elseif sure then "looking for you" else "heard something"
		elseif st == "stalk" then return if sure then "creeping up on you" else "creeping about"
		elseif st == "hold" then return "got hold of you" end
		return PLAIN[st] or st
	end

	-- how far round you'd have to turn to look at a place, in degrees: left is more than nought
	local function side(s, at)
		local B = s.client("Body")
		local d = at - B.feet
		return math.deg((math.atan2(-d.X, -d.Z) - B.yaw + pi) % (2 * pi) - pi)
	end
	local function gap(s, at) return ((at - s.client("Body").feet) * FLAT).Magnitude end
	-- a place in words: "22 studs, 10 left"
	local function where(s, at)
		local a = math.floor(side(s, at) + 0.5)
		return string.format("%d studs, %s", math.floor(gap(s, at) + 0.5), if math.abs(a) <= 3 then "dead ahead" elseif math.abs(a) >= 160 then "behind you" elseif a > 0 then a .. " left" else -a .. " right")
	end

	-- Everything alive within 200 studs that you could know about, nearest first. Goats are in it too, with tame = true: they
	-- never hurt anybody, so leave those out when you want "the nearest" to fight or to run from. A name's for good.
	--   { id, kind = the game's word, name = "zombie 2", w = the server's own table for it, far = studs, side = degrees round to it
	--     (left is more than nought), state = the game's word, knows = it's hunting you or looking for you, down = it's on the floor,
	--     plain = what it's doing, in words, tame = it's a goat }
	function P:threats()
		local s, out = self.s, {}
		for id, w in s.server("Brain").all do
			if not w.dead and not hidden(w) then
				local far = gap(s, w.pos)
				if far < EYES then
					local sure = knows(s, w)
					table.insert(out, { id = id, kind = w.kind, w = w, far = far, side = side(s, w.pos), state = w.state, knows = sure, down = w.state == "down" or w.state == "rise", plain = plain(s, w, sure), tame = w.k.tame == true })
				end
			end
		end
		table.sort(out, function(a, b) return a.far < b.far end)
		for _, t in out do t.name = name(t.w) end
		return out
	end

	-- What's happened ---------------------------------------------------------------------------------------------------------

	-- Being hit, and doors giving way, are heard about where the game says so. Nothing's changed on the way through
	local blows, thumps = {}, {}
	do
		local s = P.s
		local Brain, People, Openings = s.server("Brain"), s.server("People"), s.server("Openings")
		local by
		local hurt, harm, bash = Brain.hurt, People.hurt, Openings.bash
		Brain.hurt = function(player, w, ...)
			by = w
			hurt(player, w, ...)
			by = nil
		end
		People.hurt = function(p, damage, from, how)
			local was, up = p.hp, p.alive and not p.down
			harm(p, damage, from, how)
			if p == s.me and up and (p.hp < was or not p.alive) then table.insert(blows, { by = by, how = how, much = was - p.hp }) end
		end
		Openings.bash = function(o, force, from)
			local boards, broken, glass = Openings.count(o), o.broken, o.glass
			local gone = bash(o, force, from)
			for _, w in Brain.all do
				if w.way == o and w.state == "bash" and not w.dead then
					table.insert(thumps, { o = o, by = w, what = if o.broken and not broken then "a door's been broken down" elseif Openings.count(o) < boards then "a board's come off a " .. o.o.kind .. " (" .. Openings.count(o) .. " left)" elseif glass and not o.glass then "a window's been smashed" else nil })
					break
				end
			end
			return gone
		end
	end

	local FIGHT = { fight = true, finish = true, stomp = true, hit = true, shove = true, shoot = true, fire = true, backstab = true }
	-- what goes on in between, in a line that's a fight before or after it
	local STEP = { aim = true, forward = true, back = true, left = true, right = true, turn = true, look = true, wait = true, hand = true, crouch = true, stand = true, breath = true, load = true, still = true, listen = true }
	local GO = { go = true, run = true, sneak = true }
	local LOW = { 35, 15 }

	local kept = {} -- id -> what's been said about it: near, knows, since (when it last knew), owed (news a fight's been let get on without, so far)
	local G = { n = 0, hp = 100, fought = false, careless = 0, held = false, bleeding = false, spent = false, dry = 0, live = 0, pressed = -99, thumped = {} }
	local me = P.s.me

	local function range(w) return if FAR[w.kind] and w.kind ~= "wrack" then 130 else 45 end
	local function big(w) return ONE[w.kind] ~= nil end
	-- something that's come within range: could it matter? Not if there's a wall between you and it isn't after you
	local function matters(s, w)
		if big(w) then return true end
		local Nav = s.shared("Nav")
		local mine = Nav.cell(s.me.pos) // 100
		local its = w.cell // 100
		if mine > 0 and mine == its then return true end
		if its > 0 and w.state == "still" then return false end
		return s.server("Brain").clear(s.me.eye, w.pos + UP * 5) == true
	end
	local function look(p, c)
		local ok, t = pcall(p.find, p, c.name)
		return if ok then t else nil
	end
	-- is this a fight that's on? The stepping about before, between and after the blows is too
	local function fighting(p)
		local c = p.cmd
		if not c then return false end
		if FIGHT[c.verb] then G.fought = true return true end
		if not STEP[c.verb] then G.fought, G.foe = false, nil return false end
		if G.fought then return true end
		for _, q in p.queue do
			if FIGHT[q.verb] then return true elseif not STEP[q.verb] then return false end
		end
		return false
	end
	-- the one the move that's on is aimed at. A move can say so itself, with cmd.id
	local function aimed(p, fight)
		local c = p.cmd
		if not c then return nil end
		if G.cmd ~= c then
			G.cmd, G.thing, G.open = c, nil, false
			if FIGHT[c.verb] then
				G.thing = look(p, c)
				G.foe = G.thing and G.thing.id
			elseif not STEP[c.verb] or c.verb == "look" or c.verb == "aim" then
				local t = if string.find(c.name, "%a") then look(p, c) else nil
				G.thing = t
				G.open = t ~= nil and t.kind == "door" and t.shut == false
			elseif fight and not G.foe then
				for _, q in p.queue do
					if FIGHT[q.verb] then
						local t = look(p, q)
						G.foe = t and t.id
						break
					end
				end
			end
		end
		return c.id or (fight and G.foe) or (G.thing and G.thing.kind == "threat" and G.thing.id) or nil
	end

	local HOW = { fall = "hurt by the fall", bled = "you bled to death", cold = "you froze to death", starved = "you starved" }
	local function struck(s, b)
		if not b.by then return HOW[b.how] or "hurt" end
		return "hit by " .. the(b.by) .. " (" .. where(s, b.by.pos) .. ")"
	end

	table.insert(P.watchers, function(p)
		local s = p.s
		local now = p.clock
		p.why = nil
		local why = {} -- reasons to stop: { how much it matters, words }
		local function reason(n, words) table.insert(why, { n, words }) end

		if s.me ~= me then
			me = s.me
			G.hp, G.held, G.bleeding, G.dead = me.hp, false, false, false
			table.clear(kept)
			p:note("you're up again")
		end
		local fresh = p.co ~= nil and p.count ~= G.n -- a line that's only just been given: what there is already, it was given knowing
		local running = p.co ~= nil and not fresh
		local careless = p.count == G.careless
		if fresh then G.fought, G.foe, G.cmd = false, nil, nil end
		local fight = running and fighting(p)
		local aim = if p.co then aimed(p, fight or fighting(p)) else nil
		local hp = math.max(0, math.floor(me.hp + 0.5))

		-- you
		for _, b in blows do
			local words = struck(s, b)
			if b.how == "press" then
				if now - G.pressed > 6 then p:note(the(b.by) .. " is squeezing the life out of you") end
				G.pressed = now
			elseif me.alive then
				p:note(words .. ", " .. math.floor(b.much + 0.5) .. " off, health " .. hp)
			end
			G.last = b
			if running and not careless and not fight then reason(2, words .. ", health " .. hp) end
		end
		if running then
			for _, m in LOW do
				if G.hp >= m and me.hp < m and me.alive then
					local b = blows[#blows]
					reason(4, if b then struck(s, b) .. ", health down to " .. hp else "health down to " .. hp .. (if me.bleed > 0 then ", and you're bleeding" else ""))
				end
			end
		end
		if not me.alive then
			local b = G.last
			local words = if b and b.by then "you died, killed by " .. the(b.by) elseif b and HOW[b.how] then (if b.how == "fall" then "you died of the fall" else HOW[b.how]) else "you died"
			if not G.dead then G.dead = true p:note(words) end
			if running and (not p.cmd or p.cmd.verb ~= "wait") then reason(9, words) end
		elseif me.down ~= (G.down or false) then
			G.down = me.down
			p:note(if me.down then "you're down" else "you're on your feet again")
			if me.down and running then reason(8, "knocked down") end
		end
		table.clear(blows)
		local held = s.client("Caught").by or me.caught
		if held and not G.held then
			local w = s.server("Brain").all[held]
			local words = (if w then the(w) else "something") .. (if w and w.kind == "wrack" then " has you by the ankle" else " has got hold of you")
			p:note(words)
			if running and not careless then reason(7, words) end
		elseif G.held and not held and me.alive then
			p:note("you've got loose")
		end
		G.held = held ~= nil
		if me.bleed > 0.04 and not G.bleeding then G.bleeding = true p:note("you're bleeding") elseif me.bleed <= 0 and G.bleeding then G.bleeding = false if me.alive then p:note("the bleeding's stopped") end end

		local Body = s.client("Body")
		if Body.effort >= 0.97 and not G.spent and (Body.sprinting or s.client("Input").run or p.held.M1) then
			G.spent = true
			p:note("out of stamina")
			if running and not careless and not fight then reason(1, "out of stamina") end
		elseif Body.effort < 0.6 then
			G.spent = false
		end
		local Gun = s.client("Gun")
		local tool = me.slots[me.hand]
		if tool ~= G.tool then G.tool, G.live, G.dry = tool, Gun.live, 0
		elseif Gun.live > 0 then G.live, G.dry = Gun.live, 0
		elseif G.live > 0 then
			G.dry += 1
			if G.dry > 8 then G.live = 0 p:note("the gun's empty, " .. (if Gun.pocket > 0 then Gun.pocket .. " rounds on you" else "and you've no more rounds")) end
		end

		-- them
		local all = s.server("Brain").all
		for id in kept do if not all[id] then kept[id] = nil end end
		local after = 0
		for id, w in all do
			local r = kept[id]
			if w.dead then
				if r and not r.dead then
					r.dead = true
					local last = p.notes[#p.notes] -- a move that killed it has said so
					local told = last and now - last.t < 0.5 and string.find(last.words, "killed " .. name(w), 1, true)
					if gap(s, w.pos) < 150 and not w.k.tame and not told then p:note(the(w) .. " is dead") end
				end
				continue
			end
			local far = gap(s, w.pos)
			if w.k.tame or hidden(w) or (far > EYES and not r) then continue end
			if not r then r = { near = false, knows = false, since = -99 } kept[id] = r end
			if far > math.min(EYES, range(w) * 1.6) then r.near = false end
			local sure = knows(s, w)
			if fresh then
				r.owed = nil
				if far < range(w) then
					if big(w) and not r.near then p:note("a " .. ONE[w.kind] .. " turned up " .. where(s, w.pos)) end
					r.near = true
				end
			end
			if sure then
				if far < 60 then after += 1 end
				if not r.knows then
					r.knows = true
					if not fresh and far < EYES then
						local words = the(w) .. (if w.state == "hunt" or w.state == "attack" then " has noticed you, " else " is after you, ") .. where(s, w.pos)
						p:note(words)
						r.owed = "noticed"
						if far < range(w) then r.near = true end
					end
				end
				r.since = now
			elseif r.knows and now - r.since > 4 then
				r.knows, r.owed = false, nil
				if far < EYES then p:note(the(w) .. " has lost you") end
			end
			if not r.near and far < range(w) and p.clock // 0.2 ~= (p.clock - p.dt) // 0.2 and (r.knows or matters(s, w)) then
				r.near = true
				local words = if big(w) then "a " .. ONE[w.kind] .. " turned up " .. where(s, w.pos) .. (if r.knows then ", " .. plain(s, w, sure) else "")
					elseif r.knows then the(w) .. " is close, " .. where(s, w.pos) .. ", " .. plain(s, w, sure) else the(w) .. " turned up, " .. where(s, w.pos) .. ", " .. plain(s, w, sure)
				p:note(words)
				if not r.knows then r.owed = words end
			end
			-- news stops a line once. A fight only stops for something that's really coming
			if r.owed and running and not careless and id ~= aim and (not fight or big(w) or (r.knows and far < 35)) then
				if after <= 3 or big(w) then
					reason(if big(w) then 5 elseif r.knows then 3 else 1, if r.owed == "noticed" then the(w) .. (if fight then " is coming at you too, " else " has noticed you, ") .. where(s, w.pos) elseif r.knows then the(w) .. " has noticed you, " .. where(s, w.pos) else r.owed)
				end
				r.owed = nil
			end
		end

		-- the house
		for _, t in thumps do
			local far = gap(s, t.o.o.pos)
			if far < 80 then
				if t.what then p:note(t.what .. ", " .. where(s, t.o.o.pos) .. ", by " .. the(t.by))
				elseif now - (G.thumped[t.o] or -99) > 25 then p:note(the(t.by) .. " is beating on a " .. t.o.o.kind .. ", " .. where(s, t.o.o.pos)) end
				G.thumped[t.o] = now
			end
		end
		table.clear(thumps)

		-- where you were going
		if running and p.cmd and GO[p.cmd.verb] and G.thing and G.thing.kind ~= "threat" and p.ticks and p.ticks % 6 == 0 then
			local t = G.thing
			local ok, gone = pcall(function() return gap(s, t:feet()) > 5 and not t:here() end)
			if ok and gone then reason(1, "the " .. t.name .. " you were going to is gone")
			elseif G.open and t.shut and gap(s, t:feet()) > 6 then reason(1, "the door you were going to got shut") end
		end

		if fresh then
			G.n, G.hp = p.count, me.hp
		elseif #why > 0 then
			table.sort(why, function(a, b) return a[1] > b[1] end)
			p.why = why[1][2] .. (if #why == 2 and why[2][1] >= 2 then "; and " .. why[2][2] elseif #why > 2 then "; and " .. (#why - 1) .. " more things" else "")
		end
	end)
	table.insert(P.guards, function(p) return p.why end)

	-- "careless, go house" or "keep going, go house": the rest of the line only stops for health under 35, or for dying
	P.verbs.careless = function(p, c)
		if p.nth and p.nth > 1 then return end
		G.careless = p.count
		local rest = string.gsub(string.gsub(c.text, "^%S+%s*", ""), "^going%s*", "")
		if rest == "" then return end
		local cmds, wrong = p:parse(rest)
		if not cmds then p:stop(wrong) end
		for i, x in cmds do table.insert(p.queue, i, x) end
	end
	P.verbs.keep = function(p, c)
		if c.words[1] ~= "going" then p:stop('I don\'t know the word "keep"') end
		P.verbs.careless(p, c)
	end
end
