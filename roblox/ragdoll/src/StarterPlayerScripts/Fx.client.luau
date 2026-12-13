--!strict
-- Everything you see and hear when things happen (the server says what happened, through the Fx remote):
--   blood    droplets fly from a hit, fall, and splat where they land; bleeding dummies drip. Splats stay small,
--            never merge into pools, and fade after a few seconds (keeps the game at a Moderate content rating:
--            Roblox counts pools of blood as "a lot", which is 18+ only);
--            hits leave wounds on the skin (bullet holes, cuts, bruises)
--   bones    a "CRACK" with the bone's name when one breaks; "KO" when a dummy is knocked out
--   weapons  tracers, impact sparks and bullet holes, explosions, the Grabber's beam, other players' swings
--   you      camera shake, being shoved over by an angry dummy or a blast, bouncing on the trampoline and pad
-- All of it is made on this client only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local Sfx = require(RS:WaitForChild("Sfx"))
local Assets = require(RS:WaitForChild("Assets"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local State = require(script.Parent:WaitForChild("ClientState"))
local Arms = require(script.Parent:WaitForChild("Arms"))

local Net = RS:WaitForChild("Net")
local FxRemote = Net:WaitForChild("Fx") :: RemoteEvent
local ShoveRemote = Net:WaitForChild("Shove") :: RemoteEvent

local player = Players.LocalPlayer
local GRAV = workspace.Gravity

local BLOOD = Color3.fromRGB(112, 6, 10)
local BLOOD_DARK = Color3.fromRGB(70, 2, 6)

local folder = Instance.new("Folder")
folder.Name = "ClientFx"
folder.Parent = workspace

local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function cam(): Camera
	return workspace.CurrentCamera
end

local function near(pos: Vector3, within: number): boolean
	return (cam().CFrame.Position - pos).Magnitude < within
end

-- a direction within `spread` radians of `dir`
local function cone(dir: Vector3, spread: number): Vector3
	if dir.Magnitude < 1e-3 then
		dir = Vector3.yAxis
	end
	local cf = CFrame.lookAt(Vector3.zero, dir.Unit)
	local a = rnd(0, math.pi * 2)
	local r = math.sqrt(math.random()) * spread
	return (cf * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
end

local function plain(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

-------------------------------------------------------------------------------- camera shake
local shake = 0
State.shook:Connect(function(a: number)
	shake = math.min(shake + a, 3)
end)
local function shakeAt(pos: Vector3, amount: number, radius: number)
	local d = (cam().CFrame.Position - pos).Magnitude
	if d < radius then
		State.shake(amount * (1 - d / radius))
	end
end
RunService:BindToRenderStep("BonebreakShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
	if shake < 0.01 then
		shake = 0
		return
	end
	local t = os.clock()
	local a = shake * 0.011
	local c = cam()
	c.CFrame = c.CFrame
		* CFrame.Angles(math.noise(t * 23, 1.3) * a, math.noise(t * 25, 7.1) * a, math.noise(t * 19, 3.7) * a * 0.5)
	shake *= math.exp(-dt * 6)
end)

-------------------------------------------------------------------------------- blood
-- what blood can land on: the world, not dummies, players or effects
local bloodParams = RaycastParams.new()
bloodParams.FilterType = Enum.RaycastFilterType.Exclude
local function refreshParams()
	local ex: { Instance } = { folder }
	for _, name in { "Dummies", "Fx", "SelfTest" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(ex, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	bloodParams.FilterDescendantsInstances = ex
end
refreshParams()
task.spawn(function()
	while true do
		task.wait(1.5)
		refreshParams()
	end
end)

type Drop = { part: BasePart, pos: Vector3, vel: Vector3, life: number, size: number }
local drops: { Drop } = {}
local dropPool: { BasePart } = {}
local MAX_DROPS = 170

local function getDrop(): BasePart
	local p = table.remove(dropPool)
	if p then
		return p
	end
	local n = Instance.new("Part")
	n.Shape = Enum.PartType.Ball
	n.Material = Enum.Material.Glass
	n.Color = BLOOD
	n.Transparency = 0.05
	plain(n)
	n.Parent = folder
	return n
end

local function freeDrop(p: BasePart)
	p.CFrame = CFrame.new(0, -500, 0)
	table.insert(dropPool, p)
end

-- splats: textured decals if they're uploaded, flat discs if not. Blood splats are capped in size, a drop that
-- lands on a fresh splat adds nothing (so nothing builds up into a pool), and every splat fades away.
type Splat = { part: BasePart, pos: Vector3, normal: Vector3, size: number, born: number, life: number, fading: boolean? }
local splats: { Splat } = {}
local MAX_SPLATS = 50
local SPLAT_MAX = 1.2 -- studs across, for blood
local SPLAT_LIFE = 7 -- seconds before a blood splat starts to fade
local SCORCH_LIFE = 20
local SPLAT_FADE = 2.5

local function orient(pos: Vector3, normal: Vector3): CFrame
	local n = normal.Unit
	local any = if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
	local right = n:Cross(any).Unit
	local cf = CFrame.fromMatrix(pos, right, n)
	return cf * CFrame.Angles(0, rnd(0, math.pi * 2), 0)
end

local function setSplatSize(s: Splat, size: number)
	s.size = size
	local p = s.part
	if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
		p.Size = Vector3.new(0.04, size, size)
	else
		p.Size = Vector3.new(size, 0.04, size)
	end
end

local function splat(pos: Vector3, normal: Vector3, size: number, color: Color3?)
	local scorch = color ~= nil -- explosions pass their own colour; everything else is blood
	if not scorch then
		size = math.min(size, SPLAT_MAX)
		-- landing on a fresh splat adds nothing
		for i = #splats, math.max(1, #splats - 20), -1 do
			local s = splats[i]
			if not s.fading and (s.pos - pos).Magnitude < math.max(s.size, size) * 0.45 and s.normal:Dot(normal) > 0.9 then
				return
			end
		end
	end
	if #splats >= MAX_SPLATS then
		local old = table.remove(splats, 1)
		if old then
			old.part:Destroy()
		end
	end
	local p = Instance.new("Part")
	plain(p)
	local tex = Assets.splat
	local cf
	if #tex > 0 then
		p.Transparency = 1
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Texture = tex[math.random(#tex)]
		d.Color3 = color or BLOOD -- the splat images are grey, made to be tinted
		d.Parent = p
		cf = orient(pos + normal * 0.03, normal)
	else
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.Glass
		p.Color = color or BLOOD_DARK
		p.Transparency = 0.08
		local o = orient(pos + normal * 0.025, normal)
		-- a cylinder's axis is its X: turn it to stand along the surface normal
		cf = o * CFrame.Angles(0, 0, math.rad(90))
	end
	local life = if scorch then SCORCH_LIFE else SPLAT_LIFE * rnd(0.85, 1.2)
	local s: Splat = { part = p, pos = pos, normal = normal, size = 0, born = os.clock(), life = life }
	setSplatSize(s, size * 0.35)
	p.CFrame = cf
	p.Parent = folder
	table.insert(splats, s)
	-- it spreads out as it lands
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 0.16 and p.Parent do
			setSplatSize(s, size * (0.35 + 0.65 * (os.clock() - t0) / 0.16))
			task.wait()
		end
		if p.Parent then
			setSplatSize(s, math.max(s.size, size))
		end
	end)
end

-- old splats fade out and go
task.spawn(function()
	while true do
		task.wait(0.5)
		local now = os.clock()
		local i = 1
		while i <= #splats do
			local s = splats[i]
			if not s.part.Parent then
				table.remove(splats, i)
			else
				if not s.fading and now - s.born > s.life then
					s.fading = true
					local d = s.part:FindFirstChildOfClass("Decal")
					TweenService:Create(d or s.part, TweenInfo.new(SPLAT_FADE), { Transparency = 1 }):Play()
					Debris:AddItem(s.part, SPLAT_FADE + 0.1)
				end
				i += 1
			end
		end
	end
end)

local function spray(pos: Vector3, dir: Vector3, n: number, speed: number, spread: number, size: number)
	for _ = 1, n do
		if #drops >= MAX_DROPS then
			return
		end
		local p = getDrop()
		local s = size * rnd(0.6, 1.4)
		p.Size = Vector3.new(s, s, s * 1.6)
		table.insert(drops, { part = p, pos = pos, vel = cone(dir, spread) * speed * rnd(0.55, 1.15), life = 2.5, size = s })
	end
end

local bulkParts: { BasePart } = {}
local bulkCF: { CFrame } = {}
RunService.Heartbeat:Connect(function(dt)
	table.clear(bulkParts)
	table.clear(bulkCF)
	local g = Vector3.new(0, -GRAV, 0)
	local i = 1
	while i <= #drops do
		local d = drops[i]
		d.life -= dt
		d.vel += g * dt
		d.vel *= 1 - 0.5 * dt
		local step = d.vel * dt
		local hit = workspace:Raycast(d.pos, step, bloodParams)
		if hit or d.life <= 0 then
			if hit then
				splat(hit.Position, hit.Normal, d.size * rnd(4, 7))
			end
			freeDrop(d.part)
			drops[i] = drops[#drops]
			drops[#drops] = nil
		else
			d.pos += step
			table.insert(bulkParts, d.part)
			table.insert(bulkCF, CFrame.lookAt(d.pos, d.pos + d.vel))
			i += 1
		end
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCF, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-------------------------------------------------------------------------------- wounds on the skin
local woundCount: { [Model]: number } = {}
local wounded: { [Model]: { BasePart } } = {} -- where it bleeds from

-- which face of the part's box a point is on, and where on that face (0..1, as a SurfaceGui sees it)
local function faceOf(part: BasePart, pos: Vector3): (Enum.NormalId, number, number)
	local lp = part.CFrame:PointToObjectSpace(pos)
	local sz = part.Size
	local nx, ny, nz = lp.X / (sz.X / 2), lp.Y / (sz.Y / 2), lp.Z / (sz.Z / 2)
	local ax, ay, az = math.abs(nx), math.abs(ny), math.abs(nz)
	local u, v
	if az >= ax and az >= ay then
		if nz < 0 then
			return Enum.NormalId.Front, 0.5 - lp.X / sz.X, 0.5 - lp.Y / sz.Y
		end
		return Enum.NormalId.Back, 0.5 + lp.X / sz.X, 0.5 - lp.Y / sz.Y
	elseif ax >= ay then
		if nx > 0 then
			return Enum.NormalId.Right, 0.5 - lp.Z / sz.Z, 0.5 - lp.Y / sz.Y
		end
		return Enum.NormalId.Left, 0.5 + lp.Z / sz.Z, 0.5 - lp.Y / sz.Y
	end
	if ny > 0 then
		u, v = 0.5 + lp.X / sz.X, 0.5 + lp.Z / sz.Z
		return Enum.NormalId.Top, u, v
	end
	return Enum.NormalId.Bottom, 0.5 + lp.X / sz.X, 0.5 - lp.Z / sz.Z
end

local function wound(model: Model, part: BasePart, pos: Vector3, kind: string, amount: number)
	if part.Name == "HumanoidRootPart" then
		return
	end
	local n = woundCount[model] or 0
	if n >= 18 then
		return
	end
	if (kind == "blunt" or kind == "impact") and amount < 18 then
		return
	end
	woundCount[model] = n + 1
	local face, u, v = faceOf(part, pos)
	-- the body part is an invisible box inside the dummy's rounded shell (DummyBody): paint on a sheet welded at
	-- the skin, SkinInset studs inside that face of the box, not on the box itself
	local host: BasePart = part
	local inset = part:GetAttribute("SkinInset")
	if typeof(inset) == "Vector3" then
		local key = "WoundSheet" .. face.Name
		local sheet = part:FindFirstChild(key) :: BasePart?
		if not sheet then
			local nrm = Vector3.FromNormalId(face)
			local ax = Vector3.new(math.abs(nrm.X), math.abs(nrm.Y), math.abs(nrm.Z))
			local depth = ax:Dot(inset)
			local sz = part.Size
			local np = Instance.new("Part")
			np.Name = key
			np.Transparency = 1
			np.CanCollide = false
			np.CanQuery = false
			np.CanTouch = false
			np.Massless = true
			np.Size = sz * (Vector3.one - ax) + ax * 0.02
			local off = CFrame.new(nrm * (ax:Dot(sz) / 2 - depth - 0.01))
			np.CFrame = part.CFrame * off
			local w = Instance.new("Weld")
			w.Part0 = part
			w.Part1 = np
			w.C0 = off
			w.Parent = np
			np.Parent = part
			sheet = np
		end
		host = sheet :: BasePart
	end
	local gname = "Wounds" .. face.Name
	local gui = host:FindFirstChild(gname) :: SurfaceGui?
	if not gui then
		local sgui = Instance.new("SurfaceGui")
		sgui.Name = gname
		sgui.Face = face
		sgui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sgui.PixelsPerStud = 40
		sgui.LightInfluence = 1
		sgui.ClipsDescendants = true
		sgui.Parent = host
		gui = sgui
	end
	local mark: GuiObject
	local px = 40
	if kind == "bullet" then
		local f = Ui.new("Frame", { BackgroundColor3 = BLOOD, Size = UDim2.fromOffset(px * 0.42, px * 0.42) })
		Ui.round(f)
		local hole = Ui.new("Frame", {
			BackgroundColor3 = Color3.fromRGB(28, 4, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.55, 0.55),
		}, f)
		Ui.round(hole)
		mark = f
	elseif kind == "cut" then
		local f = Ui.new("Frame", {
			BackgroundColor3 = BLOOD,
			Size = UDim2.fromOffset(px * rnd(0.8, 1.2), px * 0.12),
			Rotation = rnd(-60, 60),
		})
		Ui.round(f)
		mark = f
	elseif kind == "blast" then
		local f = Ui.new("Frame", {
			BackgroundColor3 = Color3.fromRGB(34, 24, 20),
			BackgroundTransparency = 0.3,
			Size = UDim2.fromOffset(px * rnd(0.8, 1.3), px * rnd(0.8, 1.3)),
		})
		Ui.round(f)
		mark = f
	else
		-- a bruise, darker the harder it was
		local f = Ui.new("Frame", {
			BackgroundColor3 = Color3.fromRGB(80, 36, 70),
			BackgroundTransparency = math.clamp(0.75 - amount / 120, 0.35, 0.75),
			Size = UDim2.fromOffset(px * 0.7, px * 0.6),
		})
		Ui.round(f)
		mark = f
	end
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(math.clamp(u, 0.05, 0.95), math.clamp(v, 0.05, 0.95))
	mark.Parent = gui
	if kind == "bullet" or kind == "cut" or kind == "blast" then
		local list = wounded[model] or {}
		wounded[model] = list
		table.insert(list, part)
	end
end

-------------------------------------------------------------------------------- popups over a dummy
-- the server names injuries in capitals ("NECK SHOT"); on screen they read "Neck shot!"
local function sentence(s: string): string
	local low = s:lower()
	local out = low:sub(1, 1):upper() .. low:sub(2)
	if low:find("shot$") then
		out ..= "!"
	end
	return out
end

local function popup(pos: Vector3, text: string, sub: string?, color: Color3, big: number?)
	if not near(pos, 150) then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.Adornee = a
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Size = UDim2.fromOffset(220, 70)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 1.2, 0)
	bb.MaxDistance = 150
	bb.Parent = a
	local scale = Ui.new("UIScale", { Scale = 0.3 }, bb)
	local main = Ui.title(bb, text, {
		TextSize = big or 34,
		TextColor3 = color,
		Size = UDim2.new(1, 0, 0, 40),
		Rotation = rnd(-8, 8),
		StrokeThickness = 3,
	})
	local subl: TextLabel? = nil
	if sub and sub ~= "" then
		subl = Ui.title(bb, sub, {
			TextSize = 16,
			Size = UDim2.new(1, 0, 0, 20),
			Position = UDim2.fromOffset(0, 40),
			StrokeThickness = 2,
		})
	end
	TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(bb, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffsetWorldSpace = Vector3.new(rnd(-0.6, 0.6), 4, 0),
	}):Play()
	task.delay(0.75, function()
		local info = TweenInfo.new(0.4)
		for _, l in { main, subl } do
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
			local st = l:FindFirstChildOfClass("UIStroke")
			if st then
				TweenService:Create(st, info, { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(a, 1.3)
end

-------------------------------------------------------------------------------- particles
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function burst(pos: Vector3, props: { [string]: any }, count: number, life: number?)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = a
	e:Emit(count)
	Debris:AddItem(a, life or 3)
	return e
end

local function dust(pos: Vector3, power: number)
	burst(pos, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(150, 144, 132)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.8 + power / 30) }),
		Lifetime = NumberRange.new(0.6, 1.1),
		Speed = NumberRange.new(3, 6 + power / 10),
		SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top,
		Drag = 4,
		RotSpeed = NumberRange.new(-40, 40),
		Rotation = NumberRange.new(0, 360),
	}, math.clamp(math.floor(power / 12), 2, 9))
end

local function sparks(pos: Vector3, normal: Vector3, n: number)
	local e = burst(pos, {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromRGB(255, 214, 140)),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.12, 0.3),
		Speed = NumberRange.new(14, 30),
		SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, -GRAV * 0.6, 0),
	}, n, 1)
	local a = e.Parent :: Attachment
	a.WorldCFrame = CFrame.lookAt(pos, pos + normal) * CFrame.Angles(-math.pi / 2, 0, 0)
end

-- bullet holes in walls and the floor
local holes: { BasePart } = {}
local function hole(pos: Vector3, normal: Vector3)
	if #holes >= 60 then
		local old = table.remove(holes, 1)
		if old then
			old:Destroy()
		end
	end
	local p = Instance.new("Part")
	plain(p)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.03, 0.28, 0.28)
	p.Color = Color3.fromRGB(26, 24, 22)
	p.Material = Enum.Material.SmoothPlastic
	p.CFrame = orient(pos + normal * 0.02, normal) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = folder
	table.insert(holes, p)
end

-------------------------------------------------------------------------------- explosions
local function boom(pos: Vector3, radius: number)
	local e = Instance.new("Explosion")
	e.Position = pos
	e.BlastPressure = 0
	e.BlastRadius = 0
	e.DestroyJointRadiusPercent = 0
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e.Visible = true
	e.Parent = folder
	-- a fireball that swells and burns out
	local ball = Instance.new("Part")
	plain(ball)
	ball.Shape = Enum.PartType.Ball
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 150, 40)
	ball.Size = Vector3.one * 2
	ball.CFrame = CFrame.new(pos)
	ball.Parent = folder
	TweenService:Create(ball, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * radius * 0.9,
		Transparency = 1,
		Color = Color3.fromRGB(255, 70, 20),
	}):Play()
	Debris:AddItem(ball, 0.4)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 80)
	light.Range = radius * 2.2
	light.Brightness = 8
	local la = Instance.new("Attachment")
	la.WorldPosition = pos
	la.Parent = workspace.Terrain
	light.Parent = la
	TweenService:Create(light, TweenInfo.new(0.5), { Brightness = 0 }):Play()
	Debris:AddItem(la, 0.6)
	burst(pos, {
		Texture = FIRE,
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 80, 20)),
		LightEmission = 0.8,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, radius * 0.25), NumberSequenceKeypoint.new(1, radius * 0.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(radius, radius * 2),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 6,
	}, 24)
	burst(pos, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(60, 56, 52)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, radius * 0.3), NumberSequenceKeypoint.new(1, radius * 0.8) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.5, 2.6),
		Speed = NumberRange.new(radius * 0.4, radius * 1.1),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Acceleration = Vector3.new(0, 4, 0),
		RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
	}, 16, 4)
	-- scorch on the ground
	local down = workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -radius, 0), bloodParams)
	if down then
		splat(down.Position, down.Normal, radius * 0.7, Color3.fromRGB(22, 20, 18))
	end
	Sfx.at("Guns", if math.random() < 0.5 then "Boom1" else "Boom2", pos, { volume = 1.2, range = 500, minRange = 20 })
	shakeAt(pos, 2.6, radius * 6)
