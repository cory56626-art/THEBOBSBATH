-- How the place looks and sounds on this client.
--   light pool   the ceiling has ~1300 panels; only the dozen nearest you get a real light (moved as you walk)
--   zones        the dark wing (and anywhere the lights are out) is darker with closer fog
--   the building brownouts and Lights Out: panels flicker and die, then come back; the hum never stops
--   sounds       entity sounds the server tells us about; places that hum, drip or ring; distant bangs
--   entity eyes  the Listener is nearly blind and sees sounds as ripples; its click shows who is near; the
--                Pose sees a red edge while someone is watching it
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Sfx = require(ReplicatedStorage:WaitForChild("Sfx"))
local State = require(script.Parent:WaitForChild("ClientState"))
local Net = ReplicatedStorage:WaitForChild("Net")
local Event = Net:WaitForChild("Event") :: RemoteEvent

local grid = State.grid
local level = workspace:WaitForChild("Level")
local panelsFolder = level:WaitForChild("Panels")

local LIT_COLOR = Color3.fromRGB(255, 246, 214)
local OFF_COLOR = Color3.fromRGB(70, 66, 52)

-------------------------------------------------------------------------------- panels
type Panel = { part: BasePart, idx: number, pos: Vector3, lit: boolean }
local panels: { Panel } = {}
local byCell: { [number]: Panel } = {}
for _, p in panelsFolder:GetChildren() do
	if p:IsA("BasePart") then
		local idx0 = tonumber(string.sub(p.Name, 2))
		if idx0 then
			local panel = { part = p, idx = idx0 + 1, pos = p.Position, lit = p.Material == Enum.Material.Neon }
			table.insert(panels, panel)
			byCell[idx0 + 1] = panel
		end
	end
end

local function setPanel(pn: Panel, on: boolean)
	if not pn.lit then
		return
	end
	pn.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	pn.part.Color = if on then LIT_COLOR else OFF_COLOR
end

-------------------------------------------------------------------------------- the light pool
local POOL = 12
local pool: { PointLight } = {}
local holders: { Attachment } = {}
for i = 1, POOL do
	local a = Instance.new("Attachment")
	a.Name = "PoolLight" .. i
	a.Parent = workspace.Terrain
	local l = Instance.new("PointLight")
	l.Range = 19
	l.Brightness = 1.05
	l.Color = Color3.fromRGB(255, 236, 186)
	l.Shadows = i <= 3
	l.Parent = a
	pool[i] = l
	holders[i] = a
end
local flickering: { [number]: boolean } = {}

