-- What there is round about, and finding a thing by what somebody calls it. See pilot.luau.
--
-- A thing. The same table for as long as it's there, so keep hold of it; everything that changes is worked out when you ask for it:
--   key = something that's only this one's
--   kind = "threat" | "goat" | "door" | "window" | "arch" | "bars" | "item" | "search" | "drink" | "ladder" | "bench" | "bed" | "chest" | "knot" | "bell" | "chain" | "thing" | "place"
--   name = "plank 2", what to call it: it never changes, and nothing else has it (a room can have the same name in two buildings)
--   ref = the game's own table or part for it: a server Brain body, a client Doors way, or the part the use key would work on
--   at = function(self) -> where to look at,  feet = function(self) -> where to walk to,  here = function(self) -> is it still there, and any use
--   far = studs from your feet,  side = degrees round from where you're looking, left more than nought,  up = studs above your eyes
--   seen = you've seen it.  cell = the room it's in (house * 100 + room, 0 outdoors)
-- Threats and goats have everything P:threats() says of them too (guard.luau): plain, knows, down, state, tame, w; beast = the game's word for its kind.
--   These are listed whether you've seen them or not: seen = you have at some time, last = P.clock when you last had a clear line to it (-99: never)
-- Doors, windows, arches and bars: way = the client Doors way (= ref), id, open (0 to 1), shut, broken, glass, boards, slots, outer = it's a way in
--   from outdoors, house, a, b = the cells either side, joins = "bathroom and back hall"
-- Items: item = the game's word for it ("gun38"), count, gun, slot = it takes one of your four hands' places (else it goes in a pocket)
-- Knots: house, state = "knot" | "open" (broken, wants sealing) | "sealed".  Places: sub = "building" | "room" | "spot", house
return function(P, V3)
	local FLAT, UP = V3.new(1, 0, 1), V3.new(0, 1, 0)
	local floor, sqrt, abs, max, min, clamp = math.floor, math.sqrt, math.abs, math.max, math.min, math.clamp
	local LOOK, FAR = 60, 200 -- how far off you can make a thing out; how far off it's still worth telling

	-- What people call things: the name | other words for it -------------------------------------------------------------------
	local CALLED = {
		counter = "kitchen drawers|counter cupboard cabinet", drawers = "drawers|chest", dresser = "dresser|drawers", nightstand = "bedside table|nightstand night stand", fridge = "fridge|refrigerator", metalshelf = "shelves|shelf metal", shelves = "bathroom shelf|shelves",
		toolbox = "toolbox|tool box", crate = "crate|box", crate2 = "crate|box", box = "box|cardboard", trashbag = "rubbish|trash garbage bag", car = "car|wreck", mailbox = "mailbox|postbox", counter2 = "counter|till under", gondola1 = "shop shelves|shelf", gondola2 = "shop shelves|shelf",
		freezer = "freezer", medcabinet = "medicine cabinet|medical", rack = "shelves|rack shelf", nailbins = "nail bins", toolchest = "tool chest|box", lockers = "lockers", desk = "desk", cart = "trolley|cart", sedan1 = "car", sedan2 = "car", pickup = "truck|pickup car", dumpster = "dumpster|skip",
		bin = "bin|trash garbage can", suitcase = "suitcase|bag case", kelp1 = "weed|kelp seaweed", kelp2 = "weed|kelp seaweed", net1 = "net", net2 = "net", fishbox = "fish box|crate", creel = "creel", Hatch = "hatch", bunks = "bunks|bed", cabinet = "cabinet|cupboard", line = "washing line|line", oilskins = "oilskins|coats", tins = "tins", toolcart = "tool cart|trolley",
		bed = "bed", cot = "cot|bed", sofa = "sofa|bed couch",
		gun38 = "revolver|gun pistol handgun weapon", gun12 = "shotgun|gun weapon", rifle = "rifle|gun weapon", round38 = "revolver rounds|ammo bullets 38", shell12 = "shotgun shells|ammo bullets rounds 12", round762 = "rifle rounds|ammo bullets 762",
		rags = "bandage|rags", medbox = "first aid tin|medkit med medical medicine kit health", food = "food|tin tinned can", water = "water|jug drink", nails = "nails", plank = "plank|board wood", knife = "gutting knife", torch = "torch|flashlight light", leg = "table leg|weapon handle", haft = "axe handle|haft weapon", sledge = "sledgehammer|weapon melee", wrench = "wrench|pipe weapon melee",
	}
	local HOUSE = {
		harlan = "farmhouse|farm house harlan home", shed = "shed|farm", bell = "diner|bell restaurant", drug = "drugstore|tallow drug store pharmacy", hollis = "hardware store|hollis shop", sheriff = "sheriff's office|police station", marsh = "marsh house|boarding", pruitt = "grocery|pruitts store shop", dunmore = "garage|dunmores",
		clinic = "clinic|hospital doctor", orpheum = "theater|orpheum theatre cinema movie", church = "church", mill = "mill street house|12", bunkhouse = "bunkhouse|bunk house", chandlery = "marine supply|gannet chandlery shop store", boatshed = "boat shed|boatshed", office = "harbour office|harbor", icehouse = "ice house|icehouse", cannery = "cannery|factory", cottage = "cottage|keepers house",
	}
	local ROOM = { ["house"] = "auditorium" }
	local HALL = { hall = true, ["back hall"] = true, corridor = true, passage = true, porch = true, lobby = true, ["cell row"] = true, shop = true, ["packing floor"] = true, nave = true } -- a door between one of these and somewhere else is the somewhere else's
	local NUM = { one = 1, two = 2, three = 3, four = 4, five = 5, six = 6, first = 1, second = 2, third = 3 }
	local BEAST = "monster enemy threat zombie thing creature"

	local function words(text)
		local out = {}
		for w in string.gmatch(string.gsub(string.lower(text), "'", ""), "%w+") do table.insert(out, w) end
		return out
	end

	-- A thing's own table -----------------------------------------------------------------------------------------------------
	-- the plain facts are in it; these are looked up when asked for, as they are now
	local live = {}
	function live.far(t) local d = (t:feet() - t.P.s.client("Body").feet) * FLAT return d.Magnitude end
	function live.side(t) return floor(math.deg((t.P:off(t:at()))) + 0.5) end
	function live.up(t) return floor((t:at().Y - t.P.s.client("Body").cf.Position.Y) * 10 + 0.5) / 10 end
	function live.open(t) return t.way and t.P.s.client("Doors").open(t.way) end
	function live.boards(t) return t.way and t.P.s.client("Doors").count(t.way) end
	function live.broken(t) return t.way and t.P.s.client("Doors").broken(t.way) end
	function live.glass(t) return t.way and t.P.s.client("Doors").glass(t.way) end
	function live.shut(t) return t.way and t.kind == "door" and not t.broken and t.open < 0.3 end
	function live.count(t) return t.item and (t.ref:GetAttribute("Count") or 1) or nil end
	function live.state(t) return t.kind == "knot" and (t.P.s.client("Interact").house[t.house] or "knot") or nil end
	local LIVE = { __index = function(t, k) local f = live[k] return f and f(t) end }
	local function yes() return true end

	local function thing(self, t, called)
		local name, more = string.match(called, "^([^|]*)|?(.*)$")
		t.P, t.base, t.more = self, name, words(more)
		t.words = words(name)
		t.said = table.concat(t.words, " ")
		return setmetatable(t, LIVE)
	end
	-- its number, if it wants one, the first time anybody hears of it
	local function call(self, t)
		if t.name then return end
		local n = (self.tally[t.base] or 0) + 1
		self.tally[t.base] = n
		t.num = n
		t.name = if n == 1 then t.base else t.base .. " " .. n
	end

	-- Buildings, their rooms, and the ways between them -----------------------------------------------------------------------
	local function setup(self)
		local s = self.s
		local Nav, World, Land = s.shared("Nav"), s.server("World"), s.shared("Land")
		self.parts, self.fixed, self.ways, self.rooms, self.builds, self.tally, self.been = {}, {}, {}, {}, {}, {}, {}
		self.byName, self.crowd, self.turnOf, self.lookedAt = {}, {}, 0, -9
		local function spot(name, at, more)
			local t = thing(self, { key = "at " .. name, kind = "place", sub = "spot", name = name, seen = true, cell = 0, at = function(t) return t:feet() + UP * 3.5 end, feet = if type(at) == "function" then at else function() return at end, here = yes }, name .. "|" .. (more or ""))
			table.insert(self.fixed, t)
			return t
		end
		local function ground(p, up) return V3.new(p.X, Land.height(p.X, p.Z) + (up or 0), p.Z) end

		for _, h in Nav.houses do
			if h.id > 0 then
				local id, plan = h.id, h.plan
				local b = thing(self, { key = "b" .. id, kind = "place", sub = "building", house = id, seen = true, cell = id * 100, nav = h, rooms = {}, ways = {}, here = yes }, HOUSE[plan.name] or string.lower(plan.title or plan.name))
				b.name = b.base
				for _, w in words(plan.title or "") do table.insert(b.more, w) end
				if plan.name == "harlan" then b.words = { "farmhouse", "farm", "house" } end
				self.builds[id] = b
				table.insert(self.fixed, b)
				local wide = {} -- how many ways each room has, windows left out
				for i, r in plan.rooms do
					local name = string.gsub(ROOM[r.name] or r.name, "^the ", "")
					local cell = id * 100 + i
					local t = thing(self, { key = "r" .. cell, kind = "place", sub = "room", house = id, cell = cell, name = name, room = r, area = (r.x1 - r.x0) * (r.z1 - r.z0), here = yes }, name)
					for _, w in b.words do table.insert(t.more, w) end
					t.num = NUM[t.words[1]] or NUM[t.words[#t.words]]
					local mid = h.cf * V3.new((r.x0 + r.x1) / 2, 0, (r.z0 + r.z1) / 2)
					t.at = function() return mid + UP * 3.5 end
					-- somewhere to stand, as near the middle as the furniture lets you
					t.feet = function(t)
						if not t.stand then
							local Build, Plan = s.server("Build"), s.shared("Plan")
							local best, least = mid, 1e9
							local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
							for i = 0, 12 do
								for j = 0, 12 do
									local x, z = r.x0 + 1.6 + (r.x1 - r.x0 - 3.2) * i / 12, r.z0 + 1.6 + (r.z1 - r.z0 - 3.2) * j / 12
									local d = sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
									if d < least then
										local free = true
										for _, f in plan.dress do
											if f.solid and not f.y and abs(f.x - x) < 7 and abs(f.z - z) < 7 then
												local size = Build.sizeOf(f.prop) * (f.scale or 1)
												local a = Plan.yaw(f)
												local dx, dz = x - f.x, z - f.z
												if abs(dx * math.cos(a) - dz * math.sin(a)) < size.X / 2 + 1.5 and abs(dx * math.sin(a) + dz * math.cos(a)) < size.Z / 2 + 1.5 then free = false break end
											end
										end
										if free then best, least = h.cf * V3.new(x, 0, z), d end
									end
								end
							end
							t.stand = best
						end
						return t.stand
					end
					self.rooms[cell] = t
					table.insert(b.rooms, t)
					wide[i] = 0
				end
				b.wide = wide
			end
		end

		-- doors, windows, arches, bars
		local list = {}
		for _, w in s.client("Doors").list do table.insert(list, w) end
		table.sort(list, function(a, b) return a.id < b.id end)
		for _, w in list do
			local a, b = w.model:GetAttribute("A") or 0, w.model:GetAttribute("B") or 0
			if w.kind ~= "window" then
				for _, c in { a, b } do local B = self.builds[c // 100] if B and B.wide[c % 100] then B.wide[c % 100] += 1 end end
			end
		end
		local panes, same = {}, {}
		for _, w in list do
			local B = self.builds[w.house]
			if B then
				local a, b = w.model:GetAttribute("A") or 0, w.model:GetAttribute("B") or 0
				local A_, B_ = self.rooms[a], self.rooms[b]
				local outer = not A_ or not B_
				-- whose it is: not the hall's, then whichever has the fewest ways in, then the smaller
				local own = A_ or B_
				if A_ and B_ then
					local function rank(r) return (if HALL[r.name] then 1000 else 0) + B.wide[r.cell % 100] * 10 + r.area / 1000 end
					own = if rank(B_) < rank(A_) then B_ else A_
				end
				local h = B.nav
				local n = h.inv * w.at.Position
				local gapN = w.at.ZVector
				-- which side of the building it's on, if it's on the outside of it: +z is the front
				local face, compass = nil, nil
				if outer then
					local out = if A_ then b else a -- (the one that isn't a room)
					local inner = A_ or B_
					local mid = inner:at()
					local dir = gapN * (if (w.at.Position - mid):Dot(gapN) > 0 then 1 else -1)
					local l = h.cf:VectorToObjectSpace(dir)
					face = if l.Z > 0.7 then "front" elseif l.Z < -0.7 then "back" else "side"
					compass = if abs(dir.X) > abs(dir.Z) then (if dir.X > 0 then "east" else "west") else (if dir.Z > 0 then "south" else "north")
				end
				local owner = own.base
				local base, num
				if w.kind == "window" then
					panes[w.house] = (panes[w.house] or 0) + 1
					num = panes[w.house]
					base = owner .. " window"
				elseif w.kind == "door" then
					base = if outer then face .. " door" else owner .. " door"
				elseif w.kind == "bars" then
					base = owner .. " bars"
				else
					base = if outer then face .. " doorway" else owner .. " doorway"
				end
				local more, by = {}, {}
				for _, x in { A_, B_, B } do if x and not HALL[x.name] then for _, w in x.words do table.insert(by, w) end end end
				if outer then table.insert(more, face .. " " .. compass .. (if w.kind == "door" or w.kind == "arch" then " exit out" else "")) end
				if w.kind == "arch" then table.insert(more, "arch archway opening") end
				if w.kind == "bars" then table.insert(more, "cell") end
				local at = w.at * V3.new(0, clamp((w.sill + w.head) / 2, 3.2, 5), 0)
				local t = thing(self, {
					key = "d" .. w.id, id = w.id, kind = w.kind, ref = w, way = w, slots = w.slots, house = w.house, a = a, b = b, cell = own.cell, outer = outer, face = compass, wall = face, by = by,
					joins = (if A_ then A_.name else "outside") .. " and " .. (if B_ then B_.name else "outside"),
					at = function() return at end, feet = function() return w.at.Position end, here = yes, reach = w.width / 2 + 0.6,
				}, base .. "|" .. table.concat(more, " "))
				local k = w.house .. base
				if num then
					t.num, t.name = num, base .. " " .. num
				else
					same[k] = same[k] or {}
					table.insert(same[k], t)
				end
				table.insert(B.ways, t)
				table.insert(self.ways, t)
			end
		end
		for _, l in same do
			for i, t in l do t.num = i t.name = if #l > 1 then t.base .. " " .. i else t.base end
		end
		-- a building's `feet` is just inside its front door
		for _, b in self.builds do
			local door, best = nil, 9
			for _, t in b.ways do
				if t.outer and (t.kind == "door" or t.kind == "arch") then
					local r = (if t.wall == "front" then 0 elseif t.wall == "side" then 1 else 2) + (if t.kind == "arch" then 0.5 else 0)
					if r < best then door, best = t, r end
				end
			end
			b.door = door
			local p = b.nav.cf.Position
			local stand = p
			if door then
				local inner = self.rooms[door.a] or self.rooms[door.b]
				local n = door.ref.at.ZVector
				p = door.ref.at.Position
				stand = p + n * (if (inner:at() - p):Dot(n) > 0 then 2.4 else -2.4)
			end
			b.at = function() return p + UP * 3.5 end
			b.feet = function() return stand end
		end

		-- the rest of the county
		local function near(line, at)
			local best, far = line[1], 1e9
			for i = 1, #line - 1 do
				local p, d = line[i], line[i + 1] - line[i]
				local k = clamp(((at - p) * FLAT):Dot(d * FLAT) / max(1e-3, (d * FLAT):Dot(d * FLAT)), 0, 1)
				local q = p + d * k
				local f = ((q - at) * FLAT).Magnitude
				if f < far then best, far = q, f end
			end
			return best, far
		end
		-- the roads as lines, and the two streets of the town with them
		self.roads = {}
		for _, r in Land.roads do table.insert(self.roads, r.line) end
		for _, w in { { -138, 0, 138, 0 }, { 0, -82, 0, 118 } } do
			local street = {}
			for i = 0, 20 do table.insert(street, Land.TOWN + V3.new(w[1] + (w[3] - w[1]) * i / 20, 0, w[2] + (w[4] - w[2]) * i / 20)) end
			table.insert(self.roads, street)
		end
		local start = ground(World.start.Position)
		spot("start", start, "beginning sign")
		spot("road", function()
			local me, best, far = s.client("Body").feet, nil, 1e9
			for _, line in self.roads do
				local q, f = near(line, me)
				if f < far then best, far = q, f end
			end
			return ground(best)
		end, "street")
		spot("outside", function()
			local B = s.client("Body")
			local b = self.builds[Nav.near(B.feet) // 100]
			if not b then return B.feet end
			local best, far = nil, 1e9
			for _, t in b.ways do
				if t.outer and t.kind ~= "window" and t.kind ~= "bars" and t.far < far then best, far = t, t.far end
			end
			if not best then return B.feet end
			local n, p = best.ref.at.ZVector, best.ref.at.Position
			return p + n * (if ((self.rooms[best.a] or self.rooms[best.b]):at() - p):Dot(n) > 0 then -3.6 else 3.6)
		end, "outdoors yard exit out")
		local farm = World.houses[1]
		if farm then spot("porch", (farm * CFrame_(self, 1.5, 0, 18.4)).Position, "farmhouse deck") end
		local over, best = nil, 1e9
		for i = 1, #Land.road - 1 do
			for k = 0, 9 do
				local q = Land.road[i]:Lerp(Land.road[i + 1], k / 10)
				local _, f = near(Land.creek, q)
				if f < best then over, best = q, f end
			end
		end
		if over then spot("bridge", ground(over), "creek") end
		spot("town", ground(Land.TOWN), "tallow crossroads")
		spot("harbour", ground(Land.SLIP), "harbor slip gannet")
		-- the crate at the start (nothing in it, but it's what everything's on), and beds there's no lying on yet
		for i, p in s.server("Build").folders.Dress:GetChildren() do
			local bed = p.Name == "bed" or p.Name == "cot"
			if bed or p.Name == "crate2" and not p:GetAttribute("Use") and ((p.Position - World.start.Position) * FLAT).Magnitude < 20 then
				local at = p.Position
				table.insert(self.fixed, thing(self, { key = "f" .. i, kind = "thing", ref = p, part = p, cell = Nav.near(at), at = function() return at end, feet = function() return at - UP * (p.Size.Y / 2) end,
					here = if bed then function() return not p:GetAttribute("Bed") end else yes, reach = p.Size.Magnitude / 2 }, if bed then CALLED[p.Name] else "crate|box start"))
			end
		end
		for _, p in s.e.game:GetService("CollectionService"):GetTagged("Knot") do
			local id = p:GetAttribute("House") or 1
			local t = thing(self, { key = "k" .. id, kind = "knot", ref = p, part = p, house = id, cell = Nav.near(p.Position), reach = 4,
				at = function() local k = World.knots[id] return if k and k.core then k.core.Position else p.Position end,
				feet = function() return p.Position - UP * (p.Size.Y / 2) end, here = function() return p.Parent ~= nil end }, "knot|nest growth")
			call(self, t)
			table.insert(self.fixed, t)
		end
	end
	-- (a CFrame, without the type to hand)
	function CFrame_(self, x, y, z) return self.s.e.identity + V3.new(x, y, z) end

	-- Parts you can use -------------------------------------------------------------------------------------------------------
	local USES = { take = "item", search = "search", ladder = "ladder", bench = "bench", drink = "drink", chest = "chest", ring = "bell", pull = "chain" }
	local OTHER = { ladder = "ladder", bench = "workbench|bench", drink = "rain barrel|water drink", chest = "your chest|stash storage", ring = "bell rope|ring church", pull = "whistle chain|pull" }
	local function useOf(p)
		local use = p:GetAttribute("Use")
		if p:GetAttribute("Bed") and (p:GetAttribute("Searched") or not use or use == "") then return "bed" end
		return if use == "" then nil else use
	end
	local function learn(self, p, use)
		local s = self.s
		local kind = if use == "bed" then "bed" else USES[use]
		if not kind then return nil end
		local at = p.Position
		local size = p.Size
		local cell = s.shared("Nav").near(at)
		local t = { key = "p" .. self.serial, kind = kind, ref = p, part = p, use = use, cell = cell, reach = if kind == "item" then 0.3 else size.Magnitude / 2 }
		self.serial += 1
		local called
		if kind == "item" then
			local name = p:GetAttribute("Item") or p.Name
			local item = s.shared("Items").all[name]
			t.item, t.gun, t.slot = name, item ~= nil and item.gun ~= nil, item ~= nil and item.kind == "tool"
			called = CALLED[name] or string.lower(if item then item.label else name)
			if item and item.kind == "tool" and not CALLED[name] then called ..= "|weapon melee" end
			called = (if string.find(called, "|", 1, true) then called .. " " else called .. "|") .. "item loot"
			t.at = function() return p.Position end
			t.feet = function() local q = p.Position return V3.new(q.X, t.level or q.Y, q.Z) end
			t.here = function() return p.Parent ~= nil and p:GetAttribute("Use") == "take" and p.LocalTransparencyModifier < 0.5 end
		else
			called = if kind == "search" or kind == "bed" then CALLED[p.Name] or string.lower(p.Name) else OTHER[use]
			if kind == "search" then called = (if string.find(called, "|", 1, true) then called .. " " else called .. "|") .. "container" end
			t.at = function() return p.Position end
			t.feet = function() return V3.new(at.X, at.Y - size.Y / 2, at.Z) end
			t.here = function() return p.Parent ~= nil and useOf(p) == use and (kind ~= "search" or not p:GetAttribute("Searched")) end
			if kind == "ladder" then
				local edge, out = p:GetAttribute("Edge"), p:GetAttribute("Out")
				if edge and out then t.at = function() return edge - out * 0.85 end t.feet = t.at end
			end
		end
		t = thing(self, t, called)
		local room = self.rooms[cell]
		if room then
			t.by = room.words
			t.level = self.builds[room.house].nav.cf.Position.Y
		end
		t.x, t.z = at.X, at.Z
		return t
	end
	-- what's new, what's gone, and what's near enough to be looking for: twice a second
	local function survey(self)
		self.surveyed = self.clock
		self.serial = self.serial or 1
		local me = self.s.client("Body").feet
		local mx, mz = me.X, me.Z
		local parts, pass = self.parts, (self.pass or 0) + 1
		self.pass = pass
		local crowd, about = {}, {}
		for _, p in self.s.e.game:GetService("CollectionService"):GetTagged("Use") do
			local t = parts[p]
			if t == nil and p:IsA("BasePart") then
				t = learn(self, p, useOf(p)) or { none = true }
				parts[p] = t
			end
			if t then
				t.pass = pass
				local near = t.none
				if not near then
					local dx, dz = t.x - mx, t.z - mz
					local d = dx * dx + dz * dz
					near = d < LOOK * LOOK
					if d < FAR * FAR and t.seen then table.insert(about, t) end
				end
				-- a tool chest that's yours now, a bed there's leave to lie on
				if near and not (t.use == "search" and t.kind == "search" and p:GetAttribute("Use") == "search") then
					local use = useOf(p)
					if use ~= t.use then
						local new = learn(self, p, use) or { none = true, use = use }
						new.pass, new.seen = pass, t.seen
						if new.seen and not new.none then call(self, new) table.insert(about, new) end
						parts[p], t = new, new
					elseif not t.none then
						local q = p.Position
						t.x, t.z = q.X, q.Z
					end
				end
				if near and not t.none and not t.seen then table.insert(crowd, t) end
			end
		end
		for p, t in parts do if t.pass ~= pass then parts[p] = nil end end
		for _, l in { self.ways, self.fixed } do
			for _, t in l do
				local p = t:feet()
				local dx, dz = p.X - mx, p.Z - mz
				local d = dx * dx + dz * dz
				if not t.seen then
					if d < LOOK * LOOK then table.insert(crowd, t) end
				elseif d < FAR * FAR or t.sub == "building" then
					table.insert(about, t)
				end
			end
		end
		for _, b in self.builds do
			for _, t in b.rooms do
				local p = t:at()
				local dx, dz = p.X - mx, p.Z - mz
				if dx * dx + dz * dz < LOOK * LOOK then
					if t.seen then table.insert(about, t) else table.insert(crowd, t) end
				end
			end
		end
		self.crowd, self.about = crowd, about
		self.all_ = nil
	end

	-- Seeing ------------------------------------------------------------------------------------------------------------------
	local function look(self, t, most)
		local cell = self.cell_
		if cell > 0 and (t.cell == cell or t.a == cell or t.b == cell) then return true end
		local B = self.s.client("Body")
		local eye, at = B.cf.Position, t:at()
		local d = at - eye
		if d.Magnitude > (most or LOOK) then return false end
		local hit = B.cast(eye, d)
		if not hit or hit.Instance == t.ref then return true end
		return (hit.Position - at).Magnitude < 1.1 + (t.reach or 0)
	end
	local function saw(self, t)
		if t.seen then return end
		t.seen = true
		if not t.name then call(self, t) end
		table.insert(self.about, t)
		self.all_ = nil
	end
	local function ready(self)
		if not self.parts then setup(self) end
		if not self.surveyed or self.clock - self.surveyed > 0.5 then survey(self) end
	end
	table.insert(P.watchers, function(self)
		if not self.s.ready then return end
		local cell = self.s.shared("Nav").near(self.s.client("Body").feet)
		self.cell_ = cell
		ready(self)
		if cell > 0 and not self.been[cell // 100] then self.been[cell // 100] = true end
		-- whoever's about, one of them a tick
		local foes = self.about_ or {}
		if #foes > 0 then
			self.turnOn = (self.turnOn or 0) % #foes + 1
			local t = foes[self.turnOn]
			if t.w and not t.w.dead then
				t.cell = t.w.cell or 0
				if look(self, t, 130) then t.seen, t.last = true, self.clock end
			end
		end
		local crowd = self.crowd
		for _ = 1, min(3, #crowd) do
			local i = self.turnOf % #crowd + 1
			local t = crowd[i]
			if t.seen then
				table.remove(crowd, i)
			elseif look(self, t) then
				table.remove(crowd, i)
				saw(self, t)
			else
				self.turnOf = i
			end
			if #crowd == 0 then break end
		end
	end)

	-- Where a cell is, in words: "living room, farmhouse", "outside"
	function P:placeName(cell)
		ready(self)
		local r = self.rooms[cell]
		return if r then r.name .. ", " .. self.builds[r.house].name else "outside"
	end
	-- the room you're in (house * 100 + room), or 0
	function P:cell() return self.s.shared("Nav").near(self.s.client("Body").feet) end

	-- who's about, as things: guard.luau says who and what they're called, and all it says of one is in the thing too (plain =
	-- what it's doing, knows, down, state, w). A goat's kind is "goat", so "nearest" is never one
	local COPY = { "far", "side", "state", "knows", "down", "plain", "tame", "w", "id" }
	local function threats(self)
		local s, out = self.s, {}
		self.foes = self.foes or {}
		for _, f in self:threats() do
			local w, id = f.w, f.id
			local t = self.foes[id]
			if not t or t.ref ~= w then
				local base, n = string.match(f.name, "^(.-)%s*(%d*)$")
				t = thing(self, { key = "w" .. id, kind = if f.tame then "goat" else "threat", beast = f.kind, ref = w, seen = false, last = -99, cell = 0, name = f.name, num = tonumber(n) or 1, reach = 2,
					at = function() return s.client("Herd").part(id, "head") or w.pos + V3.new(0, 5, 0) end,
					feet = function() return w.pos end, here = function() return not w.dead and s.server("Brain").all[id] == w end }, base .. "|" .. f.kind .. (if f.tame then "" else " " .. BEAST))
				self.foes[id] = t
			end
			for _, k in COPY do t[k] = f[k] end
			table.insert(out, t)
		end
		self.about_ = out
		return out
	end

	-- Everything you know of that's still there, nearest first. Asked again in the same tick, it's the same list: don't change it
	function P:things()
		if not self.cell_ then self.cell_ = self:cell() end
		ready(self)
		if self.all_ and self.allAt == self.clock then return self.all_ end
		local me = self.s.client("Body").feet
		local mx, mz = me.X, me.Z
		local out, far = {}, {}
		for _, t in threats(self) do table.insert(out, t) far[t] = t.far or 1e9 end
		for _, t in self.about do
			local d
			if t.x then d = sqrt((t.x - mx) ^ 2 + (t.z - mz) ^ 2) else d = t.far end
			if t.here == yes or d > 60 or t:here() then
				table.insert(out, t)
				far[t] = d
			end
		end
		table.sort(out, function(a, b) return far[a] < far[b] end)
		self.all_, self.allAt = out, self.clock
		return out
	end

	-- Finding -----------------------------------------------------------------------------------------------------------------
	local DROP = { nearest = true, closest = true, near = true, close = true, the = true, that = true, this = true, some = true, by = true, on = true, ["in"] = true, from = true, next = true, up = true, down = true, over = true, through = true, with = true, any = true, my = true }
	-- is this one of those words, or the start of one? (A doorway's no door, and a bat's no bathroom)
	local function fits(q, list)
		for _, w in list do
			if w == q or #q > 3 and string.sub(w, 1, #q) == q and not (q == "door" and w == "doorway") then return true end
		end
		if #q > 2 and string.sub(q, -1) == "s" then return fits(string.sub(q, 1, -2), list) end
		return false
	end
	-- how well a thing answers to it: 1 is its very name; 4 and more, only if there's nothing better. nil if it doesn't
	local function score(t, q, plain, num)
		local n = #q
		if num and t.num ~= num then
			-- (.38, 12 Mill Street: a number that's a word of its name)
			if not fits(tostring(num), t.more) then return nil end
		end
		if n == 0 then return if t.kind == "threat" and not num then 1 else nil end
		if t.said == plain or t.said .. "s" == plain or t.said == plain .. "s" then return 1 end
		local level, own = 2, false
		for _, w in q do
			if fits(w, t.words) then
				own = true
			elseif fits(w, t.more) then
				own, level = true, 3
			elseif t.by and fits(w, t.by) then
				level = 3
			else
				return nil
			end
		end
		if not own then return nil end -- (which room it's in only narrows it down)
		if t.kind ~= "place" then return level end
		return if t.sub == "building" and level == 2 then (if fits(q[1], { t.words[1] }) then 1.5 else 2.5) else level + 2
	end
	local function split_(name)
		local q, num = {}, nil
		for _, w in words(name) do
			local x = tonumber(w)
			if x then num = x elseif not DROP[w] then table.insert(q, w) end
		end
		return q, table.concat(q, " "), num
	end
	local function best(list, q, plain, num, ok)
		local got, level, far = nil, 99, 1e9
		for _, t in list do
			local l = score(t, q, plain, num)
			if l and l <= level then
				local d = t.far
				if (l < level or d < far) and (not ok or ok(t)) then got, level, far = t, l, d end
			end
		end
		return got, level
	end
	-- by name; nil if there's no such thing that you know of or could see from here
	function P:find(name)
		local q, plain, num = split_(name)
		local got, level = best(self:things(), q, plain, num)
		if got and level == 1 or #q == 0 then return got end
		-- a room of somewhere you've been, seen or not
		for id in self.been do
			local r, l = best(self.builds[id].rooms, q, plain, num)
			if r and l < level then got, level = r, l end
		end
		if got and level <= 3 then return got end
		-- what's in plain sight and hasn't been noticed yet
		survey(self)
		local new, l = best(self.crowd, q, plain, nil, function(t) return look(self, t) end)
		if new and l < level then
			saw(self, new)
			if not num or new.num == num then return new end
		end
		if got then return got end
		-- somewhere too far off to be on the list; then what you've been through already, if only to go back to
		local more = {}
		for _, t in self.fixed do if t.seen then table.insert(more, t) end end
		got = best(more, q, plain, num)
		if got then return got end
		for _, t in self.parts do if t.seen and t.kind == "search" and t.ref.Parent then table.insert(more, t) end end
		return (best(more, q, plain, num))
	end
	-- names of things near you, for when there's nothing by the name that was asked for
	function P:names(most, like)
		local out, had = {}, {}
		local first = like and string.match(like, "^%w%w%w")
		for turn = if first then 1 else 2, 2 do
			for _, t in self:things() do
				if #out >= most then break end
				if not had[t.name] and t.name and t.sub ~= "spot" and (turn == 2 or string.find(" " .. t.name, " " .. first, 1, true)) then
					had[t.name] = true
					table.insert(out, t.name)
				end
			end
		end
		return out
	end
	-- the same as find, but the line stops if there isn't one
	function P:want(name)
		local t = self:find(name)
		if t then return t end
		local near = self:names(5, name)
		if name == "" then self:stop("nothing near to do that to") end
		self:stop('I don\'t see any "' .. name .. '"' .. (if #near > 0 then ". Near you: " .. table.concat(near, ", ") else ""))
	end
end