end

-------------------------------------------------------------------------------- the Grabber's beam
local beams: { [Player]: Instance } = {}
local function beamOff(p: Player)
	local b = beams[p]
	if b then
		b:Destroy()
		beams[p] = nil
	end
end
local function beamOn(p: Player, part: BasePart)
	beamOff(p)
	local c = p.Character
	local hand = c and c:FindFirstChild("RightHand")
	local a0 = hand and hand:FindFirstChild("RightGripAttachment") :: Attachment?
	local a1 = part:FindFirstChild("GrabPoint") :: Attachment?
	if not a0 then
		return
	end
	if not a1 then
		a1 = part:WaitForChild("GrabPoint", 1) :: Attachment?
	end
	if not a1 then
		return
	end
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.18
	beam.Width1 = 0.32
	beam.Color = ColorSequence.new(Color3.fromRGB(120, 230, 255), Color3.fromRGB(255, 220, 80))
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new(0.15)
	beam.Segments = 12
	beam.CurveSize0 = 1.5
	beam.CurveSize1 = -1.5
	beam.FaceCamera = true
	beam.Parent = a0
	beams[p] = beam
end
Players.PlayerRemoving:Connect(beamOff)

-------------------------------------------------------------------------------- the events
local MOVE: { [string]: string } = {
	fists = "jab",
	bat = "side",
	katana = "side",
	sledge = "overhead",
	pistol = "recoil",
	shotgun = "bigrecoil",
	rocket = "bigrecoil",
	medkit = "heal",
}