local function refreshPool(from: Vector3)
	local near = {}
	for _, pn in panels do
		if pn.lit and not grid.outages[pn.idx] then
			local d = (pn.pos - from).Magnitude
			if d < 60 then
				table.insert(near, { pn, d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a[2] < b[2]
	end)
	for i = 1, POOL do
		local e = near[i]
		if e then
			holders[i].WorldPosition = e[1].pos - Vector3.new(0, 0.6, 0)
			pool[i].Enabled = not flickering[e[1].idx]
		else
			pool[i].Enabled = false
		end
	end
end

-------------------------------------------------------------------------------- outages and flickers
local outageUntil: { [number]: number } = {}
local function cellsAround(x: number, z: number, r: number): { number }
	local cx, cz = grid:cellOf(x, z)
	local out = {}
	for gx = cx - r, cx + r do
		for gz = cz - r, cz + r do
			if grid:inside(gx, gz) then
				table.insert(out, grid:index(gx, gz))
			end
		end
	end
	return out
end

local function flicker(cells: { number }, seconds: number, thenOff: boolean)
	local t0 = os.clock()
	for _, idx in cells do
		flickering[idx] = true
	end
	local center = nil
	for _, idx in cells do
		local pn = byCell[idx]
		if pn and pn.lit then
			center = pn.part
			break
		end
	end
	if center then
		Sfx.play("World", "Buzz", center, { volume = 0.7, range = 60 })
	end
	task.spawn(function()
		while os.clock() - t0 < seconds do
			for _, idx in cells do
				local pn = byCell[idx]
				if pn then
					setPanel(pn, math.random() < 0.5)
				end
			end
			task.wait(0.05 + math.random() * 0.12)
		end
		for _, idx in cells do
			flickering[idx] = nil
			local pn = byCell[idx]
			if pn then
				setPanel(pn, not (thenOff or outageUntil[idx]))
			end
		end
	end)
end

local function outage(x: number, z: number, r: number, seconds: number)
	local cells = cellsAround(x, z, r)
	local untilT = os.clock() + seconds
	for _, idx in cells do
		outageUntil[idx] = math.max(outageUntil[idx] or 0, untilT)
		grid.outages[idx] = true
	end
	flicker(cells, 0.5, true)
	Sfx.at("World", "PowerDown", Vector3.new(x, 9, z), { volume = 0.8, range = 90 })
end

task.spawn(function()
	while true do
		task.wait(0.5)
		local now = os.clock()
		local back = {}
		for idx, t in outageUntil do
			if now >= t then
				table.insert(back, idx)
			end
		end
		if #back > 0 then
			for _, idx in back do
				outageUntil[idx] = nil
				grid.outages[idx] = nil
			end
			flicker(back, 0.8, false)
		end
	end
end)

-------------------------------------------------------------------------------- entity vision
local gui = Instance.new("ScreenGui")
gui.Name = "EntityEyes"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1
gui.Parent = player:WaitForChild("PlayerGui")
local edge = Instance.new("Frame")
edge.Size = UDim2.fromScale(1, 1)
edge.BackgroundTransparency = 1
edge.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(170, 20, 10)
stroke.Thickness = 0
pcall(function()
	stroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner -- a full-screen frame's outer border is off screen
end)
stroke.Parent = edge

local grade = Lighting:FindFirstChild("Grade") :: ColorCorrectionEffect?
local blur = Instance.new("BlurEffect")
blur.Size = 0
blur.Parent = Lighting

local RIPPLE_COLORS = {
	walk = Color3.fromRGB(230, 230, 220), run = Color3.fromRGB(255, 255, 255), splash = Color3.fromRGB(140, 200, 255),
	voice = Color3.fromRGB(255, 220, 120), shout = Color3.fromRGB(255, 180, 80), shutter = Color3.fromRGB(150, 255, 230),
	echo = Color3.fromRGB(255, 70, 60), flashlight = Color3.fromRGB(255, 240, 180),
}
local function ripple(x: number, z: number, r: number, kind: string)
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	a.WorldPosition = Vector3.new(x, 2, z)
	local g = Instance.new("BillboardGui")
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.Size = UDim2.fromScale(1, 1)
	g.Adornee = a
	g.Parent = player.PlayerGui
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(0.2, 0.2)
	f.BackgroundTransparency = 1
	f.Parent = g
	Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
	local s = Instance.new("UIStroke")
	s.Color = RIPPLE_COLORS[kind] or Color3.fromRGB(220, 220, 220)
	s.Thickness = 3
	s.Parent = f
	local size = math.clamp(r / 5, 3, 14)
	g.Size = UDim2.fromScale(size, size)
	f.Size = UDim2.fromScale(0.1, 0.1)
	TweenService:Create(f, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(1, 1) }):Play()
	TweenService:Create(s, TweenInfo.new(1.1), { Transparency = 1 }):Play()
	task.delay(1.2, function()
		g:Destroy()
		a:Destroy()
	end)
end

local function marker(x: number, z: number, seconds: number)
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	a.WorldPosition = Vector3.new(x, 3, z)
	local g = Instance.new("BillboardGui")
	g.AlwaysOnTop = true
	g.Size = UDim2.fromOffset(46, 46)
	g.Adornee = a
	g.Parent = player.PlayerGui
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.fromRGB(255, 50, 40)
	f.BackgroundTransparency = 0.35
	f.Parent = g
	Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
	TweenService:Create(f, TweenInfo.new(seconds), { BackgroundTransparency = 1 }):Play()
	task.delay(seconds, function()
		g:Destroy()
		a:Destroy()
	end)
end

local sonarUntil = 0

-------------------------------------------------------------------------------- sounds
local ENTITY_SFX = {
	click = { "Entity", { "Click" }, 0.9, 140 },
	thump = { "Entity", { "Thump1", "Thump2" }, 0.8, 110 },
	creak = { "Entity", { "Creak1", "Creak2" }, 0.7, 45 },
	wheeze = { "Entity", { "Wheeze" }, 0.9, 120 },
	shutter = { "Ui", { "Shutter" }, 0.5, 40 },
	bang = { "World", { "Bang" }, 1, 200 },
	catch = { "Ui", { "Sting" }, 0.7, 90 },
}

