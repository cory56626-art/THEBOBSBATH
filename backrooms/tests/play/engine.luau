-- A stand-in for the Roblox engine, so the real game can run on this machine without Roblox: the built place file,
-- its real scripts, one pretend player, simulated time. It checks logic and lets the preview draw what happens.
-- It is not Roblox: no true physics, no sound, no rendering. The cloud tests and the phone settle what this can't.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local V3, CF = roblox.Vector3, roblox.CFrame
local Engine = {}

-- (my copy only) this Lune hands out a new enum item every time one's asked for, so tables keyed by them don't work. On
-- Roblox it's one and the same thing each time
local items = {}
local function intern(x)
	local k = tostring(x)
	local v = items[k]
	if not v then items[k] = x v = x end
	return v
end
local RE = setmetatable({}, { __index = function(t, kind)
	local real = roblox.Enum[kind]
	local it = setmetatable({}, { __index = function(s, name)
		if name == "GetEnumItems" then
			return function() local out = {} for _, x in real:GetEnumItems() do table.insert(out, intern(x)) end return out end
		end
		local v = intern(real[name])
		rawset(s, name, v)
		return v
	end })
	rawset(t, kind, it)
	return it
end })

-- signals ---------------------------------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
function Signal.new(e) return setmetatable({ list = {}, e = e }, Signal) end
function Signal:Connect(f)
	local c = { f = f, Connected = true, cx = self.e.cx }
	c.Disconnect = function(s) s.Connected = false local i = table.find(self.list, s) if i then table.remove(self.list, i) end end
	table.insert(self.list, c)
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
	self:Once(function(...) self.e:resume(co, ...) end)
	return coroutine.yield()
end
function Signal:Fire(...)
	for _, c in table.clone(self.list) do
		if c.Connected then
			local was = self.e.cx
			self.e.cx = c.cx
			self.e:resume(coroutine.create(c.f), ...)
			self.e.cx = was
		end
	end
end