local function muzzleOf(p: Player): Attachment?
	local c = p.Character
	local tool = c and c:FindFirstChildOfClass("Tool")
	local h = tool and tool:FindFirstChild("Handle")
	local m = h and h:FindFirstChild("Muzzle")
	return if m and m:IsA("Attachment") then m else nil
end

local function tracer(from: Vector3, to: Vector3)
	local len = (to - from).Magnitude
	if len < 0.5 then
		return
	end
	local p = Instance.new("Part")
	plain(p)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 226, 150)
	p.Size = Vector3.new(0.07, 0.07, len)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
	p.Transparency = 0.2
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(0.08), { Transparency = 1 }):Play()
	Debris:AddItem(p, 0.1)
end

local HIT_SOUND: { [string]: { string } } = {
	blunt = { "Punch1", "Punch2", "Punch3" },
	heavy = { "Smack1", "Smack2" },
	bullet = { "Flesh1", "Flesh2", "Flesh3" },
	cut = { "Slash1", "Slash2", "Slash3" },
}

-------------------------------------------------------------------------------- voices
-- dummies grunt when hit, cry out when a bone goes, groan getting up or crawling.
-- One voice per dummy at a time, each with its own pitch, and never while out cold or dead.
local lastVoice: { [Model]: number } = {}
local voicePitch: { [Model]: number } = {}

