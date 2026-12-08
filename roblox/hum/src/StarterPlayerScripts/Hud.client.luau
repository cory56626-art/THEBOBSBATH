-- Everything on screen that isn't the viewfinder:
--   bars       stamina and flashlight battery (explorer); stamina, cooldowns and "SEEN" (entity)
--   buttons    LOGBOOK, PEOPLE, and BECOME (pick an entity) / BACK (turn back into an explorer)
--   Logbook    the places you've photographed (and hints for the ones you haven't), and entity sightings
--   People     everyone here (players and bots look the same) and how much of their logbook they've filled
--   notices    short messages; being caught (a close look at what got you); catching someone
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local C = require(ReplicatedStorage:WaitForChild("HumConfig"))
local LevelData = require(ReplicatedStorage:WaitForChild("LevelData"))
local EntityRig = require(ReplicatedStorage:WaitForChild("EntityRig"))
local Sfx = require(ReplicatedStorage:WaitForChild("Sfx"))
local State = require(script.Parent:WaitForChild("ClientState"))
local Net = ReplicatedStorage:WaitForChild("Net")
local Action = Net:WaitForChild("Action") :: RemoteEvent
local Event = Net:WaitForChild("Event") :: RemoteEvent
local BotsFolder = ReplicatedStorage:WaitForChild("Bots")

local INK = Color3.fromRGB(240, 232, 205)
local DIM = Color3.fromRGB(20, 18, 12)
local AMBER = Color3.fromRGB(232, 196, 92)
local RED = Color3.fromRGB(200, 60, 45)

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function text(parent: Instance, t: string, size: number, font: Enum.Font?, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamBold
	l.TextSize = size
	l.TextColor3 = color or INK
	l.Text = t
	l.Size = UDim2.new(1, 0, 0, size + 4)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function button(parent: Instance, t: string, w: number, h: number): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundColor3 = DIM
	b.BackgroundTransparency = 0.25
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = INK
	b.Text = t
	b.Parent = parent
	corner(b, 8)
	local s = Instance.new("UIStroke")
	s.Color = AMBER
	s.Transparency = 0.6
	s.Thickness = 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = b
	return b
end

-------------------------------------------------------------------------------- top buttons
local top = Instance.new("Frame")
top.BackgroundTransparency = 1
top.AnchorPoint = Vector2.new(1, 0)
top.Position = UDim2.new(1, -14, 0, 58)
top.Size = UDim2.fromOffset(120, 160)
top.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 8)
list.HorizontalAlignment = Enum.HorizontalAlignment.Right
list.Parent = top
local bookBtn = button(top, "LOGBOOK", 116, 38)
local peopleBtn = button(top, "PEOPLE", 116, 38)
local roleBtn = button(top, "BECOME", 116, 38)