function Engine.open(placeFile: string, options: any)
	local e = { now = 0, cx = "server", threads = {}, faults = {}, signals = {}, extra = {}, dirty = {}, destroyed = {}, log = {}, options = options or {}, bound = {}, wires = 0, sounds = {} }
	local real = roblox.deserializePlace(fs.readFile(placeFile))
	for _, d in real:GetDescendants() do if d:IsA("MeshPart") then d.MeshId = d.MeshContent.Uri or "" d.TextureID = d.TextureContent.Uri or "" end end
	local proxy, raw = {}, setmetatable({}, { __mode = "k" })

	function e:fault(m)
		local s = tostring(m)
		self.faults[s] = (self.faults[s] or 0) + 1
		if self.faults[s] == 1 then print("FAULT [" .. self.cx .. "] " .. string.sub(s, 1, 900)) end
	end
	function e:resume(co, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then self:fault(tostring(err) .. "\n" .. debug.traceback(co)) end
	end
	local function signal(key, name)
		local t = e.signals[key]
		if not t then t = {} e.signals[key] = t end
		if not t[name] then t[name] = Signal.new(e) end
		return t[name]
	end
	e.signal = signal

	local wrap
	local function unwrap(x)
		if type(x) == "table" and raw[x] then return raw[x] end
		return x
	end
	local function store(i) local t = e.extra[i] if not t then t = {} e.extra[i] = t end return t end
	e.store = store

	-- spatial grid for raycasts ------------------------------------------------------------------------------
	local CELL = 12
	local grid, placed, big = {}, {}, {}
	local function cells(p, f)
		local cf, s = p.CFrame, p.Size
		local r, u, l = cf.XVector, cf.YVector, cf.ZVector
		local hx = (math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z) / 2
		local hz = (math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z) / 2
		local c = cf.Position
		local x0, x1, z0, z1 = math.floor((c.X - hx) / CELL), math.floor((c.X + hx) / CELL), math.floor((c.Z - hz) / CELL), math.floor((c.Z + hz) / CELL)
		if (x1 - x0 + 1) * (z1 - z0 + 1) > 160 then f(nil) return end
		for x = x0, x1 do for z = z0, z1 do f(x * 65536 + z) end end
	end
	local forget
	local function remove(p)
		if forget then forget(p) end
		local k = placed[p]
		if k then for _, key in k do if key == "big" then big[p] = nil else grid[key][p] = nil end end placed[p] = nil end
	end
	local function inWorld(p) local a = p.Parent while a do if a == e.workspace then return true end a = a.Parent end return false end
	local function place(p)
		remove(p)
		if not inWorld(p) then return end
		local k = {}
		cells(p, function(key)
			if not key then big[p] = true table.insert(k, "big") return end
			if not grid[key] then grid[key] = {} end
			grid[key][p] = true
			table.insert(k, key)
		end)
		placed[p] = k
	end
	local function isPart(i) return i:IsA("BasePart") and i.ClassName ~= "Terrain" end
	local function moved(i)
		if isPart(i) then place(i) e.dirty[i] = true end
		for _, d in i:GetDescendants() do if isPart(d) then place(d) end end
	end
	-- what a ray needs to know about a part, kept as plain numbers until something about the part changes
	local facts = {}
	local function known(p)
		local cf, s = p.CFrame, p.Size
		local f = { cf:GetComponents() }
		f[13], f[14], f[15] = s.X / 2, s.Y / 2, s.Z / 2
		f.query, f.collide = p.CanQuery, p.CanCollide
		local up, a = {}, p
		while a do table.insert(up, a) a = a.Parent end
		f.up = up
		facts[p] = f
		return f
	end
	forget = function(p) facts[p] = nil end
	local function boxHit(f, ox, oy, oz, dx, dy, dz)
		local px, py, pz = ox - f[1], oy - f[2], oz - f[3]
		local t0, t1, ax, sg = 0, 1, 0, 1
		for k = 1, 3 do
			local a0, a1, a2 = f[3 + k], f[6 + k], f[9 + k]
			local a, b, s = a0 * px + a1 * py + a2 * pz, a0 * dx + a1 * dy + a2 * dz, f[12 + k]
			if math.abs(b) < 1e-9 then
				if math.abs(a) > s then return nil end
			else
				local ta, tb = (-s - a) / b, (s - a) / b
				local g = -1
				if ta > tb then ta, tb, g = tb, ta, 1 end
				if ta > t0 then t0, ax, sg = ta, k, g end
				if tb < t1 then t1 = tb end
				if t0 > t1 then return nil end
			end
		end
		if ax == 0 then return nil end -- started inside: Roblox ignores it too
		return t0, ax, sg
	end
	-- the ground every two studs, for telling at a glance that a ray is well clear of it
	local heights = {}
	local function rough(x, z)
		local cx, cz = math.floor(x * 0.5), math.floor(z * 0.5)
		local key = cx * 65536 + cz
		local h = heights[key]
		if not h then h = e.land(cx * 2 + 1, cz * 2 + 1) heights[key] = h end
		return h
	end
	function e:cast(o, d, params)
		local best, bp, bn, bm = 1, nil, nil, nil
		local filter, include = nil, false
		local ox, oy, oz, dx, dy, dz = o.X, o.Y, o.Z, d.X, d.Y, d.Z
		local solid = params and params.RespectCanCollide
		if params then
			include = tostring(params.FilterType):find("Include") ~= nil
			if #params.FilterDescendantsInstances > 0 or include then
				filter = {}
				for _, i in params.FilterDescendantsInstances do filter[unwrap(i)] = true end
			end
		end
		local seen = {}
		local function consider(p)
			if seen[p] then return end
			seen[p] = true
			local f = facts[p] or known(p)
			if not f.query or solid and not f.collide then return end
			local t, ax, sg = boxHit(f, ox, oy, oz, dx, dy, dz)
			if not t or t >= best then return end
			if filter then
				local found = false
				for _, a in f.up do if filter[a] then found = true break end end
				if found ~= include then return end
			end
			best, bp, bn = t, p, V3.new(f[3 + ax] * sg, f[6 + ax] * sg, f[9 + ax] * sg)
		end
		for p in big do consider(p) end
		local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dz)) / (CELL * 0.5)))
		local last
		for i = 0, steps do
			local cx, cz = math.floor((ox + dx * i / steps) / CELL), math.floor((oz + dz * i / steps) / CELL)
			local key = cx * 65536 + cz
			if key ~= last then
				last = key
				for x = cx - 1, cx + 1 do for z = cz - 1, cz + 1 do
					local c = grid[x * 65536 + z]
					if c then for p in c do consider(p) end end
				end end
			end
			if bp and best < i / steps - 0.2 then break end
		end
		if e.land and not (filter and not (include and filter[e.terrain] or (not include and not filter[e.terrain]))) then
			-- march over the heightfield, asking for its exact height only near it
			local n = math.clamp(math.ceil(d.Magnitude / 1.5), 1, 400)
			if oy - e.land(ox, oz) > 0 then
				local t = nil
				if math.abs(dx) < 1e-6 and math.abs(dz) < 1e-6 then
					if dy < 0 then t = (oy - e.land(ox, oz)) / -dy end
				else
					for i = 1, n do
						local u = i / n
						if (i - 1) / n > best then break end
						local x, y, z = ox + dx * u, oy + dy * u, oz + dz * u
						if y - rough(x, z) < 5 then
							local g = y - e.land(x, z)
							if g <= 0 then
								local v = (i - 1) / n
								local prev = oy + dy * v - e.land(ox + dx * v, oz + dz * v)
								t = (i - 1 + prev / (prev - g)) / n
								break
							end
						end
					end
				end
				if t and t < best then
					local x, z = ox + dx * t, oz + dz * t
					best, bp = t, e.terrain
					bn = V3.new(e.land(x - 0.5, z) - e.land(x + 0.5, z), 1, e.land(x, z - 0.5) - e.land(x, z + 0.5)).Unit
					bm = e.landMaterial and e.landMaterial(x, z)
				end
			end
		end
		if not bp then return nil end
		return { Instance = wrap(bp), Position = o + d * best, Normal = bn, Distance = d.Magnitude * best, Material = intern(bm or (bp.ClassName ~= "Terrain" and bp.Material or RE.Material.Ground)) }
	end

	-- instances -------------------------------------------------------------------------------------------------
	local GET, SET, METHODS = {}, {}, {}
	e.GET, e.SET, e.METHODS = GET, SET, METHODS
	local EVENTS = {}
	for class, names in {
		Instance = "Changed ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged Destroying AttributeChanged", BasePart = "Touched TouchEnded", RemoteEvent = "OnServerEvent OnClientEvent", UnreliableRemoteEvent = "OnServerEvent OnClientEvent", BindableEvent = "Event",
		RunService = "Heartbeat RenderStepped PreRender PreSimulation PostSimulation PreAnimation Stepped", UserInputService = "InputBegan InputChanged InputEnded TouchStarted TouchMoved TouchEnded WindowFocusReleased WindowFocused LastInputTypeChanged GamepadConnected GamepadDisconnected JumpRequest TextBoxFocused TextBoxFocusReleased TouchTap",
		Players = "PlayerAdded PlayerRemoving", ProximityPrompt = "Triggered PromptShown PromptHidden PromptButtonHoldBegan PromptButtonHoldEnded", TextChatCommand = "Triggered", TextChatService = "MessageReceived", ScriptContext = "Error", Humanoid = "Died StateChanged HealthChanged Running FreeFalling Landed Jumping", GuiButton = "Activated MouseButton1Click MouseButton1Down MouseButton1Up", GuiObject = "InputBegan InputEnded InputChanged MouseEnter MouseLeave", AudioPlayer = "Ended Looped", HapticEffect = "Ended", AudioTextToSpeech = "Ended Looped",
		Player = "CharacterAdded CharacterRemoving Chatted Idled", TextBox = "FocusLost Focused", GuiService = "MenuOpened MenuClosed",
	} do EVENTS[class] = {} for n in string.gmatch(names, "%S+") do EVENTS[class][n] = true end end
	local up = {}
	local function ancestry(i)
		local c = i.ClassName
		if not up[c] then
			local list = {}
			for class in EVENTS do if i:IsA(class) then list[class] = true end end
			for class in GET do if i:IsA(class) then list[class] = true end end
			for class in SET do if i:IsA(class) then list[class] = true end end
			for class in METHODS do if i:IsA(class) then list[class] = true end end
			-- the most particular first
			local order = {}
			for class in list do table.insert(order, class) end
			local rank = function(x) return if x == c then 0 elseif x == "Instance" then 9 elseif x == "BasePart" or x == "GuiObject" then 5 elseif x == "WorldRoot" or x == "GuiBase2d" then 6 else 3 end
			table.sort(order, function(a, b) local p, q = rank(a), rank(b) if p ~= q then return p < q end return a < b end)
			up[c] = order
		end
		return up[c]
	end
	local function find(table_, i, k)
		for _, class in ancestry(i) do
			local t = table_[class]
			if t and t[k] ~= nil then return t[k] end
		end
		return nil
	end
	-- what the game asks of the engine, so it can be asked of the real one: usage.set["Part.Size"] = { Vector3 = value }
	local usage = e.options.usage
	local function used(kind, i, k, v)
		local key = i.ClassName .. "." .. tostring(k)
		local t = usage[kind][key]
		if not t then t = {} usage[kind][key] = t end
		local ty = typeof(v)
		if type(v) == "table" and raw[v] then ty = "Instance:" .. raw[v].ClassName end
		if kind == "call" then ty = "args" end
		if t[ty] == nil then t[ty] = if v == nil then "nil" else v end
	end
	local meta = {}
	local plain
	meta.__index = if usage then function(self, k)
		local v = plain(self, k)
		if type(v) == "function" then
			return function(s, ...)
				if raw[s] then used("call", raw[s], k, table.pack(...)) end
				return v(s, ...)
			end
		elseif getmetatable(v) ~= Signal then
			used("get", raw[self], k, nil)
		else
			used("event", raw[self], k, nil)
		end
		return v
	end else nil
	local known_ = {} -- (my copy) by class: what each name turns out to be, so it's only looked for once
	local classes, names = {}, {}
	plain = function(self, k)
		local i = raw[self]
		local c = classes[self]
		if not c then c = i.ClassName classes[self] = c end
		if k == "ClassName" then return c end
		local t = known_[c]
		if not t then t = {} known_[c] = t end
		local w = t[k]
		if w == nil then
			local g = find(GET, i, k)
			if g then w = { 1, g } elseif find(EVENTS, i, k) then w = { 2 } else
				local m = find(METHODS, i, k)
				w = if m then { 3, m } else { 4 }
			end
			t[k] = w
		end
		if w[1] == 1 then return w[2](i, self) elseif w[1] == 2 then return signal(i, k) elseif w[1] == 3 then return w[2] end
		if w[3] then return w[3] end
		local ok, v = pcall(function() return i[k] end)
		if not ok then
			local x = e.extra[i]
			if x and x[k] ~= nil then return x[k] end
			if k == "Asset" and string.find(tostring(v), "missing default value") then return "" end
			error(`{i.ClassName} "{i.Name}": {string.match(tostring(v), "[^\n]+")} ({k})`, 2)
		end
		if type(v) == "function" then
			local f = if k == "GetAttribute" then function(o, n) return (v(raw[o], n)) end else function(o, ...)
				local a = table.pack(...)
				for n = 1, a.n do a[n] = unwrap(a[n]) end
				local r = table.pack(v(raw[o], table.unpack(a, 1, a.n)))
				for n = 1, r.n do r[n] = wrap(r[n]) end
				return table.unpack(r, 1, r.n)
			end
			w[3] = f
			return f
		end
		return wrap(v)
	end
	meta.__index = meta.__index or plain
	meta.__newindex = function(self, k, v)
		local i = raw[self]
		if usage then used("set", i, k, v) end
		local s = find(SET, i, k)
		if s then s(i, unwrap(v), v) return end
		-- (Lune can't say which font something has)
		if k == "FontFace" then store(i).font = unwrap(v).Family:match("([^/]+)$") end
		if k == "Parent" then
			local old = i.Parent
			if e.destroyed[i] and v then error(`The Parent property of {i.Name} is locked, current parent: NULL, new parent {v}`, 2) end
			i.Parent = unwrap(v)
			if isPart(i) or #i:GetChildren() > 0 then moved(i) end
			if old and old ~= i.Parent and e.signals[old] and e.signals[old].ChildRemoved then e.signals[old].ChildRemoved:Fire(self) end
			if v and e.signals[unwrap(v)] and e.signals[unwrap(v)].ChildAdded then e.signals[unwrap(v)].ChildAdded:Fire(self) end
			return
		end
		local ok, err = pcall(function() i[k] = unwrap(v) end)
		if not ok then error(`{i.ClassName} "{i.Name}".{k} = {tostring(v)}: {string.match(tostring(err), "[^\n]+")}`, 2) end
		if (k == "CFrame" or k == "Size") and i:IsA("BasePart") then place(i) e.dirty[i] = true elseif k == "CanQuery" or k == "CanCollide" then forget(i) end
		if e.signals[i] and e.signals[i]["changed:" .. k] then e.signals[i]["changed:" .. k]:Fire() end
	end
	meta.__tostring = function(self) return tostring(raw[self]) end
	meta.__eq = function(a, b) return raw[a] == raw[b] end
	function wrap(x)
		if typeof(x) == "Instance" then
			local p = proxy[x]
			if not p then p = setmetatable({}, meta) proxy[x] = p raw[p] = x end
			return p
		elseif type(x) == "table" and not raw[x] then
			for k, v in x do if typeof(v) == "Instance" then x[k] = wrap(v) end end
		elseif typeof(x) == "EnumItem" then
			return intern(x)
		end
		return x
	end
	e.wrap, e.unwrap = wrap, unwrap
	-- a module of the client, with everything in it done as the client would: a test that calls it straight is neither side
	e.as = function(m) return setmetatable({}, { __newindex = m, __index = function(_, k)
		local v = m[k]
		if type(v) ~= "function" then return v end
		return function(...) local cx = e.cx e.cx = "client" local r = table.pack(v(...)) e.cx = cx return table.unpack(r, 1, r.n) end
	end }) end

	-- how things that the file format doesn't hold behave
	GET.BasePart = {
		Position = function(i) return i.CFrame.Position end, Orientation = function(i) local x, y, z = i.CFrame:ToOrientation() return V3.new(math.deg(x), math.deg(y), math.deg(z)) end,
		AssemblyLinearVelocity = function(i) return store(i).vel or V3.zero end, AssemblyAngularVelocity = function(i) return store(i).ang or V3.zero end, AssemblyMass = function(i) return i.Size.X * i.Size.Y * i.Size.Z * 0.7 end, HasSkinnedMesh = function(i) return i:FindFirstChildWhichIsA("Bone", true) ~= nil end, LocalTransparencyModifier = function(i) return store(i).ltm or 0 end, CollisionGroup = function(i) return store(i).group or "Default" end,
	}
	SET.BasePart = {
		Position = function(i, v) i.CFrame = CF.new(v) * i.CFrame.Rotation place(i) e.dirty[i] = true end, Orientation = function(i, v) i.CFrame = CF.new(i.CFrame.Position) * CF.fromOrientation(math.rad(v.X), math.rad(v.Y), math.rad(v.Z)) place(i) e.dirty[i] = true end,
		AssemblyLinearVelocity = function(i, v) store(i).vel = v end, AssemblyAngularVelocity = function(i, v) store(i).ang = v end, CollisionGroup = function(i, v) store(i).group = v end, LocalTransparencyModifier = function(i, v) store(i).ltm = v end,
	}
	METHODS.BasePart = {
		SetNetworkOwner = function() end, ApplyImpulse = function() end, ApplyAngularImpulse = function() end, ApplyImpulseAtPosition = function() end, GetMass = function() return 1 end, CanSetNetworkOwnership = function() return true end,
		GetPivot = function(s) return raw[s].CFrame * raw[s].PivotOffset end, PivotTo = function(s, cf) s.CFrame = cf * raw[s].PivotOffset:Inverse() end,
	}
	METHODS.Model = {
		GetPivot = function(s)
			local i = raw[s]
			if i.PrimaryPart then return i.PrimaryPart.CFrame end
			local ok, at = pcall(function() return i.WorldPivot end) -- (which can't be read until it's been set)
			if ok and at then return at end
			local p = i:FindFirstChildWhichIsA("BasePart", true)
			return p and p.CFrame or CF.new()
		end,
		PivotTo = function(s, cf)
			local at = s:GetPivot():Inverse()
			for _, d in raw[s]:GetDescendants() do if d:IsA("BasePart") then d.CFrame = cf * at * d.CFrame place(d) e.dirty[d] = true end end
			if not raw[s].PrimaryPart then raw[s].WorldPivot = cf end
		end,
		GetExtentsSize = function() return V3.new(4, 4, 4) end,
	}
	local function world(i) local p = i.Parent local base = if p and p:IsA("Attachment") then world(p) elseif p and p:IsA("BasePart") then p.CFrame else CF.new() return base * i.CFrame * (if i.ClassName == "Bone" then i.Transform else CF.new()) end
	GET.Attachment = { WorldCFrame = world, WorldPosition = function(i) return world(i).Position end, Position = function(i) return i.CFrame.Position end }
	SET.Attachment = {
		WorldPosition = function(i, v) local p = i.Parent i.CFrame = CF.new(if p and p:IsA("BasePart") and p.ClassName ~= "Terrain" then p.CFrame:PointToObjectSpace(v) else v) end,
		WorldCFrame = function(i, v) local p = i.Parent i.CFrame = if p and p:IsA("BasePart") and p.ClassName ~= "Terrain" then p.CFrame:Inverse() * v else v end, Position = function(i, v) i.CFrame = CF.new(v) * i.CFrame.Rotation end,
	}
	GET.Bone = { TransformedWorldCFrame = world, Transform = function(i) return store(i).tf or CF.new() end }
	SET.Bone = { Transform = function(i, v) store(i).tf = v end }
	world = function(i)
		local p = i.Parent
		local base = if p and p:IsA("Attachment") then world(p) elseif p and p:IsA("BasePart") and p.ClassName ~= "Terrain" then p.CFrame else CF.new()
		return base * i.CFrame * (if i.ClassName == "Bone" then store(i).tf or CF.new() else CF.new())
	end
	GET.Attachment.WorldCFrame = world
	METHODS.Instance = {
		WaitForChild = function(s, n, t)
			local i = raw[s]
			local f = i:FindFirstChild(n)
			local stop = e.now + (t or 20)
			while not f do
				if e.now > stop then if t then return nil end error("WaitForChild never found " .. n .. " in " .. i.Name) end
				e:wait(0.05)
				f = i:FindFirstChild(n)
			end
			return wrap(f)
		end,
		GetPropertyChangedSignal = function(s, k) return signal(raw[s], "changed:" .. k) end, GetAttributeChangedSignal = function(s, k) return signal(raw[s], "attr:" .. k) end,
		SetAttribute = function(s, k, v)
			local i = raw[s]
			local old = i:GetAttribute(k)
			i:SetAttribute(k, v)
			if old ~= v then signal(i, "attr:" .. k):Fire() signal(i, "AttributeChanged"):Fire(k) end
		end,
		-- as the real thing does it: every child goes too, on its own, and none of them can ever be put back
		Destroy = function(s)
			local i = raw[s]
			local all = i:GetDescendants()
			table.insert(all, i)
			e.dirty[i] = true
			signal(i, "Destroying"):Fire()
			for _, d in all do
				if isPart(d) then remove(d) end
				e.destroyed[d] = true
				for _, t in d:GetTags() do signal("untags", t):Fire(wrap(d)) end
			end
			for _, d in all do d.Parent = nil end
		end,
		ClearAllChildren = function(s) for _, c in s:GetChildren() do c:Destroy() end end,
		Clone = function(s) return wrap(raw[s]:Clone()) end, AddTag = function(s, t) raw[s]:AddTag(t) signal("tags", t):Fire(s) end, FindFirstChild = function(s, n, deep) return wrap(raw[s]:FindFirstChild(n, deep)) end,
		GetFullName = function(s) return raw[s]:GetFullName() end,
	}
	METHODS.WorldRoot = {
		Raycast = function(_, o, d, p) return e:cast(o, d, p) end, Spherecast = function(_, o, _, d, p) return e:cast(o, d, p) end, Blockcast = function(_, cf, _, d, p) return e:cast(cf.Position, d, p) end,
		BulkMoveTo = function(_, parts, cfs) for k, p in parts do p.CFrame = cfs[k] end end, GetServerTimeNow = function() return e.now + 1000 end,
		GetPartBoundsInBox = function(_, cf, size) local out = {} for p in placed do if p.CanQuery and (p.CFrame.Position - cf.Position).Magnitude < (size.Magnitude + p.Size.Magnitude) / 2 * 0.7 then table.insert(out, wrap(p)) end end return out end,
		GetPartBoundsInRadius = function(_, at, r) local out = {} for p in placed do if p.CanQuery and (p.CFrame.Position - at).Magnitude < r + p.Size.Magnitude / 2 then table.insert(out, wrap(p)) end end return out end,
	}
	METHODS.Terrain = setmetatable({}, { __index = nil })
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
	-- only what the sea writes: how much of each cell is water. The tables have to be the shape of the box they fill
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
	local remote = {
		FireServer = function(s, ...) local a = table.pack(...) e:check(a, raw[s].Name) table.insert(e.mail, { to = raw[s], name = "OnServerEvent", a = table.pack(e.player, table.unpack(a, 1, a.n)), at = e.now + (e.options.wire or 0.03) }) end,
		FireClient = function(s, who, ...)
			local a = table.pack(...)
			e:check(a, raw[s].Name)
			if e.mate and who == e.mate then
				if e.toMate then e.toMate(raw[s].Name, table.unpack(a, 1, a.n)) end -- the second player has no screen: whoever's testing reads their post
				return
			end
			table.insert(e.mail, { to = raw[s], name = "OnClientEvent", a = a, at = e.now + (e.options.wire or 0.03) })
		end,
		FireAllClients = function(s, ...) local a = table.pack(...) e:check(a, raw[s].Name) table.insert(e.mail, { to = raw[s], name = "OnClientEvent", a = a, at = e.now + (e.options.wire or 0.03) }) end,
	}
	e.mail = {}
	function e:check(a, name)
		local function ok(v, d)
			local t = typeof(v)
			if t == "function" or t == "thread" then error("can't send a " .. t .. " over " .. name) end
			if t == "table" and not raw[v] then
				if d > 6 then error("too deep: " .. name) end
				local n, s = 0, 0
				for k in v do if type(k) == "number" then n += 1 else s += 1 end end
				if n > 0 and s > 0 then error("mixed table sent over " .. name) end
				if n > 0 and #v ~= n then error("list with gaps sent over " .. name) end
				for _, x in v do ok(x, d + 1) end
			end
		end
		-- what arrives is a copy: neither end can reach into the other's tables
		local function copy(v)
			if typeof(v) ~= "table" or raw[v] then return v end
			local out = {}
			for k, x in v do out[k] = copy(x) end
			return out
		end
		for k = 1, a.n do
			ok(a[k], 0)
			a[k] = copy(a[k])
		end
	end
	METHODS.RemoteEvent, METHODS.UnreliableRemoteEvent = remote, remote
	METHODS.BindableEvent = { Fire = function(s, ...) signal(raw[s], "Event"):Fire(...) end }
	METHODS.AudioPlayer = {
		Play = function(s) local x = store(raw[s]) x.playing = true x.till = e.now + 1.2 end, Stop = function(s) store(raw[s]).playing = false end, GetWaveformAsync = function() return {} end, GetConnectedWires = function() return {} end,
	}
	GET.AudioPlayer = { IsPlaying = function(i) local x = store(i) if x.playing and not i.Looping and e.now > x.till then x.playing = false end return x.playing == true end, IsReady = function() return true end, TimeLength = function() return 2 end, TimePosition = function() return 0 end }
	SET.AudioPlayer = { TimePosition = function() end }
	METHODS.TextBox = {
		ReleaseFocus = function(s, submitted)
			if e.focused == s then
				e.focused = nil
				signal(raw[s], "FocusLost"):Fire(submitted == true)
			end
		end,
		CaptureFocus = function(s)
			if e.focused then e.focused:ReleaseFocus() end
			e.focused = s
			signal(raw[s], "Focused"):Fire()
		end,
	}	METHODS.AudioTextToSpeech = { Play = function(s) table.insert(e.log, "SPEAK " .. raw[s].Text) end, LoadAsync = function() return RE.AssetFetchStatus.Success end, Stop = function() end, Unload = function() end }
	GET.AudioTextToSpeech = { IsLoaded = function() return true end, IsPlaying = function() return false end, TimeLength = function() return 4 end }
	METHODS.AudioEmitter = { SetDistanceAttenuation = function() end, SetAngleAttenuation = function() end }
	METHODS.AudioListener = METHODS.AudioEmitter
	GET.AudioAnalyzer = { RmsLevel = function() return 0.1 end, PeakLevel = function() return 0.2 end }
	METHODS.HapticEffect = { Play = function() end, Stop = function() end, SetWaveformKeys = function() end }
	-- what's been thrown off anything lately, for the pictures (Snapshot works out where it's all got to)
	e.motes = {}
	METHODS.ParticleEmitter = {
		Emit = function(s, n)
			if not e.options.motes then return end
			local i = raw[s]
			local p = i.Parent
			if not p then return end
			local at = if p:IsA("Attachment") then world(p) else p.CFrame
			local look = { Texture = i.Texture, Size = i.Size, Transparency = i.Transparency, Lifetime = i.Lifetime, Speed = i.Speed, Drag = i.Drag, SpreadAngle = i.SpreadAngle, Acceleration = i.Acceleration, Color = i.Color, Squash = i.Squash, Orientation = i.Orientation, LightEmission = i.LightEmission, LightInfluence = i.LightInfluence, Brightness = i.Brightness, EmissionDirection = i.EmissionDirection, Rotation = i.Rotation }
			table.insert(e.motes, { at = at, size = if p:IsA("BasePart") then p.Size else nil, n = n or 16, born = e.now, look = look, seed = #e.motes })
			if #e.motes > 1500 then
				local keep = {}
				for _, m in e.motes do if e.now - m.born < 8 then table.insert(keep, m) end end
				e.motes = keep
			end
		end,
		Clear = function() end,
	}
	-- a screen, roughly laid out
	local vw, vh = string.match(require("@lune/process").env.VIEW or "844x390", "(%d+)x(%d+)")
	local view = roblox.Vector2.new(tonumber(vw), tonumber(vh))
	e.view = view
	local function absolute(i)
		-- place, size, and how much everything inside is magnified by
		if not i or not i:IsA("GuiObject") then return roblox.Vector2.zero, view, 1 end
		local pp, ps, k = absolute(i.Parent)
		local mag = i:FindFirstChildOfClass("UIScale")
		local own = if mag then mag.Scale else 1
		local s = roblox.Vector2.new(i.Size.X.Scale * ps.X + i.Size.X.Offset * k, i.Size.Y.Scale * ps.Y + i.Size.Y.Offset * k) * own
		local a = i.AnchorPoint
		return roblox.Vector2.new(pp.X + i.Position.X.Scale * ps.X + i.Position.X.Offset * k - a.X * s.X, pp.Y + i.Position.Y.Scale * ps.Y + i.Position.Y.Offset * k - a.Y * s.Y), s, k * own
	end
	GET.GuiBase2d = { AbsoluteSize = function(i) local _, s = absolute(i) return s end, AbsolutePosition = function(i) return (absolute(i)) end }
	GET.TextLabel = { TextBounds = function(i) return roblox.Vector2.new(#i.Text * 8, 16) end }
	GET.Camera = { ViewportSize = function() return e.view or view end }
	METHODS.Camera = {
		WorldToScreenPoint = function(s, p) return METHODS.Camera.WorldToViewportPoint(s, p) end,
		WorldToViewportPoint = function(s, p) local c = raw[s] local l = c.CFrame:PointToObjectSpace(p) local k = view.Y / 2 / math.tan(math.rad(c.FieldOfView) / 2) local z = math.max(-l.Z, 0.01) return V3.new(view.X / 2 + l.X / z * k, view.Y / 2 - l.Y / z * k, -l.Z), l.Z < 0 end,
	}
	METHODS.Humanoid = {
		Move = function(s, d) store(raw[s]).move = d end, ChangeState = function(s, x) store(raw[s]).state = x end, SetStateEnabled = function() end, GetState = function(s) return store(raw[s]).state or RE.HumanoidStateType.Running end, TakeDamage = function(s, n) s.Health -= n end,
		LoadAnimation = function() error("no animations here") end,
	}
	GET.Humanoid = { MoveDirection = function(i) return store(i).move or V3.zero end, FloorMaterial = function(i) return store(i).floor or RE.Material.Air end }
	METHODS.Player = { Kick = function(_, m) print("KICK", m) end, GetNetworkPing = function() return 0.05 end, LoadCharacter = function() end, IsFriendsWith = function() return false end }
	GET.Player = { DisplayName = function(i) return i.Name end, Character = function(i) return wrap(store(i).character) end, UserId = function(i) if i.Name == "Tester" then return 1 end local n = 7 for k = 1, #i.Name do n = n * 31 % 99991 + string.byte(i.Name, k) end return n end, DisplayName = function(i) return i.Name end }
	SET.Player = { Character = function(i, v, w) store(i).character = v if v then signal(i, "CharacterAdded"):Fire(w) end end }

	-- services -------------------------------------------------------------------------------------------------
	local game_ = wrap(real)
	e.game = game_
	local function service(n) return real:GetService(n) end
	e.workspace = service("Workspace")
	e.terrain = e.workspace:FindFirstChildOfClass("Terrain")
	if not e.terrain then e.terrain = roblox.Instance.new("Terrain") e.terrain.Parent = e.workspace end
	local cam = roblox.Instance.new("Camera")
	cam.Name = "Camera"
	cam.Parent = e.workspace
	cam.CFrame = CF.new(0, 10, 0)
	store(e.workspace).cam = cam
	GET.Workspace = { CurrentCamera = function() return if e.cx == "client" then wrap(cam) else nil end, Terrain = function() return wrap(e.terrain) end, DistributedGameTime = function() return e.now end }
	e.camera = cam
	local plr = roblox.Instance.new("Player")
	plr.Name = e.options.name or "Tester"
	e.player = wrap(plr)
	local pg = roblox.Instance.new("PlayerGui")
	pg.Parent = plr
	e.joined = false
	GET.DataModel = { CreatorType = function() return roblox.Enum.CreatorType.User end, PlaceVersion = function() return 1 end, JobId = function() return e.options.job or "offline" end, PlaceId = function() return 1 end, GameId = function() return 1 end, CreatorId = function() return e.options.creator or 1 end, Workspace = function() return wrap(e.workspace) end, PrivateServerId = function() return "" end }
	METHODS.DataModel = { GetService = function(_, n) return wrap(service(n)) end, BindToClose = function(_, f) e.closing = f end, IsLoaded = function() return true end, FindService = function(_, n) return wrap(service(n)) end }
	METHODS.Players = {
		GetPlayers = function() return if e.joined then { e.player, e.mate } else {} end,
		GetPlayerByUserId = function(_, id) for _, p in { e.player, e.mate } do if p.UserId == id then return p end end return nil end,
		GetUserIdFromNameAsync = function(_, name) for _, p in { e.player, e.mate } do if string.lower(p.Name) == string.lower(name) then return p.UserId end end error("there's no one called " .. name) end,
		GetPlayerFromCharacter = function(_, c) return if c and store(plr).character == raw[c] then e.player elseif c and e.mate and store(raw[e.mate]).character == raw[c] then e.mate else nil end,
	}
	GET.Players = { LocalPlayer = function() return if e.cx == "client" then e.player else nil end, MaxPlayers = function() return 4 end }
	METHODS.RunService = {
		IsServer = function() return e.cx == "server" end, IsClient = function() return e.cx == "client" end, IsStudio = function() return false end, IsRunning = function() return true end,
		BindToRenderStep = function(_, n, p, f) e.bound[n] = { p = p, f = f } end, UnbindFromRenderStep = function(_, n) e.bound[n] = nil end,
	}
	local uis = { TouchEnabled = true, KeyboardEnabled = false, GamepadEnabled = false, MouseEnabled = false, GyroscopeEnabled = false, MouseBehavior = RE.MouseBehavior.Default, MouseIconEnabled = true, PreferredInput = nil }
	for k, v in e.options.uis or {} do uis[k] = v end
	GET.UserInputService, SET.UserInputService = {}, {}
	for k in uis do GET.UserInputService[k] = function() return uis[k] end SET.UserInputService[k] = function(_, v) uis[k] = v end end
	METHODS.UserInputService = { GetConnectedGamepads = function() return {} end, GetGamepadState = function() return {} end, IsKeyDown = function() return false end, GetLastInputType = function() return RE.UserInputType.Touch end, GetStringForKeyCode = function(_, k) return tostring(k) end }
	GET.GuiService = { TopbarInset = function() return roblox.Rect.new(58, 0, 700, 46) end, ReducedMotionEnabled = function() return false end, MenuIsOpen = function() return false end }
	METHODS.GuiService = { GetGuiInset = function() return roblox.Vector2.new(0, 46), roblox.Vector2.zero end }
	METHODS.Stats = { GetTotalMemoryUsageMb = function() return 500 end }
	GET.Stats = { InstanceCount = function() return 1000 end }
	METHODS.ReplicatedFirst = { RemoveDefaultLoadingScreen = function() end }
	METHODS.StarterGui = { SetCore = function() end, SetCoreGuiEnabled = function() end }
	METHODS.ContentProvider = { PreloadAsync = function() e:wait(0.1) end }
	METHODS.HttpService = { GenerateGUID = function() return "0000-guid" end, JSONEncode = function(_, x) return serde.encode("json", x) end, JSONDecode = function(_, x) return serde.decode("json", x) end }
	METHODS.CollectionService = { GetTagged = function(_, t) local out = {} for _, d in e.workspace:GetDescendants() do if d:HasTag(t) then table.insert(out, wrap(d)) end end return out end, GetInstanceAddedSignal = function(_, t) return signal("tags", t) end, GetInstanceRemovedSignal = function(_, t) return signal("untags", t) end, AddTag = function(_, i, t) i:AddTag(t) end, RemoveTag = function(_, i, t) raw[i]:RemoveTag(t) signal("untags", t):Fire(i) end, HasTag = function(_, i, t) return i:HasTag(t) end }
	-- data: what was in the store before this server started; lag: how long it takes to answer; e.down: it isn't answering
	e.data = e.options.data or {}
	local function slow() if e.options.lag then e:wait(e.options.lag / 2) end if e.down then error("503: the store is down") end end
	METHODS.DataStoreService = {
		GetDataStore = function(_, n)
			e.data[n] = e.data[n] or {}
			local d = e.data[n]
			return { SetAsync = function(_, k, v) slow() d[k] = serde.encode("json", v) slow() end, GetAsync = function(_, k) slow() local v = d[k] and serde.decode("json", d[k]) or nil slow() return v end, UpdateAsync = function(_, k, f) slow() local v = f(d[k] and serde.decode("json", d[k]) or nil) if v ~= nil then d[k] = serde.encode("json", v) end slow() return v end, RemoveAsync = function(_, k) slow() d[k] = nil end }
		end,
	}
	METHODS.ProximityPrompt = { InputHoldBegin = function(i) signal(i, "PromptButtonHoldBegan"):Fire() if i.HoldDuration == 0 then signal(i, "Triggered"):Fire(e.cx == "client" and wrap(unwrap(Players.LocalPlayer)) or nil) end end, InputHoldEnd = function(i) signal(i, "PromptButtonHoldEnded"):Fire() end }
	METHODS.PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end }
	METHODS.TweenService = { Create = function(_, i, _, g) return { Play = function() for k, v in g do i[k] = v end end, Cancel = function() end, Completed = signal(i, "tween") } end }

	-- time and threads ----------------------------------------------------------------------------------------
	function e:wait(t)
		local co = coroutine.running()
		local from = self.now
		table.insert(self.threads, { at = self.now + math.max(t or 0, 0), co = co, cx = self.cx })
		coroutine.yield()
		return self.now - from
	end
	local task_ = {
		wait = function(t) return e:wait(t) end,
		spawn = function(f, ...) local co = if type(f) == "thread" then f else coroutine.create(f) e:resume(co, ...) return co end,
		defer = function(f, ...) local a = table.pack(...) local co = coroutine.create(function() f(table.unpack(a, 1, a.n)) end) table.insert(e.threads, { at = e.now, co = co, cx = e.cx }) return co end,
		delay = function(t, f, ...) local a = table.pack(...) local co = coroutine.create(function() f(table.unpack(a, 1, a.n)) end) table.insert(e.threads, { at = e.now + t, co = co, cx = e.cx }) return co end,
		cancel = function(co) for i, t in e.threads do if t.co == co then table.remove(e.threads, i) break end end end, synchronize = function() end, desynchronize = function() end,
	}

	-- scripts -------------------------------------------------------------------------------------------------
	local params = function() return { FilterType = RE.RaycastFilterType.Exclude, FilterDescendantsInstances = {}, IgnoreWater = false, RespectCanCollide = false, CollisionGroup = "Default", AddToFilter = function(s, x) for _, i in if raw[x] then { x } else x do table.insert(s.FilterDescendantsInstances, i) end end } end
	local base = {
		game = game_, workspace = wrap(e.workspace), task = task_, Enum = RE, wait = task_.wait, spawn = task_.spawn, delay = task_.delay,
		RaycastParams = { new = params }, OverlapParams = { new = params }, tick = function() return e.now end, time = function() return e.now end, elapsedTime = function() return e.now end,
		os = setmetatable({ clock = function() return e.now end, time = function(t) return if t then os.time(t) else 1766000000 + math.floor(e.now) end }, { __index = os }),
		Random = { new = function(seed) local s = (seed or math.random(1, 2000000000)) % 2147483647 local function n() s = (s * 48271) % 2147483647 return s / 2147483647 end n() return { NextNumber = function(_, a, b) return (a or 0) + ((b or 1) - (a or 0)) * n() end, NextInteger = function(_, a, b) return a + math.floor(n() * (b - a + 1)) end, NextUnitVector = function() return V3.new(n() - 0.5, n() - 0.5, n() - 0.5).Unit end, Clone = function() return nil end, Shuffle = function() end } end },
		FloatCurveKey = { new = function(t, v, i) return { Time = t, Value = v, Interpolation = i } end }, TweenInfo = { new = function(...) return { ... } end }, DateTime = { now = function() return { UnixTimestampMillis = 1766000000000 } end },
		typeof = function(x) if type(x) == "table" and raw[x] then return "Instance" end if type(x) == "table" and getmetatable(x) == Signal then return "RBXScriptSignal" end return typeof(x) end,
		Instance = { new = function(c, parent) local i = wrap(roblox.Instance.new(c)) if parent then i.Parent = parent end return i end, fromExisting = function(i) return i:Clone() end },
		print = function(...) local t = {} for _, x in { ... } do table.insert(t, tostring(x)) end if not e.options.quiet then print("[" .. e.cx .. "]", table.concat(t, " ")) end end, warn = function(...) print("WARN [" .. e.cx .. "]", ...) end,
		UserSettings = function() return { GetService = function() return { SavedQualityLevel = "Automatic", GetTutorialState = function() return false end } end } end, settings = function() return {} end, shared = {}, _G = {}, gcinfo = function() return 0 end, collectgarbage = function() return 0 end,
	}
	for k, v in roblox do if type(v) == "table" and base[k] == nil then base[k] = v end end
	-- some Lunes hand these three back the wrong way round (transposed). Roblox doesn't
	local function facing(at, way, up)
		local z = -way.Unit
		local x = (up or V3.yAxis):Cross(z)
		x = if x.Magnitude > 1e-4 then x.Unit else V3.xAxis
		return CF.fromMatrix(at, x, z:Cross(x), z)
	end
	base.CFrame = setmetatable({
		lookAlong = facing, lookAt = function(at, to, up) return facing(at, to - at, up) end,
		new = function(...) if select("#", ...) == 2 then local a, b = ... if b == nil then return CF.new(a) end return facing(a, b - a) end return CF.new(...) end,
	}, { __index = CF })
	for _, k in { "math", "string", "table", "coroutine", "bit32", "utf8", "buffer", "debug", "vector", "pcall", "xpcall", "error", "assert", "select", "next", "pairs", "ipairs", "type", "tostring", "tonumber", "rawget", "rawset", "rawequal", "rawlen", "setmetatable", "getmetatable", "unpack", "newproxy" } do base[k] = (getfenv and getfenv() or {})[k] end
	base.math, base.string, base.table, base.coroutine, base.bit32, base.utf8, base.buffer, base.debug, base.pcall, base.xpcall, base.error, base.assert, base.select, base.next, base.pairs, base.ipairs, base.type, base.tostring, base.tonumber = math, string, table, coroutine, bit32, utf8, buffer, debug, pcall, xpcall, error, assert, select, next, pairs, ipairs, type, tostring, tonumber
	base.rawget, base.rawset, base.rawequal, base.rawlen, base.setmetatable, base.unpack = rawget, rawset, rawequal, rawlen, setmetatable, table.unpack
	base.getmetatable = getmetatable
	base.debug = setmetatable({ profilebegin = function() end, profileend = function() end, setmemorycategory = function() end, resetmemorycategory = function() end, traceback = function(...) return debug.traceback(...) end }, { __index = debug })
	local cache = { server = {}, client = {} }
	local function run(inst)
		local i = unwrap(inst)
		local cx = e.cx
		local env = table.clone(base)
		env.script = wrap(i)
		env.require = function(m)
			local r = unwrap(m)
			assert(typeof(r) == "Instance" and r.ClassName == "ModuleScript", "require needs a ModuleScript, got " .. tostring(m))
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
		local f = luau.load(luau.compile(i.Source, { optimizationLevel = 2, debugLevel = 2 }), { debugName = i:GetFullName(), environment = env, injectGlobals = false, codegenEnabled = true })
		return f()
	end
	e.run = run
	function e:require(inst, cx) local was = self.cx self.cx = cx or self.cx local c = cache[self.cx] local r = unwrap(inst) if c[r] == nil then c[r] = { run(r) } end self.cx = was return c[r][1] end
	function e:start(inst, cx) local was = self.cx self.cx = cx local i = unwrap(inst) self:resume(coroutine.create(function() run(i) end)) self.cx = was end

	-- one frame -------------------------------------------------------------------------------------------------
	local function pump()
		local due = {}
		for i = #e.threads, 1, -1 do local t = e.threads[i] if t.at <= e.now + 1e-6 then table.remove(e.threads, i) table.insert(due, 1, t) end end
		for _, t in due do e.cx = t.cx e:resume(t.co) end
		local mail = e.mail
		e.mail = {}
		for _, m in mail do
			if m.at <= e.now then
				e.cx = if m.name == "OnServerEvent" then "server" else "client"
				signal(m.to, m.name):Fire(table.unpack(m.a, 1, m.a.n))
			else table.insert(e.mail, m) end
		end
	end
	-- a very plain stand-in for how a Humanoid carries its body
	local function walkers(dt)
		local c = store(plr).character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if not h or not root or not inWorld(root) then return end
		local x = store(h)
		local d = x.move or V3.zero
		local v = V3.new(d.X, 0, d.Z)
		if v.Magnitude > 1 then v = v.Unit end
		v *= h.WalkSpeed
		local cf = root.CFrame
		local at = cf.Position
		local p = params()
		p.FilterDescendantsInstances = { wrap(c) }
		p.RespectCanCollide = true
		local vy = store(root).vy or 0
		if not root.Anchored then
			-- walls
			for _, up_ in { -0.6, 0.7 } do
				local m = v * dt
				if m.Magnitude > 1e-4 then
					local hit = e:cast(at + V3.new(0, up_, 0), m + m.Unit * (root.Size.X / 2), p)
					if hit and math.abs(hit.Normal.Y) < 0.5 then
						local n = V3.new(hit.Normal.X, 0, hit.Normal.Z).Unit
						v -= n * math.min(0, v:Dot(n))
					end
				end
			end
			if x.state == RE.HumanoidStateType.Physics then
				-- nothing holds it up now but whatever the game's doing to it; the ground still stops it
				local go = store(root).vel or V3.zero
				at += go * dt
				if e.land and at.Y < e.land(at.X, at.Z) + root.Size.Y / 2 then at = V3.new(at.X, e.land(at.X, at.Z) + root.Size.Y / 2, at.Z) end
				store(root).vy = go.Y
				x.floor = RE.Material.Air
				root.CFrame = CF.new(at) * cf.Rotation
				place(root)
				return
			end
			at += v * dt
			local stand = h.HipHeight + root.Size.Y / 2
			local floor = e:cast(at, V3.new(0, -stand - (if vy <= 0 then 1.2 else 0), 0), p)
			if floor and vy <= 0.01 then
				local want = floor.Position.Y + stand
				at = V3.new(at.X, at.Y + (want - at.Y) * math.min(1, dt * 16), at.Z)
				vy = 0
				x.floor = floor.Material
			else
				vy -= e.workspace.Gravity * dt
				at += V3.new(0, vy * dt, 0)
				x.floor = RE.Material.Air
			end
			store(root).vy = vy
			store(root).vel = v + V3.new(0, vy, 0)
			root.CFrame = CF.new(at) * cf.Rotation
			place(root)
		end
	end
	function e:frame(dt)
		self.now += dt
		pump()
		self.cx = "client"
		local list = {}
		for _, b in self.bound do table.insert(list, b) end
		table.sort(list, function(a, b) return a.p < b.p end)
		for _, b in list do self:resume(coroutine.create(b.f), dt) end
		signal(service("RunService"), "RenderStepped"):Fire(dt)
		signal(service("RunService"), "PreRender"):Fire(dt)
		signal(service("RunService"), "PreSimulation"):Fire(dt)
		walkers(dt)
		signal(service("RunService"), "Heartbeat"):Fire(dt)
		signal(service("RunService"), "PostSimulation"):Fire(dt)
		self.cx = "server"
	end
	function e:join()
		plr.Parent = service("Players")
		self.joined = true
		self.cx = "server"
		signal(service("Players"), "PlayerAdded"):Fire(self.player)
	end
	-- somebody else in the same place: a player the server knows about, whose device is whatever the test makes of it
	function e:join2(name)
		local p = roblox.Instance.new("Player")
		p.Name = name
		e.mate = wrap(p)
		p.Parent = service("Players")
		self.cx = "server"
		signal(service("Players"), "PlayerAdded"):Fire(e.mate)
		return e.mate
	end
	function e:say2(remote, ...)
		table.insert(e.mail, { to = raw[remote], name = "OnServerEvent", a = table.pack(e.mate, ...), at = e.now + (e.options.wire or 0.03) })
	end
	-- what the first player's own side would send, for when only the server's running
	function e:say(remote, ...)
		table.insert(e.mail, { to = raw[remote], name = "OnServerEvent", a = table.pack(e.player, ...), at = e.now + (e.options.wire or 0.03) })
	end
	-- the first player goes: the server's told, and then there's nobody there
	function e:leave()
		self.cx = "server"
		signal(service("Players"), "PlayerRemoving"):Fire(self.player)
		self.joined = false
		plr.Parent = nil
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
	function e:key(code, down) local k = RE.KeyCode[code] self:fire("UserInputService", if down then "InputBegan" else "InputEnded", { UserInputType = RE.UserInputType.Keyboard, KeyCode = k, Position = V3.zero, Delta = V3.zero }, false) end
	function e:mouse(dx, dy) self:fire("UserInputService", "InputChanged", { UserInputType = RE.UserInputType.MouseMovement, KeyCode = 0, Position = V3.zero, Delta = V3.new(dx, dy, 0) }, false) end
	function e:button(n, down) self:fire("UserInputService", if down then "InputBegan" else "InputEnded", { UserInputType = RE.UserInputType["MouseButton" .. n], KeyCode = 0, Position = V3.zero, Delta = V3.zero }, false) end
	return e
end

return Engine