local function pitchOf(m: Model): number
	local p = voicePitch[m]
	if not p then
		local h = 0
		for i = 1, #m.Name do
			h = (h * 31 + m.Name:byte(i)) % 1000
		end
		p = 0.9 + (h % 23) / 100
		voicePitch[m] = p
	end
	return p
end

local function canTalk(m: Model): boolean
	return m:GetAttribute("State") ~= "dead" and m:GetAttribute("Awake") ~= false
end

local function voice(m: Model?, names: { string }, gap: number, volume: number, force: boolean?)
	if not m or not m.Parent or not (force or canTalk(m)) then
		return
	end
	local head = m:FindFirstChild("Head") :: BasePart?
	if not head or not near(head.Position, 130) then
		return
	end
	local now = os.clock()
	if now - (lastVoice[m] or -99) < gap then
		return
	end
	lastVoice[m] = now
	Sfx.any("Voice", names, head, { volume = volume, pitch = pitchOf(m) * rnd(0.97, 1.03), range = 110, minRange = 8 })
end

local GRUNTS = { "Grunt1", "Grunt2", "Grunt3", "Grunt4", "Grunt5", "Grunt6", "Grunt7" }
local CRIES = { "Cry1", "Cry2", "Cry3" }
local GROANS = { "Groan1", "Groan2", "Groan3", "Groan4" }

