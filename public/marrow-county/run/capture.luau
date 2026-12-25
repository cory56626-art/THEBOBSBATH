-- Turns what the pretend engine's world looks like into the page's Frame (see FORMAT.md): what's new, what moved, what's
-- gone, every skeleton, every light, the sky. Works on the game's own tests/engine.luau (which it has to search all over
-- every time), and on run/engine.luau, which says what changed.
return function(Screen)
	local Capture = {}
	Capture.__index = Capture
	local NEAR, KEEP = 250, 280 -- comes within; and isn't let go of till it's this far off
	local floor = math.floor

	local function n3(x) return floor(x * 1000 + 0.5) / 1000 end
	local function n4(x) return floor(x * 10000 + 0.5) / 10000 end
	local function put(out, cf)
		local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
		local n = #out
		out[n + 1], out[n + 2], out[n + 3], out[n + 4], out[n + 5], out[n + 6], out[n + 7], out[n + 8], out[n + 9], out[n + 10], out[n + 11], out[n + 12] =
			n3(x), n3(y), n3(z), n4(a), n4(b), n4(c), n4(d), n4(e), n4(f), n4(g), n4(h), n4(i)
	end
	local function cf12(cf) local t = {} put(t, cf) return t end
	local function rgb(c) return { n3(c.R), n3(c.G), n3(c.B) } end
	Capture.cf12, Capture.rgb = cf12, rgb

	function Capture.new(e)
		return setmetatable({ e = e, ids = setmetatable({}, { __mode = "k" }), next = 0, shown = {}, hud = nil, told = 0 }, Capture)
	end

	function Capture:id(i)
		local id = self.ids[i]
		if not id then
			self.next += 1
			id = self.next
			self.ids[i] = id
		end
		return id
	end

	function Capture:name(p)
		if not self.names then
			-- things get renamed once they're in the world; the mesh number still says what they are
			self.names = {}
			local rs = self.e.unwrap(self.e.game):GetService("ReplicatedStorage")
			for _, from in { "Kit", "Beasts" } do
				local kit = rs:FindFirstChild(from)
				for _, d in if kit then kit:GetDescendants() else {} do
					if d.ClassName == "MeshPart" and self.names[d.MeshId] == nil then self.names[d.MeshId] = d.Name end
				end
			end
		end
		return self.names[p.MeshId] or p.Name
	end

	local SHAPE = { WedgePart = "Wedge", CornerWedgePart = "CornerWedge", MeshPart = "Mesh" }
	function Capture:describe(p, clear)
		local class = p.ClassName
		local shape = SHAPE[class] or (class == "Part" and p.Shape.Name) or "Block"
		if class == "Part" then
			local m = p:FindFirstChildOfClass("SpecialMesh")
			local kind = m and m.MeshType.Name
			if kind == "Sphere" then shape = "Ball" elseif kind == "Cylinder" then shape = "Cylinder" end
		end
		local s, words = p.Size, nil
		for _, g in p:GetChildren() do
			if g.ClassName == "SurfaceGui" then
				for _, l in g:GetChildren() do
					if l.ClassName == "TextLabel" and l.Text ~= "" then
						words = words or {}
						table.insert(words, { face = g.Face.Name, text = l.Text, col = rgb(l.TextColor3) })
					end
				end
			end
		end
		return { id = self:id(p), c = class, shape = shape, s = { n3(s.X), n3(s.Y), n3(s.Z) }, col = rgb(p.Color), m = p.Material.Name, t = n3(clear), mesh = if class == "MeshPart" then self:name(p) else nil, cf = cf12(p.CFrame), words = words }
	end

	-- how see-through it is, as things stand on this device; nothing, if there's nothing of it to see
	local function clearness(e, p)
		local t = p.Transparency
		local x = e.extra[p]
		local mine = x and x.ltm or 0
		if mine > 0.98 then return nil end
		t = 1 - (1 - t) * (1 - mine)
		if t < 0.98 then return t end
		local d = p:FindFirstChildOfClass("Decal")
		if d and d.Transparency < 0.98 then return d.Transparency end
		if p:FindFirstChildOfClass("SurfaceGui") then return 0.99 end
		return nil
	end
	Capture.clearness = clearness

	local function skeleton(e, d)
		local bones = {}
		local extra = e.extra
		local function walk(from, at)
			for _, b in from:GetChildren() do
				if b.ClassName == "Bone" then
					local x = extra[b]
					local w = at * b.CFrame
					if x and x.tf then w = w * x.tf end
					bones[b.Name] = cf12(w)
					walk(b, w)
				end
			end
		end
		walk(d, d.CFrame)
		return bones
	end
	Capture.skeleton = skeleton

	-- the quick way, on run/engine.luau: only what's changed since the last look, and a few more each time to see what's come
	-- near enough to matter or gone too far to
	function Capture:changes(eye, frame, who)
		local e, shown = self.e, self.shown
		local changed, parts = e.changed, e.parts
		local rigs = self.rigs
		if not rigs then rigs = {} self.rigs = rigs end
		local function look(d, again)
			local p = d._p
			local was = shown[d]
			local clear = nil
			if p._w then
				local s = p.Size
				local far = vector.magnitude(p.CFrame.Position - eye) - vector.magnitude(s) / 2
				if far < (if was then KEEP else NEAR) then clear = clearness(e, d) end
			end
			if not clear then
				if was then
					shown[d] = nil
					if rigs[d] then rigs[d] = nil else table.insert(frame.gone, self:id(d)) end
				end
			elseif p._rig then
				if not was then
					shown[d] = true
					rigs[d] = true
				end
			elseif not was then
				shown[d] = { p.CFrame, p.Size, p.Color, p.Material, clear }
				table.insert(frame.add, self:describe(d, clear))
			else
				local cf, s, c, m = p.CFrame, p.Size, p.Color, p.Material
				if again or was[2] ~= s or was[3] ~= c or was[4] ~= m or math.abs(was[5] - clear) > 0.004 then
					was[1], was[2], was[3], was[4], was[5] = cf, s, c, m, clear
					table.insert(frame.add, self:describe(d, clear))
				elseif was[1] ~= cf then
					was[1] = cf
					table.insert(frame.moved, self:id(d))
					table.insert(frame.moved, cf)
				end
			end
		end
		for d, how in changed do
			changed[d] = nil
			look(d, how == 2)
		end
		local n = #parts
		local todo = 500
		if not self.eye or vector.magnitude(self.eye - eye) > 25 then todo = n self.eye = eye end
		if math.abs(self.eye.X - eye.X) + math.abs(self.eye.Z - eye.Z) > 0.5 then self.eye = eye self.left = n end
		if todo < n and (self.left or 0) <= 0 then todo = 0 end -- (nobody's moved, and it's all been seen)
		self.left = (self.left or 0) - todo
		local i = self.at or 0
		for _ = 1, math.min(todo, n) do
			i = if i >= n then 1 else i + 1
			local p = parts[i]
			local far = vector.magnitude(p.CFrame.Position - eye) - vector.magnitude(p.Size) / 2
			local d = p._me
			if shown[d] then
				if far > KEEP then look(d) end
			elseif far < NEAR then
				look(d)
			end
		end
		self.at = i
		for d in rigs do table.insert(frame.rigs, d) end
		for d in e.lights do if d.Enabled then self:light(d, eye, frame.lights) end end
	end

	-- the slow way: looks at everything there is
	function Capture:search(eye, frame, who)
		local e = self.e
		local shown, still = self.shown, {}
		for _, d in e.workspace:GetDescendants() do
			if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
				local s = d.Size
				local far = (d.CFrame.Position - eye).Magnitude - s.Magnitude / 2
				local was = shown[d]
				if far < (if was then KEEP else NEAR) then
					local clear = clearness(e, d)
					if clear then
						if d.ClassName == "MeshPart" and d:FindFirstChildOfClass("Bone") then
							table.insert(frame.rigs, self:rig(d, who))
						else
							local c, cf = d.Color, d.CFrame
							local look = string.format("%.2f %.2f %.2f %.2f %.2f %.2f %.2f %s", clear, c.R, c.G, c.B, s.X, s.Y, s.Z, d.Material.Name)
							if not was or was.look ~= look then
								table.insert(frame.add, self:describe(d, clear))
								was = { look = look, cf = cf }
								shown[d] = was
							elseif was.cf ~= cf then
								was.cf = cf
								table.insert(frame.move, self:id(d))
								put(frame.move, cf)
							end
							still[d] = true
						end
					end
				end
			elseif d:IsA("Light") and d.Enabled then
				self:light(d, eye, frame.lights)
			end
		end
		for d in shown do
			if not still[d] then
				table.insert(frame.gone, self:id(d))
				shown[d] = nil
			end
		end
	end

	function Capture:rig(d, who)
		local w = who and who[d]
		return { id = self:id(d), kind = w or self:name(d), look = self:name(d), bones = skeleton(self.e, d), col = rgb(d.Color), s = { n3(d.Size.X), n3(d.Size.Y), n3(d.Size.Z) } }
	end

	function Capture:light(d, eye, out)
		local h = d.Parent
		if not h then return end
		local at = if h:IsA("Attachment") then self.e.GET.Attachment.WorldCFrame(h) elseif h:IsA("BasePart") then h.CFrame else nil
		if not at or d.Brightness < 0.01 then return end
		local p = at.Position
		local far = (p - eye).Magnitude
		if far - d.Range > 160 then return end
		local spot = nil
		if d.ClassName == "SpotLight" then
			local l = d.Face.Name
			local v = if l == "Front" then at.LookVector elseif l == "Back" then -at.LookVector elseif l == "Top" then at.UpVector elseif l == "Bottom" then -at.UpVector elseif l == "Right" then at.RightVector else -at.RightVector
			spot = { d = { n3(v.X), n3(v.Y), n3(v.Z) }, angle = d.Angle }
		end
		table.insert(out, { far = far - d.Range, p = { n3(p.X), n3(p.Y), n3(p.Z) }, col = rgb(d.Color), range = d.Range, bright = n3(d.Brightness), spot = spot })
	end

	-- the mist: Roblox works it out from an Atmosphere; the page wants plain fog
	function Capture:sky(flash)
		local e = self.e
		local L = e.unwrap(e.game):GetService("Lighting")
		local air = L:FindFirstChildOfClass("Atmosphere")
		local out: any = { clock = n3(L.ClockTime), ambient = rgb(L.Ambient), outdoor = rgb(L.OutdoorAmbient), bright = n3(L.Brightness), exposure = n3(L.ExposureCompensation), flash = n3(flash or 0) }
		if air then
			local thick = air.Density
			out.fogCol, out.fogNear, out.fogFar = rgb(air.Color), n3(30 * (1 - thick)), n3(1100 * (1 - thick) ^ 2.2)
		else
			out.fogCol, out.fogNear, out.fogFar = rgb(L.FogColor), L.FogStart, L.FogEnd
		end
		local g = L:FindFirstChildOfClass("ColorCorrectionEffect")
		if g then out.grade = { sat = n3(g.Saturation), con = n3(g.Contrast), bri = n3(g.Brightness), tint = rgb(g.TintColor) } end
		local b = L:FindFirstChildOfClass("BlurEffect")
		if b and b.Enabled then out.blur = n3(b.Size) end
		return out
	end

	-- one Frame. more: { t, sea, info, said, faults, who, flash, hud }
	function Capture:take(more)
		local e = self.e
		local cam = e.camera
		local at = cam.CFrame
		local frame: any = { t = n3(more.t), cam = cf12(at), fov = n3(cam.FieldOfView), add = {}, move = {}, moved = {}, gone = {}, rigs = {}, lights = {}, sea = more.sea and n3(more.sea), info = more.info, said = more.said or {}, faults = more.faults or {} }
		self.who = more.who
		if not e.changed then frame.moved = nil end
		if e.changed then self:changes(at.Position, frame, more.who) else self:search(at.Position, frame, more.who) end
		table.sort(frame.lights, function(a, b) return a.far < b.far end)
		for i, l in frame.lights do if i > 28 then frame.lights[i] = nil else l.far = nil end end
		frame.sky = self:sky(more.flash)
		if more.rain then frame.sky.rain, frame.sky.wind = n3(more.rain), { n3(more.wind.X), n3(more.wind.Z) } end
		if more.hud ~= false and (e.rev == nil or e.rev ~= self.rev) then
			frame.hud = Screen.take(e)
			self.rev = e.rev
		end
		return frame
	end

	return Capture
end
