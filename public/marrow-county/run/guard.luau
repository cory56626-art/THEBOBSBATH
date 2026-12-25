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

	table.insert(P.guards, function(p)
		if not p.s.me.alive then return "you died" end
		return nil
	end)
end