local handlers: { [string]: (info: any) -> () } = {}

handlers.hit = function(info)
	local part = info.part :: BasePart?
	local model = info.model :: Model?
	if not part or not model or not part:IsA("BasePart") then
		return
	end
	local pos: Vector3 = info.pos or part.Position
	local dir: Vector3 = info.dir or Vector3.zero
	local amount: number = info.amount or 10
	local kind: string = info.kind or "blunt"
	local k = math.clamp(amount / 30, 0.3, 2.5)
	local fwd = if dir.Magnitude > 0.01 then dir.Unit else (pos - part.Position).Unit
	if kind == "bullet" then
		spray(pos, fwd, math.floor(5 * k + 2), 22, 0.35, 0.14)
		spray(pos, -fwd + Vector3.new(0, 0.4, 0), math.floor(2 * k), 10, 0.7, 0.11)
	elseif kind == "cut" then
		local side = fwd:Cross(Vector3.yAxis)
		spray(pos, side + Vector3.new(0, 0.6, 0), math.floor(7 * k + 3), 20, 0.9, 0.13)
	elseif kind == "blast" then
		spray(pos, Vector3.new(0, 1, 0), math.floor(5 * k + 4), 30, 1.4, 0.16)
	elseif amount > 14 then
		spray(pos, fwd + Vector3.new(0, 0.8, 0), math.floor(3 * k), 13, 0.8, 0.12)
	end
	wound(model, part, pos, kind, amount)
	if near(pos, 160) then
		local list = if kind == "bullet" then HIT_SOUND.bullet
			elseif kind == "cut" then HIT_SOUND.cut
			elseif kind == "blunt" and amount > 40 then HIT_SOUND.heavy
			elseif kind == "blunt" then HIT_SOUND.blunt
			else nil
		if list then
			Sfx.any("Hits", list, part, { volume = math.clamp(0.4 + amount / 80, 0.4, 1.1), pitch = rnd(0.9, 1.1), range = 120 })
		end
		if amount >= 10 and part.Name ~= "HumanoidRootPart" then
			-- a big hit gets a cry, a small one a grunt (the bone handler cries on a break)
			if amount >= 45 then
				voice(model, CRIES, 0.9, 0.85)
			else
				voice(model, GRUNTS, 0.7, math.clamp(0.45 + amount / 70, 0.45, 0.85))
			end
		end
	end
end

handlers.bone = function(info)
	local part = info.part :: BasePart?
	local pos: Vector3 = info.pos or (part and part.Position) or Vector3.zero
	local bone = tostring(info.bone or "")
	local skull = bone:find("Skull") ~= nil
	popup(pos, if skull then "Skull crack!" else "Crack!", bone, if skull then Color3.fromRGB(255, 90, 80) else Ui.WHITE, if skull then 30 else 36)
	Sfx.any("Hits", { "Crack1", "Crack2", "Crack3", "Crack4" }, part, { volume = 1, pitch = rnd(0.92, 1.08), range = 140 })
	-- the scream comes a beat after the crack
	local m = part and part:FindFirstAncestorOfClass("Model")
	if m and not skull then
		task.delay(0.12, voice, m, CRIES, 0.35, 0.95)
	end
	shakeAt(pos, 0.5, 30)
	-- a little blood from the break
	spray(pos, Vector3.new(0, 1, 0), 3, 9, 1.0, 0.11)
end

-- a dummy died: what killed it
handlers.ko = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	local cause = if type(info.cause) == "string" and info.cause ~= "" then info.cause:lower() else "out for good"
	popup(pos + Vector3.new(0, 1.5, 0), "Dead", cause, Ui.RED, 42)
	Sfx.at("Ui", "Ko", pos, { volume = 0.7, range = 100 })
end

