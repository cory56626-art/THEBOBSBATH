-- How things stand, in a few short lines of words, for whoever's giving the moves. See pilot.luau.
-- Always in this order, one topic to a line, and a line with nothing to say left out:
--   time and kills | health | stamina | how you're standing | the loudest you've been in the last 3 seconds
--   the four slots | bag | torch                     where | when | which way you're facing
--   threats, whatever's awake first                  in reach: what the use key would do, then what's near
--   goal                                             since last: what's happened since the line before this one was given
-- Which way: "20 left" is how far to turn, in degrees. How far: studs.
return function(P, V3)
	local FLAT = V3.new(1, 0, 1)
	local floor, abs, max, min, sqrt, log10 = math.floor, math.abs, math.max, math.min, math.sqrt, math.log10
	local lower, fmt = string.lower, string.format
	local function whole(x) return floor(x + 0.5) end

	-- Words ---------------------------------------------------------------------------------------------------------------------
	local MANY = { plank = "planks", nails = "nails", rags = "bandages", food = "food", water = "water", flare = "flares", round38 = "revolver rounds", shell12 = "shotgun shells", round762 = "rifle rounds", saw = "saw blades", weight = "sash weights", knife = "gutting knives", medbox = "first aid tin" }
	local ONE = { plank = "plank", nails = "nail", rags = "bandage", food = "food", flare = "flare", round38 = "revolver round", shell12 = "shotgun shell", round762 = "rifle round", saw = "saw blade", weight = "sash weight", knife = "gutting knife" }
	local KIND = { fresh = "runner", resident = "zombie", crusted = "crusted zombie" }
	local SPECIAL = { wendigo = true, doorman = true, stander = true, dowser = true, wrack = true, lodger = true }
	local STATE = { still = "asleep on its feet", wander = "hasn't noticed", curious = "coming to look", stalk = "stalking you", hunt = "coming at you", attack = "swinging at you", bash = "breaking in", climb = "climbing in", charge = "charging you", stagger = "staggered", down = "on the floor", rise = "getting up", hold = "feeding", knock = "knocking at a door", siege = "at the house", work = "at work", root = "in the wall", sealed = "shut in" }
	local COMING = { hunt = 1, attack = 1, charge = 1, climb = 1, bash = 1, stalk = 1, siege = 1, curious = 2, stagger = 2, rise = 2, down = 3, knock = 3 }
	local SOUND = { step = "steps", gun = "gunshot", hammer = "hammering", swing = "a swing", hit = "a blow", land = "landing", door = "a door", pry = "prying", glass = "glass", search = "searching", breath = "breathing", gasp = "gasping", cough = "coughing", voice = "crying out", splash = "splashing", swim = "swimming", body = "climbing", item = "handling things", twig = "a twig", thicket = "brush", bell = "a bell", knot = "the knot" }
	local MINE = { hammer = true, pry = true, door = true, glass = true, bell = true, knot = true } -- the game doesn't say whose these are
	local WAYS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }

	local function label(P, name)
		local i = P.s.shared("Items").all[name]
		return lower(if i then i.label else name)
	end
	-- keeps saying the same until it's moved properly, so that nothing flickers between two words or numbers
	local was = {}
	local function steady(key, x, by)
		local old = was[key]
		if not old or abs(x - old) > by then was[key] = x return x end
		return old
	end
	-- "20 left", "ahead", "behind", from where you're looking
	local function way(B, at)
		local d = at - B.feet
		if d.X * d.X + d.Z * d.Z < 1 then return "right here" end
		local a = whole(math.deg((math.atan2(-d.X, -d.Z) - B.yaw + math.pi) % (2 * math.pi) - math.pi))
		return if abs(a) <= 3 then "ahead" elseif abs(a) >= 176 then "behind" elseif a > 0 then a .. " left" else -a .. " right"
	end
	local function level(B, at)
		local y = at.Y - B.feet.Y
		return if y > 7 then ", above you" elseif y < -7 then ", below you" else ""
	end

	-- Noticing ------------------------------------------------------------------------------------------------------------------
	local life = { me = nil, began = 0, kills = 0, n = 1, over = nil }
	local noises = {} -- { t, level, kind, heard }, the last 3 seconds of them
	local names = {} -- what each of them was last called
	local function called(P, id, w) return names[id] or (KIND[w.kind] or w.kind) end
	local function begin(P)
		local s = P.s
		life.me, life.began, life.kills = s.me, P.clock, 0
		s.e.signal(s.e.unwrap(s.server("Brain").killed), "Event"):Connect(function(id, where, by, how)
			local w = s.server("Brain").all[id]
			if by ~= s.e.player or not w then return end
			if not w.k.tame then life.kills += 1 end
			P:note("killed " .. called(P, id, w))
		end)
		-- every sound there is goes through here on its way to whatever has ears
		local Noise = s.server("Noise")
		local emit = Noise.emit
		Noise.emit = function(at, much, carry, who, kind)
			local told, ears = Noise.told, 0
			Noise.told = function(a, l, k, w, heard) ears = heard if told then told(a, l, k, w, heard) end end
			emit(at, much, carry, who, kind)
			Noise.told = told
			if kind ~= "drip" and kind ~= "none" and (who == s.e.player or (who == nil and MINE[kind] and ((at - s.me.pos) * FLAT).Magnitude < 9)) then
				table.insert(noises, { P.clock, much, kind, ears })
			end
		end
	end
	table.insert(P.watchers, function(P)
		if not life.me then begin(P) end
		while noises[1] and noises[1][1] < P.clock - 3 do table.remove(noises, 1) end
		if P.s.me ~= life.me then
			life.me, life.began, life.kills, life.over = P.s.me, P.clock, 0, nil
			life.n += 1
			if not P.threats then P:note("you're up again") end -- (or guard.luau says so)
		elseif not life.me.alive and not life.over then
			life.over = P.clock
		end
	end)

	-- How far off an ordinary pair of ears, out in the open, would just make out something this loud. Walls bring it in, and a
	-- Wendigo hears from further. (The sums are Noise.emit's and Acoustics.arrives')
	local function carries(P, much)
		local s = P.s
		local Noise = s.server("Noise")
		local spare = much - max(Noise.floor, Noise.mask, if s.me.cell > 0 then Noise.pour - 8 else Noise.pour)
		if spare <= 0 then return 0 end
		local d = 3.3 * 10 ^ (spare / 20)
		for _ = 1, 4 do d = 3.3 * 10 ^ (max(0, spare - d * 0.012) / 20) end
		return d
	end

	-- The lines -----------------------------------------------------------------------------------------------------------------
	local function you(P, me, B)
		local s, out = P.s, {}
		local t = floor((life.over or P.clock) - life.began)
		table.insert(out, fmt("%d:%02d %s, %d kill%s%s", t // 60, t % 60, if me.alive then "alive" else "DEAD", life.kills, if life.kills == 1 then "" else "s", if life.n > 1 then ", life " .. life.n else ""))
		if not me.alive then
			table.insert(out, "you get up again by yourself in a few seconds, with nothing on you")
			return out
		end
		table.insert(out, "health " .. math.ceil(me.hp) .. (if me.bleed > 0 then fmt(", bleeding%s (%.1f a second)", if me.bleed > 0.5 then " badly" else "", me.bleed * 1.5) else ""))
		table.insert(out, fmt("stamina %d%%", whole(100 * (1 - min(1, max(0, B.effort))))) .. (if B.effort >= 1 then ", too winded to run" else ""))
		local I, H = s.client("Interact"), s.client("Hands")
		local how = {}
		if me.down then table.insert(how, "down on the floor") elseif B.fallen then table.insert(how, "fallen") end
		if B.gripped > 0 then table.insert(how, "SOMETHING HAS YOU BY THE HEAD") elseif B.leash or me.caught then table.insert(how, "SOMETHING HAS YOUR ANKLE") end
		if B.bed then table.insert(how, "lying down") elseif B.swimming then table.insert(how, "swimming") elseif B.ladder then table.insert(how, "on a ladder") elseif B.climb then table.insert(how, "climbing over") elseif B.crouched then table.insert(how, "crouched") end
		if I.boarding then table.insert(how, "nailing a board") elseif I.bracing then table.insert(how, "holding the way shut") end
		if B.aiming then table.insert(how, "aiming") end
		local v = steady("speed", B.speed, 0.6)
		table.insert(how, if v < 0.8 then "still" elseif v < 5 then "slow" elseif v < 9 then "walking" else "running")
		table.insert(out, table.concat(how, ", "))
		local loud = nil
		for _, x in noises do if not loud or x[2] > loud[2] or (x[2] == loud[2] and x[4] > loud[4]) then loud = x end end
		local d = if loud then carries(P, loud[2]) else 0
		if d < 2 then
			table.insert(out, "silent")
		else
			d = if d < 20 then whole(d) elseif d < 100 then whole(d / 5) * 5 elseif d < 400 then whole(d / 20) * 20 else 400
			table.insert(out, fmt("%s heard to %s studs%s", SOUND[loud[3]] or loud[3], if d >= 400 then "400 or more" else tostring(d), if loud[4] > 0 then ", " .. loud[4] .. " heard" else ""))
		end
		if me.ankle > 0.1 then table.insert(out, fmt("ankle hurt %d%%%s", whole(me.ankle * 100), if B.ankle >= 0.55 then ", can't run" else "")) end
		if me.arm > 0.1 then table.insert(out, fmt("arm hurt %d%%", whole(me.arm * 100))) end
		if me.water < 0.3 then table.insert(out, fmt("thirsty (%d%%)", whole(me.water * 100))) end
		if me.food < 0.3 then table.insert(out, fmt("hungry (%d%%)", whole(me.food * 100))) end
		if me.cold > 0.35 then table.insert(out, fmt("cold (%d%%)", whole(me.cold * 100))) end
		return out
	end

	local function things(P, me)
		local s = P.s
		local Guns, H = s.shared("Guns"), s.client("Hands")
		local slots, fed, empty, hand = {}, {}, {}, false
		for n = 1, 4 do
			local t = me.slots[n]
			if not t then
				table.insert(empty, n)
			else
				local name, g = label(P, t.name), Guns.all[t.name]
				local more = if n == me.hand then " IN HAND" else ""
				hand = hand or n == me.hand
				if g then
					local live, spent, jam = Guns.read(t.load)
					fed[g.ammo] = true
					more ..= fmt(" %d loaded %d spare%s", live, me.counts[g.ammo] or 0, if jam > 0 then " JAMMED" else "")
				end
				if t.wear < 0.995 then more ..= fmt(" %d%%", max(1, whole(t.wear * 100))) end
				table.insert(slots, n .. " " .. name .. more)
			end
		end
		if #empty == 4 then slots, hand = { "empty hands, 4 empty slots" }, true elseif #empty > 0 then table.insert(slots, table.concat(empty, ", ") .. " empty") end
		if not hand then table.insert(slots, "nothing in hand") end
		local bag = {}
		for k, n in me.counts do if n > 0 and not fed[k] then table.insert(bag, n .. " " .. ((if n == 1 then ONE[k] else MANY[k]) or label(P, k))) end end
		table.sort(bag, function(a, b) return string.match(a, "%a.*") < string.match(b, "%a.*") end)
		return { table.concat(slots, ", "), if #bag > 0 then "bag: " .. table.concat(bag, ", ") else "bag empty",
			if not me.torch then "no torch" elseif H.flare then "FLARE LIT" elseif H.light then "torch ON" else "torch off" }
	end

	local function where(P, B)
		local s = P.s
		local Director, Noise = s.server("Director"), s.server("Noise")
		local place = if P.placeName then P:placeName(P:cell()) else s:where()
		if place == "outside" then
			local best, far = nil, 1e9
			for id, plan in s.shared("Plans") do
				if type(plan) == "table" and plan.x and plan.z then
					local d = sqrt((plan.x - B.feet.X) ^ 2 + (plan.z - B.feet.Z) ^ 2)
					if d < far then best, far = id, d end
				end
			end
			if best then
				local plan = s.shared("Plans")[best]
				place = fmt("outside, %d from the %s (%s)", whole(far), if P.builds and P.builds[best] then P.builds[best].name else plan.name, way(B, V3.new(plan.x, B.feet.Y, plan.z)))
			end
		end
		local dark = steady("dark", s.shared("Day").dark(Director.hour), 0.08)
		local m = floor(Director.hour * 60)
		local face = (-math.deg(B.yaw)) % 360
		if not was.face or abs((face - (was.face - 1) * 45 + 180) % 360 - 180) > 26 then was.face = floor(face / 45 + 0.5) % 8 + 1 end
		return { place, fmt("day %d, %d:%02d, %s%s", Director.day, m // 60 % 24, m % 60, if dark < 0.25 then "light" elseif dark < 0.8 then "dusk" else "dark", if steady("rain", Noise.drops, 0.06) > 0.12 then ", raining" else ""), "facing " .. WAYS[was.face] }
	end

	local function threats(P, B)
		local all = {}
		if P.threats then
			for _, t in P:threats() do if not t.tame then table.insert(all, t) end end
		else
			for id, w in P.s.server("Brain").all do
				if not w.dead and not w.k.tame then table.insert(all, { w = w, id = id, name = KIND[w.kind] or w.kind }) end
			end
		end
		local out = {}
		for _, t in all do
			local w = t.w or t.ref or P.s.server("Brain").all[t.id]
			if w and not w.dead then
				if t.name then names[t.id or w.id] = t.name end
				local far = ((w.pos - B.feet) * FLAT).Magnitude
				-- one you've never laid eyes on, and that isn't after you, is only there when it's near enough to be heard
				local foe = P.foes and P.foes[t.id or w.id]
				local unseen = foe ~= nil and foe.seen == false
				if far < (if unseen and not t.knows then 40 elseif SPECIAL[w.kind] then 300 else 120) then
					table.insert(out, { far = far, rank = far * (if t.knows then 0.3 else ({ 0.3, 0.5, 0.7 })[COMING[w.state] or 9] or 1), w = w, name = t.name or w.kind, words = (t.plain or STATE[w.state] or w.state) .. (if unseen then ", not seen yet" else "") })
				end
			end
		end
		table.sort(out, function(a, b) return if a.rank ~= b.rank then a.rank < b.rank else a.w.id < b.w.id end)
		local n = #out
		for i, t in out do
			out[i] = if i > 6 then nil else fmt("%s: %s, %d studs%s, %s", t.name, way(B, t.w.pos), whole(t.far), level(B, t.w.pos), t.words)
		end
		if n > 6 then table.insert(out, "and " .. n - 6 .. " more") end
		return out
	end

	-- what there is to know about a thing that's near (around.luau), past which way it is
	local function about(t)
		local k = t.kind
		if k == "door" or k == "window" or k == "bars" or k == "arch" then
			local n = t.boards or 0
			local how = if t.broken then "broken in" elseif k == "door" then (if t.open and t.open > 0.3 then "open" else "shut") elseif k == "window" and t.glass == false then "no glass" else nil
			local boards = if n > 0 or (k == "window" and t.outer) then fmt("%d/%d boards", n, t.slots or 0) else nil
			return if how and boards then how .. ", " .. boards else how or boards
		elseif k == "search" then
			return "unsearched"
		elseif k == "knot" then
			return if t.state == "open" then "broken, not sealed" elseif t.state == "sealed" then "sealed" else nil
		end
		return nil
	end
	local DULL = { threat = true, place = true, thing = true }
	local function near(P, B, most)
		local out = {}
		local sees = P:sees()
		if sees ~= "" then table.insert(out, "[use] " .. sees) end
		local n = 0
		for _, t in P:things() do
			local far = t.far
			if far > 25 or n >= most then break end
			if not DULL[t.kind] and not t.w and t.feet and not (t.kind == "arch" and (t.slots or 0) == 0) then
				local at, words = t:feet(), about(t)
				n += 1
				local many = if t.kind == "item" and (t.count or 1) > 1 then " (" .. t.count .. ")" else ""
				table.insert(out, fmt("%s%s: %s, %d%s%s", t.name, many, way(B, at), whole(far), level(B, at), if words then ", " .. words else ""))
			end
		end
		return out
	end

	local function goal(P)
		local G = P.s.client("Goal")
		if G.head == "" then return nil end
		local line = string.match(G.line, "^(.-)[.:] ") or G.line -- (only the first of it, which says where)
		return lower(G.head) .. (if line ~= "" then ". " .. line else "")
	end

	-- everything from the line before this one on. The same thing over and over is said once, and so is a death that more than
	-- one of us noticed; and where something was then is left out, when the threats say where it is now
	local SPOT = { ",? %d+ studs, %d+ left", ",? %d+ studs, %d+ right", ",? %d+ studs, dead ahead", ",? %d+ studs, behind you" }
	local function since(P)
		local out, at, dead = {}, {}, {}
		for _, x in P.notes do
			if x.n < P.count - 1 then continue end
			local words, much = x.words, nil
			local hit, off = string.match(words, "^(hit by [^(,]-) ?%b(), (%d+) off")
			if not hit then hit, off = string.match(words, "^(.-) for (%d+)$") end
			if hit then
				words, much = hit, tonumber(off)
			elseif not string.find(words, ", by ", 1, true) then
				for _, p in SPOT do words = string.gsub(words, p, "") end
			end
			local gone = string.match(words, "^killed (.*)$") or string.match(words, "^(.*) is dead$")
			if gone then
				gone = lower(string.gsub(gone, "^the ", ""))
				if dead[gone] then continue end
				dead[gone] = true
			end
			if #words > 80 then words = string.sub(words, 1, 77) .. "..." end
			local o = at[words]
			if o then table.remove(out, table.find(out, o)) else o = { words = words, n = 0, much = 0, hurt = much ~= nil } at[words] = o end
			o.n += 1
			o.much += much or 0
			table.insert(out, o)
		end
		local cut = max(0, #out - 8)
		local all = if cut > 0 then { cut .. " older things" } else {}
		for i, o in out do
			if i > cut then table.insert(all, o.words .. (if o.hurt then (if o.n > 1 then fmt(" x%d, %d in all", o.n, o.much) else " for " .. o.much) elseif o.n > 1 then " x" .. o.n else "")) end
		end
		return all
	end

	function P:status()
		local s = self.s
		local me, B = s.me, s.client("Body")
		local out = { table.concat(you(self, me, B), " | ") }
		local function line(head, all, gap) if #all > 0 then table.insert(out, head .. table.concat(all, gap or " | ")) end end
		if me.alive then
			line("has: ", things(self, me))
			line("where: ", where(self, B))
			local foes = threats(self, B)
			line("threats: ", foes)
			line("in reach: ", near(self, B, if #foes > 2 then 5 else 8))
			local g = goal(self)
			if g then table.insert(out, "goal: " .. g) end
		end
		line("since last: ", since(self), "; ")
		return table.concat(out, "\n")
	end
end
