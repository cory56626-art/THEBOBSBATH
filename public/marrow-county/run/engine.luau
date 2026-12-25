-- The pretend engine, made over for the page: does what the game's own tests/engine.luau does, but the things in it are
-- its own plain tables and not Lune's, so nothing has to be wrapped, and it keeps track of what changed. Give it the
-- values (types.luau), the place as text (data/place.txt) and a way to get at each script's code.
return function(T, Json, place_: string, chunk: (number) -> any)
	local V3new, vdot, vabs, vfloor, vmag = vector.create, vector.dot, vector.abs, vector.floor, vector.magnitude
	local floor, abs, max, min, ceil, huge = math.floor, math.abs, math.max, math.min, math.ceil, math.huge
	local rawtype, getmt, setmt, insert, clone, find = type, getmetatable, setmetatable, table.insert, table.clone, table.find
	local CF, V2, Enum, typeof_ = T.CFrame, T.Vector2, T.Enum, T.typeof
	local mk = T.mk
	local ZERO, IDENTITY = T.Vector3.zero, CF.identity
	local Engine = {}

	-- what the text says ----------------------------------------------------------------------------------------------------
	local UN = { ["\\"] = "\\", t = "\t", n = "\n", r = "\r" }
	local function plain(s) if string.find(s, "\\", 1, true) then s = string.gsub(s, "\\(.)", UN) end return s end
	local function numbers(s) local t = string.split(s, ",") for i, x in t do t[i] = if x == "nan" then 0 / 0 else tonumber(x) or 0 end return t end
	local function dec(s)
		local c, r = string.sub(s, 1, 1), string.sub(s, 2)
		if c == "n" then return if r == "nan" then 0 / 0 else tonumber(r)
		elseif c == "s" then return plain(r)
		elseif c == "t" then return true
		elseif c == "f" then return false
		elseif c == "e" then local a, b = string.match(r, "^(%w+)%.(.+)$") local e = rawget(Enum, a) return e and rawget(e, b)
		elseif c == "F" then local p = string.split(r, "|") return T.Font.new(p[1], Enum.FontWeight[p[2]], Enum.FontStyle[p[3]])
		elseif c == "b" then return T.BrickColor.new(r)
		elseif c == "S" then
			local k = {}
			for i, x in string.split(r, ";") do local n = numbers(x) k[i] = T.NumberSequenceKeypoint.new(n[1], n[2], n[3]) end
			return T.NumberSequence.new(k)
		elseif c == "C" then
			local k = {}
			for i, x in string.split(r, ";") do local n = numbers(x) k[i] = T.ColorSequenceKeypoint.new(n[1], T.Color3.new(n[2], n[3], n[4])) end
			return T.ColorSequence.new(k)
		end
		local n = numbers(r)
		if c == "v" then return V3new(n[1], n[2], n[3])
		elseif c == "w" then return V2.new(n[1], n[2])
		elseif c == "c" then return CF.new(table.unpack(n))
		elseif c == "k" then return T.Color3.new(n[1], n[2], n[3])
		elseif c == "u" then return T.UDim.new(n[1], n[2])
		elseif c == "U" then return T.UDim2.new(n[1], n[2], n[3], n[4])
		elseif c == "r" then return T.Rect.new(n[1], n[2], n[3], n[4])
		elseif c == "R" then return T.NumberRange.new(n[1], n[2])
		end
		return nil
	end

	local class = {} -- by name: what it comes from, what it has, what each of those starts as
	local tree = {}
	for line in string.gmatch(place_, "[^\n]+") do
		local kind = string.sub(line, 1, 1)
		if kind == "I" then insert(tree, line) continue end
		local f = string.split(line, "\t")
		if kind == "E" then
			local items = {}
			for i = 3, #f do local a, b = string.match(f[i], "^(.+):(%-?%d+)$") insert(items, { a, tonumber(b) }) end
			T.enum(f[2], items)
		elseif kind == "K" then
			local own = {}
			for i = 5, #f do local a, b = string.match(f[i], "^([^:]+):(.+)$") if a then own[a] = b end end
			class[f[2]] = { name = f[2], super = f[3], own = own, first = {}, text = nil }
		elseif kind == "D" then
			class[f[2]].text = f
		end
	end

	function Engine.open(options: any)
		options = options or {}
		local e: any = { now = 0, cx = "server", threads = {}, faults = {}, extra = setmt({}, { __mode = "k" }), changed = {}, log = {}, options = options, bound = {}, wires = 0, sounds = {}, Enum = Enum, rev = 0 }
		e.dirty = e.changed
		local out = options.print or print

		-- signals --------------------------------------------------------------------------------------------------------------
		local Signal = { __kind = "RBXScriptSignal" }
		Signal.__index = Signal
		T.kind[Signal] = "RBXScriptSignal"
		local Link = { __kind = "RBXScriptConnection" }
		Link.__index = Link
		T.kind[Link] = "RBXScriptConnection"
		function Link:Disconnect()
			self.Connected = false
			local list = self.of.list
			local i = find(list, self)
			if i then table.remove(list, i) end
		end
		function Signal.new() return setmt({ list = {} }, Signal) end
		function Signal:Connect(f)
			local c = setmt({ f = f, Connected = true, cx = e.cx, of = self }, Link)
			insert(self.list, c)
			return c
		end
		Signal.ConnectParallel = Signal.Connect
		function Signal:Once(f)
			local c
			c = self:Connect(function(...) c:Disconnect() f(...) end)
			return c
		end
		function Signal:Wait()
			local co = coroutine.running()
			self:Once(function(...) e:resume(co, ...) end)
			return coroutine.yield()
		end

		function e:fault(m)
			local s = tostring(m)
			self.faults[s] = (self.faults[s] or 0) + 1
			if self.onFault then self.onFault(s, self.cx) return end
			if self.faults[s] == 1 then out("FAULT [" .. self.cx .. "] " .. string.sub(s, 1, 900)) end
		end
		function e:resume(co, ...)
			local ok, err = coroutine.resume(co, ...)
			if not ok then self:fault(tostring(err) .. "\n" .. debug.traceback(co)) end
		end
		-- the same, for a plain function: a coroutine that's done with one goes on to the next
		local idle = {}
		local function runner(f, ...)
			f(...)
			while true do
				insert(idle, coroutine.running());
				(function(g, ...) g(...) end)(coroutine.yield())
			end
		end
		local create, resume = coroutine.create, coroutine.resume
		local function go(f, ...)
			local co = table.remove(idle) or create(runner)
			local ok, err = resume(co, f, ...)
			if not ok then e:fault(tostring(err) .. "\n" .. debug.traceback(co)) end
		end
		function Signal:Fire(...)
			local list = self.list
			local n = #list
			if n == 0 then return end
			local was = e.cx
			if n == 1 then
				local c = list[1]
				e.cx = c.cx
				go(c.f, ...)
				e.cx = was
				return
			end
			for _, c in clone(list) do
				if c.Connected then
					e.cx = c.cx
					go(c.f, ...)
					e.cx = was
				end
			end
		end

		local signals = setmt({}, { __mode = "k" })
		e.signals = signals
		local function signal(key, name)
			local t = signals[key]
			if not t then t = {} signals[key] = t end
			local s = t[name]
			if not s then s = Signal.new() t[name] = s end
			return s
		end
		e.signal = signal
		local function store(i) local t = e.extra[i] if not t then t = {} e.extra[i] = t end return t end
		e.store = store
		e.wrap, e.unwrap = function(x) return x end, function(x) return x end

		-- the ground every two studs, for telling at a glance that a ray is well clear of it ----------------------------------------
		local heights = {}
		local function rough(x, z)
			local cx, cz = floor(x * 0.5), floor(z * 0.5)
			local key = cx * 65536 + cz
			local h = heights[key]
			if not h then h = e.land(cx * 2 + 1, cz * 2 + 1) heights[key] = h end
			return h
		end

		-- where everything solid is, for rays: a grid of squares, each with a list of the boxes in it. A box is:
		-- 1 middle, 2-4 its axes, 5-7 half its size, 8 CanQuery, 9 CanCollide, 10 the part, 11 the last ray that looked at it,
		-- 12-15 the squares it's in, 16 whether it's in the list of big things instead
		local CELL = 12
		local grid, big = {}, {}
		local parts = {} -- every part in the world, in no order
		e.parts = parts
		local function drop(list, f)
			local i = find(list, f)
			if i then
				local n = #list
				list[i] = list[n]
				list[n] = nil
			end
		end
		local function unplace(f)
			if f[16] then drop(big, f) return end
			for x = f[12], f[13] do for z = f[14], f[15] do
				local c = grid[x * 65536 + z]
				if c then drop(c, f) end
			end end
		end
		local function place(p, first)
			local cf, s = p.CFrame, p.Size
			local at, r, u, l = cf.Position, cf.XVector, cf.YVector, cf.ZVector
			local half = (vabs(r) * s.X + vabs(u) * s.Y + vabs(l) * s.Z) * 0.5
			local x0, x1, z0, z1 = floor((at.X - half.X) / CELL - 0.001), floor((at.X + half.X) / CELL + 0.001), floor((at.Z - half.Z) / CELL - 0.001), floor((at.Z + half.Z) / CELL + 0.001)
			local f = p._f
			f[1], f[2], f[3], f[4], f[5], f[6], f[7] = at, r, u, l, s.X * 0.5, s.Y * 0.5, s.Z * 0.5
			if not first then
				if f[12] == x0 and f[13] == x1 and f[14] == z0 and f[15] == z1 then return end
				unplace(f)
			end
			if x0 ~= x0 or x1 - x0 > 1e5 or z1 - z0 > 1e5 then x0, x1, z0, z1 = 0, -1, 0, -1 end -- (nowhere)
			f[12], f[13], f[14], f[15] = x0, x1, z0, z1
			f[16] = (x1 - x0 + 1) * (z1 - z0 + 1) > 160
			if f[16] then insert(big, f) return end
			for x = x0, x1 do for z = z0, z1 do
				local key = x * 65536 + z
				local c = grid[key]
				if c then c[#c + 1] = f else grid[key] = { f } end
			end end
		end
		local INCLUDE = Enum.RaycastFilterType.Include
		local GROUND_ = Enum.Material.Ground
		local stamp = 0
		e.rays = 0
		function e:cast(o, d, params)
			stamp += 1
			local ray = stamp
			local solid, include, filter = false, false, false
			if params then
				solid = params.RespectCanCollide
				include = params.FilterType == INCLUDE
				local list = params.FilterDescendantsInstances
				if include or #list > 0 then
					filter = true
					for _, i in list do i._p._s = ray end
				end
			end
			local best, bf, bn, bm = 1, nil, nil, nil
			local ox, oy, oz, dx, dy, dz = o.X, o.Y, o.Z, d.X, d.Y, d.Z
			local function consider(f)
				if f[11] == ray then return end
				f[11] = ray
				if not f[8] or solid and not f[9] then return end
				local rel = o - f[1]
				local t0, t1, ax, sg = 0, best, nil, 1
				local n = f[3]
				local a, b, s = vdot(n, rel), vdot(n, d), f[6]
				if b < 1e-9 and b > -1e-9 then
					if a > s or a < -s then return end
				elseif b > 0 then
					local ta, tb = (-s - a) / b, (s - a) / b
					if ta > 0 then t0, ax, sg = ta, n, -1 end
					if tb < t1 then t1 = tb end
					if t0 > t1 then return end
				else
					local ta, tb = (s - a) / b, (-s - a) / b
					if ta > 0 then t0, ax, sg = ta, n, 1 end
					if tb < t1 then t1 = tb end
					if t0 > t1 then return end
				end
				n = f[2]
				a, b, s = vdot(n, rel), vdot(n, d), f[5]
				if b < 1e-9 and b > -1e-9 then
					if a > s or a < -s then return end
				elseif b > 0 then
					local ta, tb = (-s - a) / b, (s - a) / b
					if ta > t0 then t0, ax, sg = ta, n, -1 end
					if tb < t1 then t1 = tb end
					if t0 > t1 then return end
				else
					local ta, tb = (s - a) / b, (-s - a) / b
					if ta > t0 then t0, ax, sg = ta, n, 1 end
					if tb < t1 then t1 = tb end
					if t0 > t1 then return end
				end
				n = f[4]
				a, b, s = vdot(n, rel), vdot(n, d), f[7]
				if b < 1e-9 and b > -1e-9 then
					if a > s or a < -s then return end
				elseif b > 0 then
					local ta, tb = (-s - a) / b, (s - a) / b
					if ta > t0 then t0, ax, sg = ta, n, -1 end
					if tb < t1 then t1 = tb end
					if t0 > t1 then return end
				else
					local ta, tb = (s - a) / b, (-s - a) / b
					if ta > t0 then t0, ax, sg = ta, n, 1 end
					if tb < t1 then t1 = tb end
					if t0 > t1 then return end
				end
				if not ax or t0 >= best then return end -- started inside: Roblox ignores it too
				if filter then
					local q = f[10]._p
					local found = false
					while q do
						if q._s == ray then found = true break end
						q = q._up
					end
					if found ~= include then return end
				end
				best, bf, bn = t0, f[10], ax * sg
			end
			for _, f in big do consider(f) end
			-- square by square along the ray
			local x, z = floor(ox / CELL), floor(oz / CELL)
			local sx, sz = if dx > 0 then 1 else -1, if dz > 0 then 1 else -1
			local ax_, az_ = if dx ~= 0 then abs(CELL / dx) else huge, if dz ~= 0 then abs(CELL / dz) else huge
			local tx = if dx > 0 then ((x + 1) * CELL - ox) / dx elseif dx < 0 then (x * CELL - ox) / dx else huge
			local tz = if dz > 0 then ((z + 1) * CELL - oz) / dz elseif dz < 0 then (z * CELL - oz) / dz else huge
			while true do
				local c = grid[x * 65536 + z]
				if c then for _, f in c do consider(f) end end
				if tx < tz then
					if tx > best then break end
					x += sx
					tx += ax_
				else
					if tz > best then break end
					z += sz
					tz += az_
				end
			end
			if e.land and (not filter or (e.terrain._s == ray) == include) then
				-- march over the heightfield, asking for its exact height only near it
				local over = oy - rough(ox, oz)
				if over > 5 or oy - e.land(ox, oz) > 0 then
					local t = nil
					if abs(dx) < 1e-6 and abs(dz) < 1e-6 then
						if dy < 0 and (over + 5 > 0 and over - 5 < -dy * best) then t = (oy - e.land(ox, oz)) / -dy end
					else
						local n = math.clamp(ceil(vmag(d) / 1.5), 1, 400)
						local prev, land = nil, e.land
						local hx, hz, lh
						for i = 1, n do
							local v = (i - 1) / n
							if v > best then break end
							local u = i / n
							local px, py, pz = ox + dx * u, oy + dy * u, oz + dz * u
							local cx, cz = floor(px * 0.5), floor(pz * 0.5)
							if cx ~= hx or cz ~= hz then
								hx, hz = cx, cz
								local key = cx * 65536 + cz
								lh = heights[key]
								if not lh then lh = land(cx * 2 + 1, cz * 2 + 1) heights[key] = lh end
							end
							if py - lh < 5 then
								local g = py - land(px, pz)
								if g <= 0 then
									prev = oy + dy * v - land(ox + dx * v, oz + dz * v)
									t = (i - 1 + prev / (prev - g)) / n
									break
								end
							end
						end
					end
					if t and t < best then
						local px, pz = ox + dx * t, oz + dz * t
						best, bf = t, e.terrain
						local land = e.land
						bn = V3new(land(px - 0.5, pz) - land(px + 0.5, pz), 1, land(px, pz - 0.5) - land(px, pz + 0.5))
						bn /= vmag(bn)
						bm = e.landMaterial and e.landMaterial(px, pz) or GROUND_
					end
				end
			end
			if not bf then return nil end
			return { Instance = bf, Position = o + d * best, Normal = bn, Distance = vmag(d) * best, Material = bm or bf.Material }
		end

		-- instances ------------------------------------------------------------------------------------------------------------------
		-- Each is an empty table that reads from `p`, where its properties are, so that every write can be seen. In p, besides:
		-- _me the thing itself, _p p itself, _c its class, _kids, _up its parent's p, _w in the world?, _f its box, _s the last
		-- ray that has it in its filter, _n its place in the list of parts, _tags, _attr, _dead
		local GET, SET, METHODS = {}, {}, {}
		e.GET, e.SET, e.METHODS = GET, SET, METHODS
		local EVENTS = {}
		for c, names in {
			Instance = "Changed ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged Destroying AttributeChanged", BasePart = "Touched TouchEnded", RemoteEvent = "OnServerEvent OnClientEvent", UnreliableRemoteEvent = "OnServerEvent OnClientEvent", BindableEvent = "Event",
			RunService = "Heartbeat RenderStepped PreRender PreSimulation PostSimulation PreAnimation Stepped", UserInputService = "InputBegan InputChanged InputEnded TouchStarted TouchMoved TouchEnded WindowFocusReleased WindowFocused LastInputTypeChanged GamepadConnected GamepadDisconnected JumpRequest TouchTap",
			Players = "PlayerAdded PlayerRemoving", TextChatCommand = "Triggered", ScriptContext = "Error", Humanoid = "Died StateChanged HealthChanged Running FreeFalling Landed Jumping", GuiButton = "Activated MouseButton1Click MouseButton1Down MouseButton1Up", GuiObject = "InputBegan InputEnded InputChanged MouseEnter MouseLeave", AudioPlayer = "Ended Looped", HapticEffect = "Ended", AudioTextToSpeech = "Ended Looped",
			Player = "CharacterAdded CharacterRemoving Chatted Idled", TextBox = "FocusLost Focused", GuiService = "MenuOpened MenuClosed",
		} do EVENTS[c] = {} for n in string.gmatch(names, "%S+") do EVENTS[c][n] = true end end

		local f32cell = buffer.create(4)
		local function isInstance(x) if rawtype(x) ~= "table" then return false end local m = getmt(x) return m ~= nil and rawtype(m) == "table" and rawget(m, "__kind") == "Instance" end
		e.isInstance = isInstance
		-- what each kind of value has to be, and what it's kept as. Nothing back means it won't do
		local TAKES: any = {
			Bool = function(v) if rawtype(v) == "boolean" then return v end return nil end,
			Float32 = function(v) if rawtype(v) == "number" then buffer.writef32(f32cell, 0, v) return buffer.readf32(f32cell, 0) end return nil end,
			Float64 = function(v) if rawtype(v) == "number" then return v end return nil end,
			Int32 = function(v) if rawtype(v) == "number" then return if v >= 0 then floor(v) else -floor(-v) end return nil end,
			String = function(v) if rawtype(v) == "string" then return v end return nil end,
			Vector3 = function(v) if rawtype(v) == "vector" then return v end return nil end,
		}
		TAKES.Int64, TAKES.ContentId, TAKES.BinaryString, TAKES.Content = TAKES.Int32, TAKES.String, TAKES.String, TAKES.String
		local function takes(t)
			local f = TAKES[t]
			if f then return f end
			local en = string.match(t, "^Enum%.(%w+)$")
			if en then
				local E = rawget(Enum, en)
				f = function(v) if typeof_(v) == "EnumItem" and v.EnumType == E then return v end return nil end
			else
				if t == "OptionalCFrame" then t = "CFrame" end
				f = function(v) if typeof_(v) == t then return v end return nil end
			end
			TAKES[t] = f
			return f
		end

		local function resolve(c)
			local C = class[c]
			if not C then return nil end
			if C.done then return C end
			C.done = true
			local isa, types, line = {}, {}, {}
			local at = c
			while at and class[at] do
				isa[at] = true
				insert(line, at)
				for k, t in class[at].own do if types[k] == nil then types[k] = t end end
				at = class[at].super
			end
			isa.Instance = true
			C.isa, C.types = isa, types
			C.part = isa.BasePart == true and c ~= "Terrain"
			C.gui = isa.GuiBase == true or isa.UIBase == true or isa.UIComponent == true
			C.light = isa.Light == true
			-- the most particular first
			local order = {}
			for _, where in { EVENTS, GET, SET, METHODS } do for k in where do if isa[k] and not find(order, k) then insert(order, k) end end end
			local rank = function(x) return if x == c then 0 elseif x == "Instance" then 9 elseif x == "BasePart" or x == "GuiObject" then 5 elseif x == "WorldRoot" or x == "GuiBase2d" then 6 else 3 end
			table.sort(order, function(a, b) local p, q = rank(a), rank(b) if p ~= q then return p < q end return a < b end)
			C.order = order
			local get, event, look = {}, {}, {}
			for _, k in order do
				for n, f in GET[k] or {} do if get[n] == nil then get[n] = f end end
				for n in EVENTS[k] or {} do event[n] = true end
				for n, f in METHODS[k] or {} do if look[n] == nil then look[n] = f end end
			end
			for n in get do look[n] = nil event[n] = nil end
			for n in event do look[n] = nil end
			C.get, C.event, C.look, C.write = get, event, look, {}
			-- what it starts as
			local t: any = { _c = C, _kids = {}, _up = false, _w = false, _f = false, _s = 0, _n = 0, _tags = false, _attr = false, _dead = false, _me = false, _p = false, _rig = false }
			if C.text then
				for i = 3, #C.text do
					local k, v = string.match(C.text[i], "^([^:]+):(.*)$")
					if k ~= "ClassName" and v ~= "_" and get[k] == nil and look[k] == nil and event[k] == nil then t[k] = dec(v) end
				end
			end
			t.Name, t.ClassName = c, c
			C.start = t
			return C
		end

		local function lookup(p, k)
			local C = p._c
			local m = C.look[k]
			if m ~= nil then return m end
			local g = C.get[k]
			local me = p._me
			if g then return g(me, me) end
			if C.event[k] then return signal(me, k) end
			local t = C.types[k]
			if t then
				if t == "Ref" or t == "PhysicalProperties" or t == "OptionalCFrame" then return nil end
				local x = e.extra[me]
				if x and x[k] ~= nil then return x[k] end
				error(`{C.name} "{p.Name}": Failed to get property '{k}' - missing default value ({k})`, 2)
			end
			for _, c in p._kids do if c.Name == k then return c end end
			local x = e.extra[me]
			if x and x[k] ~= nil then return x[k] end
			error(`{C.name} "{p.Name}": {tostring(k)} is not a valid member of {p.Name} ({tostring(k)})`, 2)
		end
		local PROPS = { __index = lookup }

		local changed = e.changed
		local lights = {}
		e.lights = lights
		-- which part something is on, if it's one of the few things on a part that show
		local ON = { Decal = 1, Texture = 1, SpecialMesh = 1, SurfaceGui = 1, TextLabel = 2, SurfaceAppearance = 1 }
		local function shows(p) -- something about how it looks has changed
			local C = p._c
			if C.part then
				changed[p._me] = changed[p._me] or true
			elseif ON[C.name] then
				local q = p._up
				if q and ON[C.name] == 2 and not q._c.part then q = q._up end
				if q and q._c.part then changed[q._me] = 2 end
			elseif C.name == "Bone" then
				local q = p._up
				if q and q._c.part then q._rig = true changed[q._me] = 2 end
			end
		end
		local function enter(p)
			p._w = true
			local C = p._c
			if C.part then
				if not p._f then p._f = { ZERO, ZERO, ZERO, ZERO, 0, 0, 0, true, true, p._me, 0, 0, 0, 0, 0, false } end
				local f = p._f
				f[8], f[9] = p.CanQuery, p.CanCollide
				place(p, true)
				local n = #parts + 1
				parts[n] = p
				p._n = n
				changed[p._me] = true
			elseif C.light then
				lights[p._me] = true
			elseif ON[C.name] or C.name == "Bone" then
				shows(p)
			end
			for _, k in p._kids do enter(k._p) end
		end
		local function leave(p)
			p._w = false
			if p._c.part then
				unplace(p._f)
				local n, last = p._n, #parts
				local q = parts[last]
				parts[n] = q
				q._n = n
				parts[last] = nil
				p._n = 0
				changed[p._me] = true
			elseif p._c.light then
				lights[p._me] = nil
			elseif ON[p._c.name] then
				shows(p)
			end
			for _, k in p._kids do leave(k._p) end
		end
		local function detach(p)
			local up = p._up
			if up then
				if p._w and ON[p._c.name] then shows(p) end
				local kids = up._kids
				local i = if kids[#kids] == p._me then #kids else find(kids, p._me)
				if i then table.remove(kids, i) end
				p._up = false
				p.Parent = nil
			end
		end
		local function parent(p, v)
			detach(p)
			if v then
				local q = v._p
				insert(q._kids, p._me)
				p._up = q
				p.Parent = v
				if q._w ~= p._w then
					if q._w then enter(p) else leave(p) end
				elseif p._w then
					shows(p)
				end
			elseif p._w then
				leave(p)
			end
			if p._c.gui then e.rev += 1 end
		end
		local function setParent(self, p, v)
			if v ~= nil and not isInstance(v) then error(`{p.ClassName} "{p.Name}".Parent = {tostring(v)}: expected an Instance`, 3) end
			if p._dead and v then error(`The Parent property of {p.Name} is locked, current parent: NULL, new parent {v}`, 3) end
			local q = v and v._p
			while q do if q == p then error(`Attempt to set parent of {p.Name} to {v} would result in circular reference`, 3) end q = q._up end
			local old = p._up and p._up._me
			parent(p, v)
			if old and old ~= v then local s = signals[old] if s and s.ChildRemoved then s.ChildRemoved:Fire(self) end end
			if v then local s = signals[v] if s and s.ChildAdded then s.ChildAdded:Fire(self) end end
		end

		-- how to write each property of each class, worked out the first time
		local function writer(C, k)
			local s = nil
			for _, c in C.order do local t = SET[c] if t and t[k] ~= nil then s = t[k] break end end
			local w
			if s then
				w = function(self, _, v) s(self, v, v) end
			elseif k == "Parent" then
				w = setParent
			else
				local t = C.types[k]
				if not t or k == "ClassName" then return nil end
				local take = if t ~= "Ref" then takes(t) else nil
				local none = t == "PhysicalProperties"
				local box, flag = C.part and (k == "CFrame" or k == "Size"), C.part and (k == "CanQuery" and 8 or k == "CanCollide" and 9)
				local look = C.part and k ~= "Name" and k ~= "CanTouch" and k ~= "Anchored" or ON[C.name]
				local gui = C.gui
				local event = "changed:" .. k
				w = function(self, p, v)
					local x
					if take then
						x = take(v)
						if x == nil and not (none and v == nil) then
							error(`{C.name} "{p.Name}".{k} = {tostring(v)}: Failed to set property '{k}' - expected {t}, got {typeof_(v)}{if typeof_(v) == "EnumItem" then " " .. tostring(v) else ""}`, 3)
						end
					else
						if v ~= nil and not isInstance(v) then error(`{C.name} "{p.Name}".{k} = {tostring(v)}: Failed to set property '{k}' - expected Instance, got {typeof_(v)}`, 3) end
						x = v
					end
					local old = rawget(p, k)
					p[k] = x
					if box then
						if p._w then place(p) end
					elseif flag and p._f then
						p._f[flag] = x
					end
					if old ~= x then
						if look and p._w then shows(p) elseif gui then e.rev += 1 end
					end
					local all = signals[self]
					if all then local on = all[event] if on then on:Fire() end end
				end
			end
			C.write[k] = w
			return w
		end
		local function newindex(self, k, v)
			local p = self._p
			local w = p._c.write[k] or writer(p._c, k)
			if not w then error(`{p.ClassName} "{p.Name}".{tostring(k)} = {tostring(v)}: {tostring(k)} is not a valid member of {p.Name}`, 2) end
			w(self, p, v)
		end
		local function called(self) return self.Name end
		local function make(p)
			local me = setmt({}, { __index = p, __newindex = newindex, __tostring = called, __kind = "Instance" })
			p._me, p._p = me, p
			return me
		end
		local function new(c)
			local C = if rawtype(c) == "string" then resolve(c) else nil
			if not C then error(`Failed to create Instance - '{tostring(c)}' is not a valid class name`, 3) end
			local p = clone(C.start)
			p._kids = {}
			setmt(p, PROPS)
			return make(p)
		end
		e.new = new

		local function descendants(i, out_)
			for _, k in i._kids do
				out_[#out_ + 1] = k
				if #k._kids > 0 then descendants(k, out_) end
			end
			return out_
		end
		local tagged = {} -- by tag: everything that has it, in the order it got it
		local function tag(i, t) local l = tagged[t] if not l then l = {} tagged[t] = l end insert(l, i) end
		local function untag(i, t) local l = tagged[t] local n = l and find(l, i) if n then table.remove(l, n) end end
		local function copy(i, map)
			local q = i._p
			local p = clone(q)
			local me = make(p)
			map[i] = me
			p._up, p._w, p._f, p._s, p._n, p._dead, p.Parent = false, false, false, 0, 0, false, nil
			if p._tags then p._tags = clone(p._tags) for t in p._tags do tag(me, t) end end
			if p._attr then p._attr = clone(p._attr) end
			local kids = table.create(#q._kids)
			for n, k in q._kids do
				local x = copy(k, map)
				local xp = x._p
				xp._up = p
				xp.Parent = me
				kids[n] = x
			end
			p._kids = kids
			return me
		end
		local function first(i, f) for _, k in i._kids do if f(k) then return k end end return nil end
		local function deep(i, f)
			local queue, n = clone(i._kids), 1
			while queue[n] do
				local k = queue[n]
				if f(k) then return k end
				for _, x in k._kids do insert(queue, x) end
				n += 1
			end
			return nil
		end

		METHODS.Instance = {
			IsA = function(s, c) return s._c.isa[c] == true end,
			GetChildren = function(s) return clone(s._kids) end,
			GetDescendants = function(s) return descendants(s, {}) end,
			FindFirstChild = function(s, n, far)
				if far then return deep(s, function(k) return k.Name == n end) end
				for _, k in s._kids do if k.Name == n then return k end end
				return nil
			end,
			FindFirstChildOfClass = function(s, c) for _, k in s._kids do if k.ClassName == c then return k end end return nil end,
			FindFirstChildWhichIsA = function(s, c, far)
				if far then return deep(s, function(k) return k._c.isa[c] end) end
				for _, k in s._kids do if k._c.isa[c] then return k end end
				return nil
			end,
			FindFirstDescendant = function(s, n) return deep(s, function(k) return k.Name == n end) end,
			FindFirstAncestor = function(s, n) local q = s._up while q do if q.Name == n then return q._me end q = q._up end return nil end,
			FindFirstAncestorOfClass = function(s, c) local q = s._up while q do if q.ClassName == c then return q._me end q = q._up end return nil end,
			FindFirstAncestorWhichIsA = function(s, c) local q = s._up while q do if q._c.isa[c] then return q._me end q = q._up end return nil end,
			IsDescendantOf = function(s, a) if a == nil then return s._up == false end local q = s._up while q do if q._me == a then return true end q = q._up end return false end,
			IsAncestorOf = function(s, d) local q = d._up while q do if q._me == s then return true end q = q._up end return false end,
			GetFullName = function(s) local n, q = s.Name, s._up while q and q._up ~= nil and q.ClassName ~= "DataModel" do n = q.Name .. "." .. n q = q._up end return n end,
			GetDebugId = function(s) return tostring(s._n) end,
			GetAttribute = function(s, k) local a = s._attr if a then return a[k] end return nil end,
			GetAttributes = function(s) return if s._attr then clone(s._attr) else {} end,
			GetTags = function(s) local o = {} if s._tags then for t in s._tags do insert(o, t) end end return o end,
			HasTag = function(s, t) local a = s._tags return a and a[t] == true or false end,
			RemoveTag = function(s, t) local p = s._p if p._tags and p._tags[t] then p._tags[t] = nil untag(s, t) end end,
			AddTag = function(s, t)
				local p = s._p
				if not p._tags then p._tags = {} end
				if not p._tags[t] then p._tags[t] = true tag(s, t) end
				signal("tags", t):Fire(s)
			end,
			WaitForChild = function(s, n, t)
				local stop = e.now + (t or 20)
				while true do
					for _, k in s._kids do if k.Name == n then return k end end
					if e.now > stop then if t then return nil end error("WaitForChild never found " .. n .. " in " .. s.Name) end
					e:wait(0.05)
				end
			end,
			GetPropertyChangedSignal = function(s, k) return signal(s, "changed:" .. k) end, GetAttributeChangedSignal = function(s, k) return signal(s, "attr:" .. k) end,
			SetAttribute = function(s, k, v)
				local p = s._p
				local a = p._attr
				if not a then a = {} p._attr = a end
				local old = a[k]
				local t = typeof_(v)
				if t == "table" or t == "function" or t == "thread" or t == "Instance" then error(`Failed to set attribute '{k}' - {t} can't be kept in one`, 2) end
				a[k] = v
				if old ~= v then
					if signals[s] then signal(s, "attr:" .. k):Fire() signal(s, "AttributeChanged"):Fire(k) end
				end
			end,
			-- as the real thing does it: every child goes too, on its own, and none of them can ever be put back
			Destroy = function(s)
				local all = descendants(s, {})
				insert(all, s)
				if signals[s] then signal(s, "Destroying"):Fire() end
				local p = s._p
				parent(p, nil)
				for _, d in all do
					local q = d._p
					q._dead = true
					if q._tags then for t in q._tags do untag(d, t) signal("untags", t):Fire(d) end end
				end
				for _, d in all do
					local q = d._p
					q._up = false
					q.Parent = nil
					q._kids = {}
					signals[d] = nil
				end
			end,
			ClearAllChildren = function(s) for _, c in clone(s._kids) do c:Destroy() end end,
			Clone = function(s)
				local map = {}
				local r = copy(s, map)
				for was, i in map do -- what pointed inside the old one points inside the new one
					if was.ClassName == "Model" then
						local x = rawget(was._p, "PrimaryPart")
						if x and map[x] then i._p.PrimaryPart = map[x] end
					end
				end
				return r
			end,
		}

		-- how things that the file format doesn't hold behave
		local function turned(at, v) return mk(at.Position, v.XVector, v.YVector, v.ZVector) end
		local function moveTo(i, cf) -- (without telling anybody who's listening, as the original doesn't)
			local p = i._p
			p.CFrame = cf
			if p._w and p._f then place(p) changed[i] = changed[i] or true end
		end
		GET.BasePart = {
			Position = function(i) return i.CFrame.Position end, Orientation = function(i) local x, y, z = i.CFrame:ToOrientation() return V3new(math.deg(x), math.deg(y), math.deg(z)) end,
			AssemblyLinearVelocity = function(i) return store(i).vel or ZERO end, AssemblyAngularVelocity = function(i) return store(i).ang or ZERO end, AssemblyMass = function(i) return i.Size.X * i.Size.Y * i.Size.Z * 0.7 end, HasSkinnedMesh = function(i) return deep(i, function(k) return k.ClassName == "Bone" end) ~= nil end,
			LocalTransparencyModifier = function(i) return store(i).ltm or 0 end,
		}
		SET.BasePart = {
			Position = function(i, v) local c = i.CFrame moveTo(i, mk(v, c.XVector, c.YVector, c.ZVector)) end, Orientation = function(i, v) moveTo(i, turned(i.CFrame, CF.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)))) end,
			AssemblyLinearVelocity = function(i, v) store(i).vel = v end, AssemblyAngularVelocity = function(i, v) store(i).ang = v end, CollisionGroup = function() end,
			LocalTransparencyModifier = function(i, v) local x = store(i) if x.ltm ~= v then x.ltm = v changed[i] = changed[i] or true end end,
		}
		METHODS.BasePart = {
			SetNetworkOwner = function() end, ApplyImpulse = function() end, ApplyAngularImpulse = function() end, ApplyImpulseAtPosition = function() end, GetMass = function() return 1 end, CanSetNetworkOwnership = function() return true end,
			GetPivot = function(s) return s.CFrame end, PivotTo = function(s, cf) s.CFrame = cf end,
		}
		METHODS.Model = {
			GetPivot = function(s)
				local a = s.PrimaryPart
				if a then return a.CFrame end
				local at = s.WorldPivot
				if at then return at end
				local p = s:FindFirstChildWhichIsA("BasePart", true)
				return p and p.CFrame or IDENTITY
			end,
			PivotTo = function(s, cf)
				local by = cf * s:GetPivot():Inverse()
				for _, d in descendants(s, {}) do if d._c.isa.BasePart then moveTo(d, by * d.CFrame) end end
				if not s.PrimaryPart then s._p.WorldPivot = cf end
			end,
			GetExtentsSize = function() return V3new(4, 4, 4) end,
		}
		local function world(i)
			local q = i._up
			local base = nil
			if q then
				local C = q._c
				if C.isa.Attachment then base = world(q._me) elseif C.part then base = q.CFrame end
			end
			local at = if base then base * i.CFrame else i.CFrame
			if i.ClassName == "Bone" then
				local tf = i.Transform
				if tf ~= IDENTITY then at = at * tf end
			end
			return at
		end
		local function onPart(i) local q = i._up return q and q._c.part and q or nil end
		GET.Attachment = { WorldCFrame = world, WorldPosition = function(i) return world(i).Position end, Position = function(i) return i.CFrame.Position end }
		SET.Attachment = {
			WorldPosition = function(i, v) local q = onPart(i) i._p.CFrame = CF.new(if q then q.CFrame:PointToObjectSpace(v) else v) end,
			WorldCFrame = function(i, v) local q = onPart(i) i._p.CFrame = if q then q.CFrame:Inverse() * v else v end, Position = function(i, v) local c = i.CFrame i._p.CFrame = mk(v, c.XVector, c.YVector, c.ZVector) end,
		}
		GET.Bone = { TransformedWorldCFrame = world }
		class.Bone.text = class.Bone.text or { "D", "Bone" }
		insert(class.Bone.text, "Transform:c0,0,0,1,0,0,0,1,0,0,0,1")
		SET.Bone = { Transform = function(i, v) i._p.Transform = v end }
		METHODS.WorldRoot = {
			Raycast = function(_, o, d, p) return e:cast(o, d, p) end, Spherecast = function(_, o, _, d, p) return e:cast(o, d, p) end, Blockcast = function(_, cf, _, d, p) return e:cast(cf.Position, d, p) end,
			BulkMoveTo = function(_, list, cfs) for k, p in list do p.CFrame = cfs[k] end end, GetServerTimeNow = function() return e.now + 1000 end,
			GetPartBoundsInBox = function(_, cf, size) local o = {} for _, p in parts do if p.CanQuery and vmag(p.CFrame.Position - cf.Position) < (vmag(size) + vmag(p.Size)) / 2 * 0.7 then insert(o, p._me) end end return o end,
			GetPartBoundsInRadius = function(_, at, r) local o = {} for _, p in parts do if p.CanQuery and vmag(p.CFrame.Position - at) < r + vmag(p.Size) / 2 then insert(o, p._me) end end return o end,
		}
		METHODS.Terrain = {}
		-- the real thing refuses materials it has no ground for, and stops the script
		local GROUND = {}
		for _, n in { "Air", "Asphalt", "Basalt", "Brick", "Cobblestone", "Concrete", "CrackedLava", "Glacier", "Grass", "Ground", "Ice", "LeafyGrass", "Limestone", "Mud", "Pavement", "Rock", "Salt", "Sand", "Sandstone", "Slate", "Snow", "WoodPlanks", "Water" } do GROUND[n] = true end
		local function soil(m) if not GROUND[m.Name] then error("Invalid terrain material: " .. m.Name) end end
		for _, n in { "FillBlock", "FillBall", "FillCylinder", "FillRegion", "FillWedge" } do METHODS.Terrain[n] = function(_, ...) local a = table.pack(...) soil(a[a.n]) end end
		METHODS.Terrain.Clear = function() end
		METHODS.Terrain.SetMaterialColor = function(_, m) soil(m) end
		METHODS.Terrain.WriteVoxels = function(_, _, _, mats)
			local last
			for _, a in mats do for _, b in a do for _, m in b do if m ~= last then last = m soil(m) end end end end
		end
		METHODS.Terrain.WriteVoxelChannels = function(_, region, res, ch)
			if res ~= 4 then error("Resolution has to be 4") end
			local size = region.Size / 4
			for name, all in ch do
				if name ~= "LiquidOccupancy" then error("not something the game writes: " .. name) end
				if #all ~= size.X then error(`{#all} columns for a box {size.X} wide`) end
				for _, layers in all do
					if #layers ~= size.Y then error(`{#layers} layers for a box {size.Y} high`) end
					for _, row in layers do
						if #row ~= size.Z then error(`{#row} cells for a box {size.Z} deep`) end
						for _, v in row do if v ~= v or v < 0 or v > 1 then error("occupancy of " .. tostring(v)) end end
					end
				end
			end
			e.wrote = (e.wrote or 0) + 1
		end
		local function within(name, top) return function(_, v) if type(v) ~= "number" or v ~= v or v < 0 or v > top then error(name .. " of " .. tostring(v)) end end end
		SET.Terrain = { Decoration = function() end, WaterTransparency = within("WaterTransparency", 1), WaterReflectance = within("WaterReflectance", 1), WaterWaveSize = within("WaterWaveSize", 1), WaterWaveSpeed = within("WaterWaveSpeed", 100), WaterColor = function() end }

		-- what arrives is a copy: neither end can reach into the other's tables
		local function send(v, name, d)
			local t = rawtype(v)
			if t == "table" then
				if getmt(v) ~= nil then return v end
				if d > 6 then error("too deep: " .. name) end
				local n, s, o = 0, 0, {}
				for k, x in v do
					if rawtype(k) == "number" then n += 1 else s += 1 end
					local tx = rawtype(x)
					o[k] = if tx == "table" or tx == "function" or tx == "thread" then send(x, name, d + 1) else x
				end
				if n > 0 and s > 0 then error("mixed table sent over " .. name) end
				if n > 0 and #v ~= n then error("list with gaps sent over " .. name) end
				return o
			elseif t == "function" or t == "thread" then
				error("can't send a " .. t .. " over " .. name)
			end
			return v
		end
		function e:check(a, name) for k = 1, a.n do a[k] = send(a[k], name, 0) end end
		local remote = {
			FireServer = function(s, ...) local a = table.pack(...) e:check(a, s.Name) insert(e.mail, { to = s, name = "OnServerEvent", a = table.pack(e.player, table.unpack(a, 1, a.n)), at = e.now + (options.wire or 0.03) }) end,
			FireClient = function(s, who, ...)
				local a = table.pack(...)
				e:check(a, s.Name)
				if e.mate and who == e.mate then
					if e.toMate then e.toMate(s.Name, table.unpack(a, 1, a.n)) end
					return
				end
				insert(e.mail, { to = s, name = "OnClientEvent", a = a, at = e.now + (options.wire or 0.03) })
			end,
			FireAllClients = function(s, ...) local a = table.pack(...) e:check(a, s.Name) insert(e.mail, { to = s, name = "OnClientEvent", a = a, at = e.now + (options.wire or 0.03) }) end,
		}
		e.mail = {}
		METHODS.RemoteEvent, METHODS.UnreliableRemoteEvent = remote, remote
		METHODS.BindableEvent = { Fire = function(s, ...) signal(s, "Event"):Fire(...) end }
		METHODS.AudioPlayer = {
			Play = function(s) local x = store(s) x.playing = true x.till = e.now + 1.2 end, Stop = function(s) store(s).playing = false end, GetWaveformAsync = function() return {} end, GetConnectedWires = function() return {} end,
		}
		GET.AudioPlayer = { IsPlaying = function(i) local x = store(i) if x.playing and not i.Looping and e.now > x.till then x.playing = false end return x.playing == true end, IsReady = function() return true end, TimeLength = function() return 2 end, TimePosition = function() return 0 end }
		SET.AudioPlayer = { TimePosition = function() end }
		METHODS.AudioTextToSpeech = { Play = function(s) insert(e.log, "SPEAK " .. s.Text) end, LoadAsync = function() return Enum.AssetFetchStatus.Success end, Stop = function() end, Unload = function() end }
		GET.AudioTextToSpeech = { IsLoaded = function() return true end, IsPlaying = function() return false end, TimeLength = function() return 4 end }
		METHODS.AudioEmitter = { SetDistanceAttenuation = function() end, SetAngleAttenuation = function() end }
		METHODS.AudioListener = METHODS.AudioEmitter
		GET.AudioAnalyzer = { RmsLevel = function() return 0.1 end, PeakLevel = function() return 0.2 end }
		METHODS.HapticEffect = { Play = function() end, Stop = function() end, SetWaveformKeys = function() end }
		e.motes = {}
		METHODS.ParticleEmitter = { Emit = function() end, Clear = function() end }

		-- a screen, roughly laid out: place, size, and how much everything inside is magnified by
		local view = options.view or V2.new(844, 390)
		e.view = view
		local function absolute(q)
			if not q or not q._c.isa.GuiObject then return 0, 0, view.X, view.Y, 1 end
			if rawget(q, "_rev") == e.rev then return q._ax, q._ay, q._aw, q._ah, q._ak end
			local px, py, pw, ph, k = absolute(q._up)
			local own = 1
			for _, c in q._kids do if c.ClassName == "UIScale" then own = c.Scale break end end
			local s, a, o = q.Size, q.AnchorPoint, q.Position
			local w, h = (s.X.Scale * pw + s.X.Offset * k) * own, (s.Y.Scale * ph + s.Y.Offset * k) * own
			local x, y = px + o.X.Scale * pw + o.X.Offset * k - a.X * w, py + o.Y.Scale * ph + o.Y.Offset * k - a.Y * h
			k *= own
			q._rev, q._ax, q._ay, q._aw, q._ah, q._ak = e.rev, x, y, w, h, k
			return x, y, w, h, k
		end
		GET.GuiBase2d = { AbsoluteSize = function(i) local _, _, w, h = absolute(i._p) return V2.new(w, h) end, AbsolutePosition = function(i) local x, y = absolute(i._p) return V2.new(x, y) end }
		GET.TextLabel = { TextBounds = function(i) return V2.new(#i.Text * 8, 16) end }
		GET.Camera = { ViewportSize = function() return view end }
		local function toView(c, p) local l = c.CFrame:PointToObjectSpace(p) local k = view.Y / 2 / math.tan(math.rad(c.FieldOfView) / 2) local z = max(-l.Z, 0.01) return V3new(view.X / 2 + l.X / z * k, view.Y / 2 - l.Y / z * k, -l.Z), l.Z < 0 end
		METHODS.Camera = { WorldToScreenPoint = toView, WorldToViewportPoint = toView }
		METHODS.Humanoid = {
			Move = function(s, d) store(s).move = d end, ChangeState = function(s, x) store(s).state = x end, SetStateEnabled = function() end, GetState = function(s) return store(s).state or Enum.HumanoidStateType.Running end, TakeDamage = function(s, n) s.Health -= n end,
			LoadAnimation = function() error("no animations here") end,
		}
		GET.Humanoid = { MoveDirection = function(i) return store(i).move or ZERO end, FloorMaterial = function(i) return store(i).floor or Enum.Material.Air end }
		METHODS.Player = { Kick = function(_, m) out("KICK", m) end, GetNetworkPing = function() return 0.05 end, LoadCharacter = function() end, IsFriendsWith = function() return false end }
		GET.Player = { Character = function(i) return store(i).character end, UserId = function(i) if i.Name == "Tester" then return 1 end local n = 7 for k = 1, #i.Name do n = n * 31 % 99991 + string.byte(i.Name, k) end return n end, DisplayName = function(i) return i.Name end }
		SET.Player = { Character = function(i, v) store(i).character = v if v then signal(i, "CharacterAdded"):Fire(v) end end }

		-- the place ------------------------------------------------------------------------------------------------------------------
		local real, plr, cam
		local function service(n)
			for _, k in real._kids do if k.ClassName == n then return k end end
			local ok, s = pcall(new, n)
			if not ok then error(`'{tostring(n)}' is not a valid Service name`, 3) end
			parent(s._p, real)
			return s
		end
		GET.Workspace = { CurrentCamera = function() return if e.cx == "client" then cam else nil end, Terrain = function() return e.terrain end, DistributedGameTime = function() return e.now end }
		GET.DataModel = { CreatorType = function() return Enum.CreatorType.User end, PlaceVersion = function() return 1 end, JobId = function() return options.job or "offline" end, PlaceId = function() return 1 end, GameId = function() return 1 end, CreatorId = function() return options.creator or 1 end, Workspace = function() return e.workspace end, PrivateServerId = function() return "" end }
		METHODS.DataModel = { GetService = function(_, n) return service(n) end, BindToClose = function(_, f) e.closing = f end, IsLoaded = function() return true end, FindService = function(_, n) return service(n) end }
		METHODS.Players = {
			GetPlayers = function() return if e.joined then { e.player, e.mate } else {} end,
			GetPlayerFromCharacter = function(_, c) return if c and store(plr).character == c then e.player elseif c and e.mate and store(e.mate).character == c then e.mate else nil end,
		}
		GET.Players = { LocalPlayer = function() return if e.cx == "client" then e.player else nil end, MaxPlayers = function() return 4 end }
		METHODS.RunService = {
			IsServer = function() return e.cx == "server" end, IsClient = function() return e.cx == "client" end, IsStudio = function() return false end, IsRunning = function() return true end,
			BindToRenderStep = function(_, n, p, f) e.bound[n] = { p = p, f = f } end, UnbindFromRenderStep = function(_, n) e.bound[n] = nil end,
		}
		local uis = { TouchEnabled = true, KeyboardEnabled = false, GamepadEnabled = false, MouseEnabled = false, GyroscopeEnabled = false, MouseBehavior = Enum.MouseBehavior.Default, MouseIconEnabled = true, PreferredInput = nil }
		for k, v in options.uis or {} do uis[k] = v end
		e.uis = uis
		GET.UserInputService, SET.UserInputService = {}, {}
		for k in uis do GET.UserInputService[k] = function() return uis[k] end SET.UserInputService[k] = function(_, v) uis[k] = v end end
		METHODS.UserInputService = { GetConnectedGamepads = function() return {} end, GetGamepadState = function() return {} end, IsKeyDown = function() return false end, GetLastInputType = function() return Enum.UserInputType.Touch end, GetStringForKeyCode = function(_, k) return tostring(k) end }
		GET.GuiService = { TopbarInset = function() return T.Rect.new(58, 0, 700, 46) end, ReducedMotionEnabled = function() return false end, MenuIsOpen = function() return false end }
		METHODS.GuiService = { GetGuiInset = function() return V2.new(0, 46), V2.zero end }
		METHODS.Stats = { GetTotalMemoryUsageMb = function() return 500 end }
		GET.Stats = { InstanceCount = function() return 1000 end }
		METHODS.ReplicatedFirst = { RemoveDefaultLoadingScreen = function() end }
		METHODS.StarterGui = { SetCore = function() end, SetCoreGuiEnabled = function() end }
		METHODS.ContentProvider = { PreloadAsync = function() e:wait(0.1) end }
		METHODS.HttpService = { GenerateGUID = function() return "0000-guid" end, JSONEncode = function(_, x) return Json.encode(x) end, JSONDecode = function(_, x) return Json.decode(x) end }
		METHODS.CollectionService = {
			GetTagged = function(_, t) local o = {} for _, d in tagged[t] or {} do if d._w then insert(o, d) end end return o end, GetInstanceAddedSignal = function(_, t) return signal("tags", t) end, GetInstanceRemovedSignal = function(_, t) return signal("untags", t) end,
			AddTag = function(_, i, t) i:AddTag(t) end, RemoveTag = function(_, i, t) i:RemoveTag(t) signal("untags", t):Fire(i) end, HasTag = function(_, i, t) return i:HasTag(t) end,
		}
		-- data: what was in the store before this server started; lag: how long it takes to answer; e.down: it isn't answering
		e.data = options.data or {}
		local function slow() if options.lag then e:wait(options.lag / 2) end if e.down then error("503: the store is down") end end
		METHODS.DataStoreService = {
			GetDataStore = function(_, n)
				e.data[n] = e.data[n] or {}
				local d = e.data[n]
				return { SetAsync = function(_, k, v) slow() d[k] = Json.encode(v) slow() end, GetAsync = function(_, k) slow() local v = d[k] and Json.decode(d[k]) or nil slow() return v end, UpdateAsync = function(_, k, f) slow() local v = f(d[k] and Json.decode(d[k]) or nil) if v ~= nil then d[k] = Json.encode(v) end slow() return v end, RemoveAsync = function(_, k) slow() d[k] = nil end }
			end,
		}
		METHODS.TweenService = { Create = function(_, i, _, g) return { Play = function() for k, v in g do i[k] = v end end, Cancel = function() end, Completed = signal(i, "tween") } end }

		real = new("DataModel")
		real._p.Name = "Game"
		e.game = real
		local all, code = { [0] = real }, {}
		local refs = {}
		for n, line in tree do
			local f = string.split(line, "\t")
			local i = new(f[3])
			local p = i._p
			p.Name = plain(f[4])
			for k = 5, #f do
				local s = f[k]
				local c = string.sub(s, 1, 1)
				if c == "#" then i:AddTag(string.sub(s, 2))
				elseif c == "@" then local a, v = string.match(s, "^@([^:]+):(.*)$") i:SetAttribute(a, dec(v))
				else
					local a, v = string.match(s, "^([^:]+):(.*)$")
					if string.sub(v, 1, 1) == "i" then insert(refs, { p, a, tonumber(string.sub(v, 2)) }) else p[a] = dec(v) end
				end
			end
			all[n] = i
			code[i] = n
			parent(p, all[tonumber(f[2])])
		end
		for _, r in refs do r[1][r[2]] = all[r[3]] end
		e.workspace = service("Workspace")
		e.workspace._p._w = true
		for _, k in e.workspace._kids do enter(k._p) end
		e.terrain = e.workspace:FindFirstChildOfClass("Terrain")
		if not e.terrain then e.terrain = new("Terrain") parent(e.terrain._p, e.workspace) end
		cam = new("Camera")
		cam.CFrame = CF.new(0, 10, 0)
		parent(cam._p, e.workspace)
		store(e.workspace).cam = cam
		e.camera = cam
		plr = new("Player")
		plr.Name = options.name or "Tester"
		e.player = plr
		local pg = new("PlayerGui")
		parent(pg._p, plr)
		e.joined = false

		-- time and threads --------------------------------------------------------------------------------------------------------------
		function e:wait(t)
			local co = coroutine.running()
			local from = self.now
			insert(self.threads, { at = self.now + max(t or 0, 0), co = co, cx = self.cx })
			coroutine.yield()
			return self.now - from
		end
		local function later(at, f, ...)
			local co = if rawtype(f) == "thread" then f else create(f)
			insert(e.threads, { at = at, co = co, cx = e.cx, a = if select("#", ...) > 0 then table.pack(...) else nil })
			return co
		end
		local task_ = {
			wait = function(t) return e:wait(t) end,
			spawn = function(f, ...) local co = if type(f) == "thread" then f else create(f) e:resume(co, ...) return co end,
			defer = function(f, ...) return later(e.now, f, ...) end,
			delay = function(t, f, ...) return later(e.now + t, f, ...) end,
			cancel = function(co) for i, t in e.threads do if t.co == co then table.remove(e.threads, i) break end end end, synchronize = function() end, desynchronize = function() end,
		}
		e.task = task_

		-- scripts ------------------------------------------------------------------------------------------------------------------------
		local EXCLUDE = Enum.RaycastFilterType.Exclude
		local function add(s, x) for _, i in if isInstance(x) then { x } else x do insert(s.FilterDescendantsInstances, i) end end
		local params = function() return { FilterType = EXCLUDE, FilterDescendantsInstances = {}, IgnoreWater = false, RespectCanCollide = false, CollisionGroup = "Default", AddToFilter = add } end
		local realOs, realDebug = os, debug
		local base: any = {
			game = real, workspace = e.workspace, task = task_, Enum = Enum, wait = task_.wait, spawn = task_.spawn, delay = task_.delay,
			RaycastParams = { new = params }, OverlapParams = { new = params }, tick = function() return e.now end, time = function() return e.now end, elapsedTime = function() return e.now end,
			os = { clock = function() return e.now end, time = function(t) return if t then realOs.time(t) else 1766000000 + floor(e.now) end, date = realOs.date, difftime = realOs.difftime },
			Random = { new = function(seed) local s = (seed or 7) % 2147483647 local function n() s = (s * 48271) % 2147483647 return s / 2147483647 end n() return { NextNumber = function(_, a, b) return (a or 0) + ((b or 1) - (a or 0)) * n() end, NextInteger = function(_, a, b) return a + floor(n() * (b - a + 1)) end, NextUnitVector = function() local x, y, z = n() - 0.5, n() - 0.5, n() - 0.5 return vector.normalize(V3new(x, y, z)) end, Clone = function() return nil end, Shuffle = function() end } end },
			FloatCurveKey = { new = function(t, v, i) return { Time = t, Value = v, Interpolation = i } end }, TweenInfo = { new = function(...) return { ... } end }, DateTime = { now = function() return { UnixTimestampMillis = 1766000000000 } end },
			Instance = { new = function(c, up) local i = new(c) if up then i.Parent = up end return i end, fromExisting = function(i) return i:Clone() end },
			print = function(...) local t = {} for _, x in { ... } do insert(t, tostring(x)) end if not options.quiet then out("[" .. e.cx .. "]", table.concat(t, " ")) end end, warn = function(...) out("WARN [" .. e.cx .. "]", ...) end,
			UserSettings = function() return { GetService = function() return { SavedQualityLevel = "Automatic", GetTutorialState = function() return false end } end } end, settings = function() return {} end, shared = {}, gcinfo = function() return 0 end, collectgarbage = function() return 0 end,
			debug = { profilebegin = function() end, profileend = function() end, setmemorycategory = function() end, resetmemorycategory = function() end, traceback = function(...) return realDebug.traceback(...) end, info = realDebug.info },
		}
		for k, v in T do if type(v) == "table" and base[k] == nil and k ~= "kind" and k ~= "vectorMeta" then base[k] = v end end
		e.base = base
		local cache = { server = {}, client = {} }
		local function run(i)
			local cx = e.cx
			local function require_(r)
				assert(isInstance(r) and r.ClassName == "ModuleScript", "require needs a ModuleScript, got " .. tostring(r))
				local c = cache[cx]
				if c[r] == nil then
					c[r] = "loading"
					local was = e.cx
					e.cx = cx
					local v = run(r)
					e.cx = was
					if v == nil then error("module " .. r.Name .. " returned nothing") end
					c[r] = { v }
				elseif c[r] == "loading" then
					error("modules require each other in a circle: " .. r.Name)
				end
				return c[r][1]
			end
			return chunk(code[i])(i, require_, typeof_)
		end
		e.run = run
		function e:require(r, cx) local was = self.cx self.cx = cx or self.cx local c = cache[self.cx] if c[r] == nil then c[r] = { run(r) } end self.cx = was return c[r][1] end
		function e:start(i, cx) local was = self.cx self.cx = cx self:resume(create(function() run(i) end)) self.cx = was end

		-- one frame ------------------------------------------------------------------------------------------------------------------------
		local function pump()
			local threads, due = e.threads, {}
			local till, keep = e.now + 1e-6, 0
			for i, t in threads do
				if t.at <= till then due[#due + 1] = t else keep += 1 threads[keep] = t end
			end
			for i = #threads, keep + 1, -1 do threads[i] = nil end
			for _, t in due do
				e.cx = t.cx
				local a = t.a
				if a then e:resume(t.co, table.unpack(a, 1, a.n)) else e:resume(t.co) end
			end
			local mail = e.mail
			e.mail = {}
			for _, m in mail do
				if m.at <= e.now then
					e.cx = if m.name == "OnServerEvent" then "server" else "client"
					signal(m.to, m.name):Fire(table.unpack(m.a, 1, m.a.n))
				else insert(e.mail, m) end
			end
		end
		-- a very plain stand-in for how a Humanoid carries its body
		local AIR, FALLEN = Enum.Material.Air, Enum.HumanoidStateType.Physics
		local TRUNK = { -0.8, -0.55, -0.3, -0.05, 0.2, 0.45, 0.7 }
		local function walkers(dt)
			local c = store(plr).character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local root = c and c:FindFirstChild("HumanoidRootPart")
			if not h or not root or not root._w then return end
			local x, y = store(h), store(root)
			local d = x.move or ZERO
			local v = V3new(d.X, 0, d.Z)
			if vmag(v) > 1 then v /= vmag(v) end
			v *= h.WalkSpeed
			local cf = root.CFrame
			local at = cf.Position
			local p = params()
			p.FilterDescendantsInstances = { c }
			p.RespectCanCollide = true
			local vy = y.vy or 0
			if root.Anchored then return end
			-- walls. What's solid of it is its trunk, that floats at its hips over whatever its feet are on: anything lower than
			-- that it walks up on to, and nothing gets past between one of these and the next (a porch floor's 0.3 thick)
			for _, up_ in TRUNK do
				local m = v * dt
				if vmag(m) > 1e-4 then
					local hit = e:cast(at + V3new(0, up_, 0), m + m / vmag(m) * (root.Size.X / 2), p)
					if hit and abs(hit.Normal.Y) < 0.5 then
						local n = V3new(hit.Normal.X, 0, hit.Normal.Z)
						n /= vmag(n)
						v -= n * min(0, vdot(v, n))
					end
				end
			end
			local size = root.Size
			if x.state == FALLEN then
				-- nothing holds it up now but whatever the game's doing to it; the ground still stops it
				local go_ = y.vel or ZERO
				at += go_ * dt
				if e.land and at.Y < e.land(at.X, at.Z) + size.Y / 2 then at = V3new(at.X, e.land(at.X, at.Z) + size.Y / 2, at.Z) end
				y.vy = go_.Y
				x.floor = AIR
				moveTo(root, turned(mk(at, ZERO, ZERO, ZERO), cf))
				return
			end
			at += v * dt
			local stand = h.HipHeight + size.Y / 2
			local under = e:cast(at, V3new(0, -stand - (if vy <= 0 then 1.2 else 0), 0), p)
			if under and vy <= 0.01 then
				local want = under.Position.Y + stand
				at = V3new(at.X, at.Y + (want - at.Y) * min(1, dt * 16), at.Z)
				vy = 0
				x.floor = under.Material
			else
				vy -= e.workspace.Gravity * dt
				at += V3new(0, vy * dt, 0)
				x.floor = AIR
			end
			y.vy = vy
			y.vel = v + V3new(0, vy, 0)
			moveTo(root, turned(mk(at, ZERO, ZERO, ZERO), cf))
		end
		local steps
		function e:frame(dt)
			steps = steps or service("RunService")
			self.now += dt
			pump()
			self.cx = "client"
			local list = {}
			for _, b in self.bound do insert(list, b) end
			table.sort(list, function(a, b) return a.p < b.p end)
			for _, b in list do go(b.f, dt) end
			signal(steps, "RenderStepped"):Fire(dt)
			signal(steps, "PreRender"):Fire(dt)
			signal(steps, "PreSimulation"):Fire(dt)
			walkers(dt)
			signal(steps, "Heartbeat"):Fire(dt)
			signal(steps, "PostSimulation"):Fire(dt)
			self.cx = "server"
		end
		function e:join()
			parent(plr._p, service("Players"))
			self.joined = true
			self.cx = "server"
			signal(service("Players"), "PlayerAdded"):Fire(self.player)
		end
		-- somebody else in the same place: a player the server knows about, whose device is whatever the test makes of it
		function e:join2(name)
			local p = new("Player")
			p.Name = name
			e.mate = p
			parent(p._p, service("Players"))
			self.cx = "server"
			signal(service("Players"), "PlayerAdded"):Fire(e.mate)
			return e.mate
		end
		function e:say2(to, ...) insert(e.mail, { to = to, name = "OnServerEvent", a = table.pack(e.mate, ...), at = e.now + (options.wire or 0.03) }) end
		-- what the first player's own side would send, for when only the server's running
		function e:say(to, ...) insert(e.mail, { to = to, name = "OnServerEvent", a = table.pack(e.player, ...), at = e.now + (options.wire or 0.03) }) end
		function e:leave()
			self.cx = "server"
			signal(service("Players"), "PlayerRemoving"):Fire(self.player)
			self.joined = false
			parent(plr._p, nil)
		end
		function e:leave2()
			self.cx = "server"
			signal(service("Players"), "PlayerRemoving"):Fire(e.mate)
			self.cx = "client"
			signal(service("Players"), "PlayerRemoving"):Fire(e.mate)
			self.cx = "server"
			e.mate = nil
		end
		-- pretend fingers and keys
		function e:fire(serviceName, event, ...) local was = self.cx self.cx = "client" signal(service(serviceName), event):Fire(...) self.cx = was end
		function e:key(c, down) local k = Enum.KeyCode[c] self:fire("UserInputService", if down then "InputBegan" else "InputEnded", { UserInputType = Enum.UserInputType.Keyboard, KeyCode = k, Position = ZERO, Delta = ZERO }, false) end
		function e:mouse(dx, dy) self:fire("UserInputService", "InputChanged", { UserInputType = Enum.UserInputType.MouseMovement, KeyCode = 0, Position = ZERO, Delta = V3new(dx, dy, 0) }, false) end
		function e:button(n, down) self:fire("UserInputService", if down then "InputBegan" else "InputEnded", { UserInputType = Enum.UserInputType["MouseButton" .. n], KeyCode = 0, Position = ZERO, Delta = ZERO }, false) end
		return e
	end

	return Engine
end