-- a hit found something that matters inside: the brain, the spine, the heart, an artery...
local LETHAL = { brain = true, stem = true, heart = true }
handlers.vital = function(info)
	local part = info.part :: BasePart?
	local pos: Vector3 = info.pos or (part and part.Position) or Vector3.zero
	local kind = tostring(info.kind)
	local deadly = LETHAL[kind] or (kind == "cord" and info.label == "NECK SHOT") or info.id == "aorta"
	popup(pos + Vector3.new(0, 0.6, 0), sentence(tostring(info.label)), tostring(info.sub or ""),
		if deadly then Color3.fromRGB(255, 70, 60) else Ui.ORANGE, if deadly then 40 else 32)
	if kind == "cord" or kind == "brain" or kind == "stem" then
		shakeAt(pos, 0.6, 35)
	end
	if (kind == "brain" or kind == "stem") and near(pos, 200) then
		-- the skull going: its own sound, over the bullet's
		Sfx.at("Hits", "Headshot", pos, { volume = 1.1, pitch = rnd(0.95, 1.05), range = 160 })
	end
	local m = part and part:FindFirstAncestorOfClass("Model")
	if m and not info.died then
		if kind == "cord" or kind == "artery" or kind == "lung" then
			task.delay(0.2, voice, m, CRIES, 0.3, 0.95)
		end
	end
end

-- dragging itself along: effort, and pain
handlers.strain = function(info)
	local m = info.model :: Model?
	if m then
		local weak = if type(info.weak) == "number" then info.weak else 0
		voice(m, if weak > 0.5 or math.random() < 0.4 then GROANS else GRUNTS, 1.8, 0.45 + 0.25 * weak)
	end
end

handlers.heal = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	popup(pos, "+", "patched up", Ui.GREEN, 46)
	burst(pos, {
		Texture = SPARK,
		Color = ColorSequence.new(Color3.fromRGB(120, 255, 140)),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 6, 0),
	}, 20)
	Sfx.at("World", "Heal", pos, { volume = 0.7 })
	local model = info.model :: Model?
	if model then
		-- the medkit cleans the wounds up
		woundCount[model] = 0
		wounded[model] = nil
		for _, g in model:GetDescendants() do
			if g:IsA("SurfaceGui") and g.Name:sub(1, 6) == "Wounds" then
				g:Destroy()
			end
		end
	end
end

handlers.thud = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	local power: number = info.power or 40
	if not near(pos, 140) then
		return
	end
	dust(pos, power)
	Sfx.at("Hits", ({ "Thud1", "Thud2", "Thud3", "Thud4", "Thud5" })[math.random(5)], pos, {
		volume = math.clamp(power / 90, 0.35, 1.2),
		pitch = rnd(0.85, 1.05),
		range = 120,
	})
	shakeAt(pos, math.clamp(power / 120, 0, 0.8), 25)
end

handlers.spark = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	local normal: Vector3 = info.normal or Vector3.yAxis
	if not near(pos, 250) then
		return
	end
	sparks(pos, normal, 6)
	hole(pos, normal)
	if math.random() < 0.3 then
		Sfx.at("Guns", if math.random() < 0.5 then "Ricochet1" else "Ricochet2", pos, { volume = 0.5, range = 90 })
	end
end

handlers.shot = function(info)
	local p = info.player :: Player?
	local m = p and muzzleOf(p)
	for _, h in info.hits or {} do
		local from = if m then m.WorldPosition else h.from
		tracer(from, h.to)
	end
	if p and p ~= player then
		Arms.play(p.Character, MOVE[info.weapon] or "recoil")
		local parent = m or (p.Character and p.Character:FindFirstChild("Head"))
		if info.weapon == "shotgun" then
			Sfx.any("Guns", { "Shotgun", "Shotgun2" }, parent, { volume = 1, range = 300 })
		else
			Sfx.any("Guns", { "Pistol1", "Pistol2", "Pistol3" }, parent, { volume = 0.9, range = 300 })
		end
	end
end

handlers.swing = function(info)
	local p = info.player :: Player?
	if p and p ~= player then
		Arms.play(p.Character, MOVE[info.weapon] or "side")
		Sfx.any("Hits", { "Whoosh1", "Whoosh2", "Whoosh3" }, p.Character and p.Character:FindFirstChild("HumanoidRootPart"), { volume = 0.4 })
	end
end

handlers.throw = function(info)
	local p = info.player :: Player?
	if p and p ~= player then
		Arms.play(p.Character, "throw")
	end
	if p and p.Character then
		Sfx.play("Guns", "Throw", p.Character:FindFirstChild("HumanoidRootPart"), { volume = 0.5 })
	end
end

handlers.launch = function(info)
	local p = info.player :: Player?
	if p and p ~= player then
		Arms.play(p.Character, "bigrecoil")
		Sfx.at("Guns", "Rocket", info.pos or Vector3.zero, { volume = 1, range = 250 })
	end
end

handlers.boom = function(info)
	boom(info.pos or Vector3.zero, info.radius or 16)
end

handlers.gust = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	local dir: Vector3 = info.dir or Vector3.zAxis
	local e = burst(pos, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(230, 236, 240)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 4) }),
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(40, 70),
		SpreadAngle = Vector2.new(18, 18),
		Drag = 2,
		EmissionDirection = Enum.NormalId.Front,
	}, 26, 1.5)
	local a = e.Parent :: Attachment
	a.WorldCFrame = CFrame.lookAt(pos, pos + dir)
	Sfx.at("Guns", "Gust", pos, { volume = 0.9, range = 120 })
	local p = info.player :: Player?
	if p and p ~= player then
		Arms.play(p.Character, "push")
	end
end

handlers.grab = function(info)
	local p = info.player :: Player?
	local part = info.part :: BasePart?
	if p and part then
		task.spawn(beamOn, p, part)
		if p ~= player then
			Sfx.play("World", "Grab", part, { volume = 0.5 })
		end
	end
end

handlers.drop = function(info)
	local p = info.player :: Player?
	if p then
		beamOff(p)
	end
end

handlers.fling = function(info)
	local p = info.player :: Player?
	if p then
		beamOff(p)
		Sfx.play("World", "Fling", p.Character and p.Character:FindFirstChild("HumanoidRootPart"), { volume = 0.7 })
		if p ~= player then
			Arms.play(p.Character, "push")
		end
	end
end

handlers.cannonLoad = function(info)
	Sfx.at("World", "CannonLoad", info.pos or Vector3.zero, { volume = 0.8, range = 120 })