-------------------------------------------------------------------------------- bars
local function bar(name: string, y: number, color: Color3)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, y)
	holder.Size = UDim2.fromOffset(220, 14)
	holder.BackgroundColor3 = DIM
	holder.BackgroundTransparency = 0.35
	holder.BorderSizePixel = 0
	holder.Parent = gui
	corner(holder, 6)
	local fill = Instance.new("Frame")
	fill.Position = UDim2.fromOffset(2, 2)
	fill.Size = UDim2.new(1, -4, 1, -4)
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Parent = holder
	corner(fill, 4)
	local l = text(holder, name, 10, Enum.Font.GothamBold)
	l.Size = UDim2.fromScale(1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextStrokeTransparency = 0.5
	l.ZIndex = 3
	return holder, fill, l
end
local staminaBar, staminaFill = bar("STAMINA", -26, Color3.fromRGB(220, 214, 190))
local batteryBar, batteryFill, batteryLabel = bar("BATTERY", -46, AMBER)

-- entity: ability readouts along the bottom
local abil = Instance.new("Frame")
abil.BackgroundTransparency = 1
abil.AnchorPoint = Vector2.new(0.5, 1)
abil.Position = UDim2.new(0.5, 0, 1, -66)
abil.Size = UDim2.fromOffset(420, 46)
abil.Visible = false
abil.Parent = gui
local al = Instance.new("UIListLayout")
al.FillDirection = Enum.FillDirection.Horizontal
al.HorizontalAlignment = Enum.HorizontalAlignment.Center
al.Padding = UDim.new(0, 8)
al.Parent = abil
local abilityLabels: { [string]: TextLabel } = {}

local seen = text(gui, "", 22, Enum.Font.GothamBlack, RED)
seen.AnchorPoint = Vector2.new(0.5, 0)
seen.Position = UDim2.new(0.5, 0, 0, 86)
seen.Size = UDim2.fromOffset(500, 30)
seen.TextXAlignment = Enum.TextXAlignment.Center
seen.TextStrokeTransparency = 0.4

local roleLine = text(gui, "", 14, Enum.Font.GothamMedium, INK)
roleLine.AnchorPoint = Vector2.new(0.5, 0)
roleLine.Position = UDim2.new(0.5, 0, 0, 62)
roleLine.Size = UDim2.fromOffset(500, 18)
roleLine.TextXAlignment = Enum.TextXAlignment.Center
roleLine.TextStrokeTransparency = 0.6

local function buildAbilities()
	for _, c in abil:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	table.clear(abilityLabels)
	local def = State.entity and C.ENTITIES[State.entity]
	if not def then
		return
	end
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	for _, a in def.abilities do
		local l = text(abil, "", 13, Enum.Font.GothamBold)
		l.Size = UDim2.fromOffset(130, 40)
		l.BackgroundColor3 = DIM
		l.BackgroundTransparency = 0.3
		l.TextXAlignment = Enum.TextXAlignment.Center
		l.TextWrapped = true
		l:SetAttribute("Base", (if touch then "" else "[" .. a.key .. "] ") .. a.label)
		corner(l, 8)
		abilityLabels[a.id] = l
	end
end

-------------------------------------------------------------------------------- notices
local noticeLabel = text(gui, "", 18, Enum.Font.GothamBold, INK)
noticeLabel.AnchorPoint = Vector2.new(0.5, 0)
noticeLabel.Position = UDim2.new(0.5, 0, 0, 120)
noticeLabel.Size = UDim2.fromOffset(600, 24)
noticeLabel.TextXAlignment = Enum.TextXAlignment.Center
noticeLabel.TextStrokeTransparency = 0.4
noticeLabel.TextTransparency = 1
noticeLabel.TextStrokeTransparency = 1
local noticeId = 0
local function notice(msg: string, color: Color3?)
	noticeId += 1
	local my = noticeId
	noticeLabel.Text = msg
	noticeLabel.TextColor3 = color or INK
	noticeLabel.TextTransparency = 0
	noticeLabel.TextStrokeTransparency = 0.4
	task.delay(3, function()
		if noticeId == my then
			TweenService:Create(noticeLabel, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end
_G.HumNotice = notice

-------------------------------------------------------------------------------- panels
local function panel(title: string): (Frame, ScrollingFrame, TextLabel)
	local p = Instance.new("Frame")
	p.Name = title
	p.AnchorPoint = Vector2.new(0.5, 0.5)
	p.Position = UDim2.fromScale(0.5, 0.52)
	p.Size = UDim2.new(0.86, 0, 0.78, 0)
	p.BackgroundColor3 = Color3.fromRGB(30, 27, 18)
	p.BackgroundTransparency = 0.06
	p.Visible = false
	p.ZIndex = 10
	p.Parent = gui
	corner(p, 12)
	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(820, 560)
	c.Parent = p
	local h = text(p, title, 22, Enum.Font.SpecialElite, AMBER)
	h.Position = UDim2.fromOffset(18, 12)
	h.Size = UDim2.new(1, -80, 0, 28)
	h.ZIndex = 11
	local x = button(p, "X", 36, 32)
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -12, 0, 10)
	x.ZIndex = 11
	x.Activated:Connect(function()
		p.Visible = false
	end)
	local s = Instance.new("ScrollingFrame")
	s.Position = UDim2.fromOffset(14, 50)
	s.Size = UDim2.new(1, -28, 1, -62)
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 6
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ZIndex = 11
	s.Parent = p
	return p, s, h
end

local bookPanel, bookScroll, bookHead = panel("LOGBOOK")
local peoplePanel, peopleScroll = panel("PEOPLE")
local rolePanel, roleScroll = panel("BECOME AN ENTITY")

local function closeAll(except: Frame?)
	for _, p in { bookPanel, peoplePanel, rolePanel } do
		if p ~= except then
			p.Visible = false
		end
	end
end

-- the Logbook
local function starText(n: number): string
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

local function renderBook()
	for _, c in bookScroll:GetChildren() do
		if not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
	if not bookScroll:FindFirstChildOfClass("UIGridLayout") then
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(180, 116)
		g.CellPadding = UDim2.fromOffset(10, 10)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Parent = bookScroll
	end
	local book = State.logbook or { places = {}, entities = {}, photos = 0 }
	local found = 0
	for i, pl in LevelData.places do
		local got = book.places[pl.id]
		if got then
			found += 1
		end
		local f = Instance.new("Frame")
		f.LayoutOrder = i
		f.BackgroundColor3 = if got then Color3.fromRGB(242, 236, 220) else Color3.fromRGB(58, 52, 38)
		f.ZIndex = 12
		f.Parent = bookScroll
		corner(f, 4)
		local n = text(f, if got then pl.name else "???", 15, Enum.Font.SpecialElite,
			if got then Color3.fromRGB(30, 28, 24) else INK)
		n.Position = UDim2.fromOffset(8, 6)
		n.Size = UDim2.new(1, -16, 0, 20)
		n.ZIndex = 13
		local s = text(f, if got then starText(got.s) else "", 18, Enum.Font.GothamBold, Color3.fromRGB(200, 150, 30))
		s.Position = UDim2.fromOffset(8, 28)
		s.ZIndex = 13
		local h = text(f, pl.hint, 12, Enum.Font.Gotham, if got then Color3.fromRGB(90, 86, 76) else Color3.fromRGB(190, 180, 150))
		h.Position = UDim2.fromOffset(8, 52)
		h.Size = UDim2.new(1, -16, 0, 58)
		h.TextWrapped = true
		h.TextYAlignment = Enum.TextYAlignment.Top
		h.ZIndex = 13
	end
	for i, kind in C.ENTITY_ORDER do
		local def = C.ENTITIES[kind]
		local n = book.entities[kind] or 0
		local f = Instance.new("Frame")
		f.LayoutOrder = 100 + i
		f.BackgroundColor3 = if n > 0 then Color3.fromRGB(70, 22, 18) else Color3.fromRGB(40, 20, 18)
		f.ZIndex = 12
		f.Parent = bookScroll
		corner(f, 4)
		local t = text(f, if n > 0 then def.name else "ENTITY ???", 15, Enum.Font.SpecialElite, INK)
		t.Position = UDim2.fromOffset(8, 6)
		t.ZIndex = 13
		local b = text(f, if n > 0 then def.blurb .. ("\n(photographed %d×)"):format(n) else "Catch one on camera.", 12,
			Enum.Font.Gotham, Color3.fromRGB(220, 200, 190))
		b.Position = UDim2.fromOffset(8, 30)
		b.Size = UDim2.new(1, -16, 0, 80)
		b.TextWrapped = true
		b.TextYAlignment = Enum.TextYAlignment.Top
		b.ZIndex = 13
	end
	bookHead.Text = ("LOGBOOK   %d/%d places   %d photos   caught %d   catches %d"):format(found, #LevelData.places,
		book.photos or 0, book.caught or 0, book.catches or 0)
end

-- People
local function renderPeople()
	for _, c in peopleScroll:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	if not peopleScroll:FindFirstChildOfClass("UIListLayout") then
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 6)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = peopleScroll
	end
	local rows = {}
	for _, p in Players:GetPlayers() do
		table.insert(rows, { name = p.DisplayName, found = p:GetAttribute("Found") or 0,
			entity = p.Character and p.Character:GetAttribute("Entity"), me = p == player })
	end
	for _, cfg in BotsFolder:GetChildren() do
		table.insert(rows, { name = cfg:GetAttribute("Name") or "?", found = cfg:GetAttribute("Found") or 0,
			entity = if cfg:GetAttribute("Role") == "entity" then cfg:GetAttribute("Entity") else nil })
	end
	table.sort(rows, function(a, b)
		return string.lower(a.name) < string.lower(b.name)
	end)
	for i, r in rows do
		local f = Instance.new("Frame")
		f.LayoutOrder = i
		f.Size = UDim2.new(1, -8, 0, 34)
		f.BackgroundColor3 = if r.me then Color3.fromRGB(70, 62, 36) else Color3.fromRGB(48, 44, 32)
		f.ZIndex = 12
		f.Parent = peopleScroll
		corner(f, 6)
		local n = text(f, r.name, 16, Enum.Font.GothamBold)
		n.Position = UDim2.fromOffset(12, 7)
		n.Size = UDim2.new(0.6, 0, 0, 20)
		n.ZIndex = 13
		local s = text(f, ("%d/%d logged"):format(math.min(r.found, #LevelData.places), #LevelData.places), 14,
			Enum.Font.Gotham, Color3.fromRGB(200, 190, 160))
		s.AnchorPoint = Vector2.new(1, 0)
		s.Position = UDim2.new(1, -12, 0, 8)
		s.Size = UDim2.fromOffset(150, 20)
		s.TextXAlignment = Enum.TextXAlignment.Right
		s.ZIndex = 13
	end
end

-- Become an entity
local function renderRoles()
	for _, c in roleScroll:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	if not roleScroll:FindFirstChildOfClass("UIListLayout") then
		local l = Instance.new("UIListLayout")
		l.Padding = UDim.new(0, 10)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = roleScroll
	end
	for i, kind in C.ENTITY_ORDER do
		local def = C.ENTITIES[kind]
		local f = Instance.new("Frame")
		f.LayoutOrder = i
		f.Size = UDim2.new(1, -8, 0, 118)
		f.BackgroundColor3 = Color3.fromRGB(52, 24, 20)
		f.ZIndex = 12
		f.Parent = roleScroll
		corner(f, 8)
		local t = text(f, def.name, 20, Enum.Font.SpecialElite, INK)
		t.Position = UDim2.fromOffset(12, 8)
		t.ZIndex = 13
		local b = text(f, def.blurb, 13, Enum.Font.Gotham, Color3.fromRGB(225, 205, 190))
		b.Position = UDim2.fromOffset(12, 34)
		b.Size = UDim2.new(1, -150, 0, 34)
		b.TextWrapped = true
		b.TextYAlignment = Enum.TextYAlignment.Top
		b.ZIndex = 13
		local parts = {}
		for _, a in def.abilities do
			table.insert(parts, a.label .. ": " .. a.text)
		end
		local ab = text(f, table.concat(parts, "   "), 11, Enum.Font.Gotham, Color3.fromRGB(200, 180, 160))
		ab.Position = UDim2.fromOffset(12, 70)
		ab.Size = UDim2.new(1, -150, 0, 44)
		ab.TextWrapped = true
		ab.TextYAlignment = Enum.TextYAlignment.Top
		ab.ZIndex = 13
		local go = button(f, "BECOME", 110, 44)
		go.AnchorPoint = Vector2.new(1, 0.5)
		go.Position = UDim2.new(1, -12, 0.5, 0)
		go.BackgroundColor3 = Color3.fromRGB(120, 30, 24)
		go.ZIndex = 13
		go.Activated:Connect(function()
			Action:FireServer("become", kind)
			rolePanel.Visible = false
		end)
	end
end

bookBtn.Activated:Connect(function()
	closeAll(bookPanel)
	bookPanel.Visible = not bookPanel.Visible
	if bookPanel.Visible then
		renderBook()
	end
end)
peopleBtn.Activated:Connect(function()
	closeAll(peoplePanel)
	peoplePanel.Visible = not peoplePanel.Visible
	if peoplePanel.Visible then
		renderPeople()
	end
end)
roleBtn.Activated:Connect(function()
	if State.role == "entity" then
		Action:FireServer("return")
		return
	end
	closeAll(rolePanel)
	rolePanel.Visible = not rolePanel.Visible
	if rolePanel.Visible then
		renderRoles()
	end
end)
task.spawn(function()
	while true do
		task.wait(2)
		if peoplePanel.Visible then
			renderPeople()
		end
	end
end)

-------------------------------------------------------------------------------- caught: a close look at it
local scare = Instance.new("Frame")
scare.BackgroundColor3 = Color3.new(0, 0, 0)
scare.Size = UDim2.fromScale(1, 1)
scare.Visible = false
scare.ZIndex = 50
scare.Parent = gui
local vp = Instance.new("ViewportFrame")
vp.Size = UDim2.fromScale(1, 1)
vp.BackgroundColor3 = Color3.fromRGB(30, 6, 4)
vp.Ambient = Color3.fromRGB(200, 170, 140)
vp.LightColor = Color3.fromRGB(255, 220, 180)
vp.LightDirection = Vector3.new(0, -0.3, -1)
vp.ZIndex = 51
vp.Parent = scare
local scareText = text(scare, "", 22, Enum.Font.SpecialElite, INK)
scareText.AnchorPoint = Vector2.new(0.5, 1)
scareText.Position = UDim2.new(0.5, 0, 1, -60)
scareText.Size = UDim2.fromOffset(600, 30)
scareText.TextXAlignment = Enum.TextXAlignment.Center
scareText.ZIndex = 53

local function jumpscare(kind: string)
	if not EntityRig.SPECS[kind] then
		return
	end
	for _, c in vp:GetChildren() do
		c:Destroy()
	end
	local world = Instance.new("WorldModel") -- so its joints move inside the viewport
	world.Parent = vp
	local rig = EntityRig.build(kind, false)
	rig.model.Parent = world
	local cam = Instance.new("Camera")
	cam.FieldOfView = 50
	cam.Parent = vp
	vp.CurrentCamera = cam
	local head = rig.head.Position
	scare.Visible = true
	scare.BackgroundTransparency = 0
	vp.ImageTransparency = 0
	scareText.Text = ""
	Sfx.play("Ui", "Sting", nil, { volume = 0.9 })
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - t0
		EntityRig.step(rig, dt, { speed = 0, attack = t })
		local shake = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 0.15 * math.max(0, 1 - t)
		local dist = 4.2 - math.min(t, 0.5) * 4
		cam.CFrame = CFrame.lookAt(head + Vector3.new(0, -0.1, -dist) + shake, head)
		if t > 0.9 then
			vp.ImageTransparency = math.min(1, (t - 0.9) * 3)
			scareText.Text = "You wake up somewhere else."
		end
		if t > 2.6 then
			scare.BackgroundTransparency = math.min(1, (t - 2.6) * 2)
			scareText.TextTransparency = math.min(1, (t - 2.6) * 2)
		end
		if t > 3.2 then
			conn:Disconnect()
			scare.Visible = false
			scareText.TextTransparency = 0
		end
	end)
end

-------------------------------------------------------------------------------- events
local shownRole = "survivornil"
Event.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any)
	if what == "logbook" then
		State.set("logbook", a)
		if bookPanel.Visible then
			renderBook()
		end
	elseif what == "notice" then
		notice(a)
	elseif what == "role" then
		local now = a .. tostring(b)
		if now ~= shownRole then
			if a == "entity" then
				local def = C.ENTITIES[b]
				if def then
					notice("You are " .. def.name .. ". " .. def.blurb, AMBER)
				end
				closeAll(nil)
			elseif shownRole ~= "survivornil" then
				notice("You're an explorer again.")
			end
			shownRole = now
		end
	elseif what == "caught" then
		jumpscare(a)
	elseif what == "catch" then
		notice("You caught " .. tostring(a) .. ".", RED)
	end
end)