Event.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any, d: any)
	if what == "lights" then
		outage(a, b, c, d)
	elseif what == "flicker" then
		flicker(cellsAround(a, b, c), 1.1, false)
	elseif what == "sfx" then
		for _, s in a do
			local spec = ENTITY_SFX[s[1]]
			if spec then
				local names = spec[2]
				Sfx.at(spec[1], names[math.random(1, #names)], Vector3.new(s[2], 4, s[3]),
					{ volume = spec[3], range = spec[4], pitch = 0.95 + math.random() * 0.1 })
			end
		end
	elseif what == "heard" then
		if State.entity == "Listener" then
			for _, n in a do
				ripple(n[1], n[2], n[3], n[4])
			end
		end
	elseif what == "reveal" then
		sonarUntil = os.clock() + 1.4
		for _, f in a do
			marker(f.x, f.z, 2.5)
		end
	end
end)

-- places that make their own sounds
local placesFolder = level:FindFirstChild("Places")
local function placePart(id: string): BasePart?
	local m = placesFolder and placesFolder:FindFirstChild(id)
	if not m then
		return nil
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			return d
		end
	end
	return nil
end
for id, spec in { vending = { "Vending", 0.5, 40 }, leak = { "Drip", 0.6, 35 }, cooler = { "Cooler", 0.4, 30 },
	exit_sign = { "Buzz", 0.15, 25 } } do
	local p = placePart(id)
	if p then
		Sfx.loop("World", spec[1], p, { volume = spec[2], range = spec[3] })
	end
end

local hum = Sfx.loop("World", "Hum", nil, { volume = 0.32 })

-- now and then: the phone rings if you're near it; something falls somewhere
task.spawn(function()
	local phone = placePart("phone")
	while true do
		task.wait(25 + math.random() * 50)
		local cam = workspace.CurrentCamera
		if phone and cam and (phone.Position - cam.CFrame.Position).Magnitude < 70 and math.random() < 0.6 then
			Sfx.play("World", "Phone", phone, { volume = 0.8, range = 80 })
		elseif cam and math.random() < 0.5 then
			local a = math.random() * math.pi * 2
			local pos = cam.CFrame.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * (40 + math.random() * 50)
			Sfx.at("World", if math.random() < 0.5 then "Bang" else "DistantDoor", pos, { volume = 0.7, range = 160 })
		end
	end
end)

-------------------------------------------------------------------------------- per frame
local zone = 0 -- 0 lit .. 1 dark
local poolAt = 0
local entityMix = 0

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local pos = cam.CFrame.Position
	if os.clock() > poolAt then
		poolAt = os.clock() + 0.2
		refreshPool(pos)
	end
	local dark = if grid:darkAt(pos.X, pos.Z) then 1 else 0
	zone += (dark - zone) * math.min(1, dt * 1.5)

	local listener = State.role == "entity" and State.entity == "Listener"
	entityMix += ((if listener then 1 else 0) - entityMix) * math.min(1, dt * 3)
	local sonar = math.clamp((sonarUntil - os.clock()) / 1.4, 0, 1)

	-- lit rooms: warm and hazy; the dark: dim with fog close in; the Listener: almost nothing
	local fogEnd = 150 - 95 * zone
	fogEnd = fogEnd + (16 + sonar * 40 - fogEnd) * entityMix
	Lighting.FogEnd = fogEnd
	Lighting.FogStart = math.min(20, fogEnd * 0.3)
	Lighting.FogColor = Color3.fromRGB(96, 86, 52):Lerp(Color3.fromRGB(18, 16, 10), zone):Lerp(Color3.fromRGB(4, 6, 10),
		entityMix)
	Lighting.Ambient = Color3.fromRGB(104, 94, 60):Lerp(Color3.fromRGB(22, 20, 14), zone):Lerp(Color3.fromRGB(30, 34, 44),
		entityMix)
	if grade then
		grade.Saturation = -0.06 - 0.5 * entityMix
		grade.TintColor = Color3.fromRGB(255, 247, 226):Lerp(Color3.fromRGB(190, 210, 255), entityMix)
		grade.Brightness = -0.05 * entityMix
	end
	if hum then
		hum.Volume = 0.32 * (1 - 0.6 * zone)
	end

	-- the Pose: someone is looking
	local char = player.Character
	local frozen = char ~= nil and char:GetAttribute("Frozen") == true
	stroke.Thickness = stroke.Thickness + ((if frozen then 18 else 0) - stroke.Thickness) * math.min(1, dt * 10)
	stroke.Transparency = 0.25 + math.sin(os.clock() * 6) * 0.1
	-- the Pacer: winded blur
	local winded = char ~= nil and char:GetAttribute("Exhausted") == true
	blur.Size = blur.Size + ((if winded then 8 else 0) - blur.Size) * math.min(1, dt * 4)
end)

_G.AtmosStatus = function(): string
	local out = 0
	for _ in outageUntil do
		out += 1
	end
	return ("panels=%d outageCells=%d fog=%d"):format(#panels, out, Lighting.FogEnd)
end