end

handlers.cannonFire = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	local dir: Vector3 = info.dir or Vector3.zAxis
	local e = burst(pos, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(200, 196, 190)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) }),
		Lifetime = NumberRange.new(1, 1.8),
		Speed = NumberRange.new(20, 40),
		SpreadAngle = Vector2.new(20, 20),
		Drag = 3,
		EmissionDirection = Enum.NormalId.Front,
	}, 20, 3)
	local a = e.Parent :: Attachment
	a.WorldCFrame = CFrame.lookAt(pos, pos + dir)
	Sfx.at("World", "Cannon", pos, { volume = 1.2, range = 400, minRange = 15 })
	shakeAt(pos, 1.6, 80)
end

handlers.release = function(info)
	Sfx.at("World", "Chain", info.pos or Vector3.zero, { volume = 1, range = 200 })
end

handlers.boing = function(info)
	Sfx.at("World", "Boing", info.pos or Vector3.zero, { volume = 0.9, range = 120, pitch = rnd(0.9, 1.1) })
end

-- the crash sled: a rumble as it sets off, a slam and a cloud of dust at the stop
handlers.sledGo = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	Sfx.at("World", "Chain", pos, { volume = 0.9, range = 220, pitch = 0.55 })
	Sfx.at("World", "Pad", pos, { volume = 0.6, range = 200, pitch = 0.7 })
	dust(pos, 50)
end

handlers.sledStop = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	local speed: number = info.speed or 100
	Sfx.at("Guns", "Boom2", pos, { volume = 0.8, range = 300, pitch = 0.65 })
	Sfx.at("Hits", "Thud4", pos, { volume = 1.2, range = 200, pitch = 0.8 })
	dust(pos, math.clamp(speed, 60, 140))
	shakeAt(pos, 1.1, 70)
end

handlers.pad = function(info)
	local pos: Vector3 = info.pos or Vector3.zero
	Sfx.at("World", "Pad", pos, { volume = 1, range = 150 })
	dust(pos, 60)
end

local counts: { [string]: number } = {}
FxRemote.OnClientEvent:Connect(function(kind: string, info: any)
	local h = handlers[kind]
	if h and type(info) == "table" then
		counts[kind] = (counts[kind] or 0) + 1
		local ok, err = pcall(h, info)
		if not ok then
			warn("fx " .. kind .. ": " .. tostring(err))
		end
	end
end)

-------------------------------------------------------------------------------- bleeding
-- dummies that are bleeding drip from their wounds (the drips fade like every other splat)
local dummies = workspace:WaitForChild("Dummies")
local dripAcc = 0
RunService.Heartbeat:Connect(function(dt)
	dripAcc += dt
	if dripAcc < 0.22 then
		return
	end
	dripAcc = 0
	for _, m in dummies:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Bleeding") then
			local list = wounded[m]
			local part = if list and #list > 0 then list[math.random(#list)] else m:FindFirstChild("UpperTorso") :: BasePart?
			if part and part.Parent and near(part.Position, 140) and math.random() < 0.45 then
				spray(part.Position + Vector3.new(rnd(-0.3, 0.3), -part.Size.Y * 0.3, rnd(-0.3, 0.3)), Vector3.new(0, -1, 0), 1, 2, 0.6, 0.12)
			end
		end
	end
	for m in woundCount do
		if not m.Parent then
			woundCount[m] = nil
			wounded[m] = nil
		end
	end
end)

-------------------------------------------------------------------------------- arteries and lungs
-- an open artery near the skin spurts with each heartbeat, and stops when the heart does. A hurt lung or windpipe
-- makes them cough blood. (Every drop lands as a splat that fades, like the rest.)
type Spurt = { part: string, at: Vector3 }
local spurtCache: { [Model]: { src: string, list: { Spurt } } } = {}
local function spurtsOf(m: Model): { Spurt }
	local src = tostring(m:GetAttribute("Arteries") or "")
	local c = spurtCache[m]
	if c and c.src == src then
		return c.list
	end
	local list = {}
	for _, item in src:split(";") do
		local name, x, y, z = item:match("^(%w+):([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)$")
		if name then
			table.insert(list, { part = name, at = Vector3.new(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0) })
		end
	end
	spurtCache[m] = { src = src, list = list }
	return list
end