State.changed:Connect(function(k)
	if k == "role" or k == "entity" then
		buildAbilities()
	end
end)

-------------------------------------------------------------------------------- per frame
RunService.RenderStepped:Connect(function()
	local survivor = State.role == "survivor"
	staminaBar.Visible = survivor
	batteryBar.Visible = survivor
	abil.Visible = not survivor
	local char = player.Character
	if survivor then
		staminaFill.Size = UDim2.new(math.max(0.02, State.stamina / C.STAMINA), -4, 1, -4)
		staminaFill.BackgroundColor3 = if State.winded then RED else Color3.fromRGB(220, 214, 190)
		batteryFill.Size = UDim2.new(math.max(0.02, State.battery / 100), -4, 1, -4)
		batteryLabel.Text = if State.lightOn then "BATTERY (on)" else "BATTERY"
		roleBtn.Text = "BECOME"
		seen.Text = ""
		roleLine.Text = if char and char:GetAttribute("Protected") == true then "(safe for a moment)" else ""
	else
		local left = State.returnAt - os.clock()
		roleBtn.Text = if left > 0 then ("BACK %ds"):format(math.ceil(left)) else "BACK"
		local def = C.ENTITIES[State.entity or "Pose"]
		roleLine.Text = def.name
		for id, l in abilityLabels do
			local cd = (State.cooldowns[id] or 0) - os.clock()
			local base = l:GetAttribute("Base")
			l.Text = if cd > 0 then ("%s  %ds"):format(base, math.ceil(cd)) else base
			l.TextTransparency = if cd > 0 then 0.5 else 0
		end
		if char then
			if char:GetAttribute("Frozen") == true then
				seen.Text = "SOMEONE IS LOOKING AT YOU"
			elseif char:GetAttribute("Exhausted") == true then
				seen.Text = "WINDED"
			elseif char:GetAttribute("Hush") == true then
				seen.Text = "hush..."
			else
				seen.Text = ""
			end
			local st = char:GetAttribute("Stamina")
			if type(st) == "number" then
				staminaBar.Visible = true
				staminaFill.Size = UDim2.new(math.max(0.02, st), -4, 1, -4)
				staminaFill.BackgroundColor3 = if char:GetAttribute("Exhausted") == true then RED else AMBER
			end
		end
	end
end)

-- events fired while this client was still loading went to whichever script listened first: ask again
Action:FireServer("hello")