local beatAcc, coughAt = 0, {} :: { [Model]: number }
RunService.Heartbeat:Connect(function(dt)
	beatAcc += dt
	if beatAcc < 0.5 then -- a fast heartbeat: blood loss speeds it up
		return
	end
	beatAcc = 0
	local now = os.clock()
	for _, m in dummies:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local alive = m:GetAttribute("State") ~= "dead"
		if alive and m:GetAttribute("Pulse") then
			local list = spurtsOf(m)
			for i = 1, math.min(#list, 3) do
				local sp = list[i]
				local part = m:FindFirstChild(sp.part) :: BasePart?
				if part and near(part.Position, 120) then
					local pos = part.CFrame:PointToWorldSpace(sp.at)
					local out = part.CFrame:VectorToWorldSpace(if sp.at.Magnitude > 0.01 then sp.at.Unit else Vector3.new(0, 0, -1))
					spray(pos, out + Vector3.new(0, 0.35, 0), 3, rnd(7, 10), 0.18, 0.12)
				end
			end
		end
		local breath = m:GetAttribute("Breath")
		if alive and type(breath) == "number" and breath < 100 and m:GetAttribute("Awake") ~= false
			and now > (coughAt[m] or 0) then
			coughAt[m] = now + rnd(2.5, 5)
			local head = m:FindFirstChild("Head") :: BasePart?
			if head and near(head.Position, 100) then
				local mouth = head.CFrame:PointToWorldSpace(Vector3.new(0, -0.32, -0.55))
				spray(mouth, head.CFrame.LookVector + Vector3.new(0, -0.3, 0), 2, 5, 0.5, 0.09)
				voice(m, { "Wheeze", "Cough" }, 2, 0.55)
			end
		end
	end
	for m in spurtCache do
		if not m.Parent then
			spurtCache[m] = nil
			coughAt[m] = nil
		end
	end
end)

-------------------------------------------------------------------------------- voices from state
-- a groan when a dummy picks itself up, a wheeze when it hits the floor, and the odd groan
-- while it lies there or drags itself along
local watched: { [Model]: boolean } = {}
local function watch(m: Instance)
	if not m:IsA("Model") or watched[m] then
		return
	end
	watched[m] = true
	m:GetAttributeChangedSignal("State"):Connect(function()
		local st = m:GetAttribute("State")
		if st == "getup" then
			voice(m, GROANS, 1.2, 0.7)
		elseif st == "down" and math.random() < 0.6 then
			task.delay(rnd(0.4, 0.9), voice, m, { "Wheeze" }, 1.5, 0.6)
		end
	end)
	m.AncestryChanged:Connect(function()
		if not m.Parent then
			watched[m] = nil
			lastVoice[m] = nil
			voicePitch[m] = nil
		end
	end)
end
for _, m in dummies:GetChildren() do
	watch(m)
end
dummies.ChildAdded:Connect(watch)

task.spawn(function()
	while true do
		task.wait(rnd(2.5, 4))
		for m in watched do
			if m.Parent and m:GetAttribute("State") == "down" and math.random() < 0.3 then
				voice(m, GROANS, 5, 0.55)
			end
		end
	end
end)

-------------------------------------------------------------------------------- projectiles from the server
local fxFolder = workspace:WaitForChild("Fx")
fxFolder.ChildAdded:Connect(function(c)
	if not c:IsA("BasePart") then
		return
	end
	if c.Name == "Rocket" then
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.25, c.Size.Z / 2)
		a0.Parent = c
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.25, c.Size.Z / 2)
		a1.Parent = c
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.5
		trail.Color = ColorSequence.new(Color3.fromRGB(230, 226, 220))
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4) })
		trail.Parent = c
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = FIRE
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90))
		fire.LightEmission = 1
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
		fire.Lifetime = NumberRange.new(0.08, 0.15)
		fire.Rate = 80
		fire.Speed = NumberRange.new(4, 8)
		fire.EmissionDirection = Enum.NormalId.Back
		fire.Parent = a0
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 170, 80)
		light.Range = 10
		light.Brightness = 3
		light.Parent = c
	elseif c.Name == "Grenade" then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 40, 30)
		light.Range = 6
		light.Brightness = 0
		light.Parent = c
		task.spawn(function()
			local t0 = os.clock()
			while c.Parent do
				local t = os.clock() - t0
				-- blinks faster as the fuse runs down
				light.Brightness = if (t * (2 + t * 3)) % 1 < 0.4 then 4 else 0
				task.wait()
			end
		end)
	end
end)

-------------------------------------------------------------------------------- you: shoves, bounces
local function myRoot(): (Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not h or not r or h.Health <= 0 then
		return nil, nil
	end
	return h, r
end

ShoveRemote.OnClientEvent:Connect(function(v: any, why: any)
	local h, r = myRoot()
	if not h or not r or typeof(v) ~= "Vector3" then
		return
	end
	if v.Magnitude > 25 then
		h:ChangeState(Enum.HumanoidStateType.FallingDown)
	else
		h:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	r.AssemblyLinearVelocity += v
	if why == "shove" then
		Sfx.play("Hits", "Punch2", r, { volume = 0.6, pitch = 0.8 })
		State.shake(0.8)
	end
end)

local downParams = RaycastParams.new()
downParams.FilterType = Enum.RaycastFilterType.Include
local bouncy: { Instance } = {}
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") and (d:GetAttribute("Bounce") or d:GetAttribute("Launch")) then
		table.insert(bouncy, d)
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") and (d:GetAttribute("Bounce") or d:GetAttribute("Launch")) then
		table.insert(bouncy, d)
		downParams.FilterDescendantsInstances = bouncy
	end
end)
downParams.FilterDescendantsInstances = bouncy

local bounceAt = 0
RunService.Heartbeat:Connect(function()
	local h, r = myRoot()
	if not h or not r or os.clock() < bounceAt or #bouncy == 0 then
		return
	end
	local v = r.AssemblyLinearVelocity
	if v.Y > 6 then
		return
	end
	local reach = h.HipHeight + r.Size.Y / 2 + 0.7
	local hit = workspace:Raycast(r.Position, Vector3.new(0, -reach, 0), downParams)
	if not hit then
		return
	end
	local bounce = hit.Instance:GetAttribute("Bounce")
	local launch = hit.Instance:GetAttribute("Launch")
	if type(bounce) == "number" then
		bounceAt = os.clock() + 0.35
		h:ChangeState(Enum.HumanoidStateType.Freefall)
		r.AssemblyLinearVelocity = Vector3.new(v.X, bounce * rnd(0.9, 1.05), v.Z)
		Sfx.play("World", "Boing", r, { volume = 0.8, pitch = rnd(0.95, 1.1) })
	elseif typeof(launch) == "Vector3" then
		bounceAt = os.clock() + 1
		h:ChangeState(Enum.HumanoidStateType.Freefall)
		r.AssemblyLinearVelocity = launch
		Sfx.play("World", "Pad", r, { volume = 1 })
		State.shake(0.6)
	end
end)

_G.FxStatus = function(): string
	local parts = {}
	for k, n in counts do
		table.insert(parts, k .. "=" .. n)
	end
	table.sort(parts)
	return string.format("fx drops=%d splats=%d %s", #drops, #splats, table.concat(parts, " "))
end
