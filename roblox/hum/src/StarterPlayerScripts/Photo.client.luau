-- The camera. Raise it (right mouse / Q / the CAMERA button) to look through the viewfinder: the frame shows how
-- good the shot would be (PhotoRules, the same rules the server re-checks with). Snap (click / E / SNAP).
-- A good photo of a place logs it in your Logbook; catching an entity in frame logs a sighting.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local C = require(ReplicatedStorage:WaitForChild("HumConfig"))
local PhotoRules = require(ReplicatedStorage:WaitForChild("PhotoRules"))
local Sfx = require(ReplicatedStorage:WaitForChild("Sfx"))
local LevelData = require(ReplicatedStorage:WaitForChild("LevelData"))
local State = require(script.Parent:WaitForChild("ClientState"))
local Net = ReplicatedStorage:WaitForChild("Net")
local Action = Net:WaitForChild("Action") :: RemoteEvent
local Event = Net:WaitForChild("Event") :: RemoteEvent

local grid = State.grid

local gui = Instance.new("ScreenGui")
gui.Name = "Viewfinder"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.Code
local WHITE = Color3.fromRGB(245, 240, 225)

local frame = Instance.new("Frame")
frame.Name = "Frame"
frame.BackgroundTransparency = 1
frame.Size = UDim2.fromScale(1, 1)
frame.Visible = false
frame.Parent = gui

-- corner brackets
local function bracket(ax: number, ay: number)
	for _, horiz in { true, false } do
		local f = Instance.new("Frame")
		f.BackgroundColor3 = WHITE
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(ax, ay)
		f.Position = UDim2.new(ax, if ax == 0 then 40 else -40, ay, if ay == 0 then 40 else -40)
		f.Size = if horiz then UDim2.fromOffset(46, 3) else UDim2.fromOffset(3, 46)
		f.Parent = frame
	end
end
bracket(0, 0)
bracket(1, 0)
bracket(0, 1)
bracket(1, 1)
local cross = Instance.new("Frame")
cross.AnchorPoint = Vector2.new(0.5, 0.5)
cross.Position = UDim2.fromScale(0.5, 0.5)
cross.Size = UDim2.fromOffset(26, 26)
cross.BackgroundTransparency = 1
cross.Parent = frame
local ring = Instance.new("UIStroke")
ring.Color = WHITE
ring.Thickness = 2
ring.Parent = cross
Instance.new("UICorner", cross).CornerRadius = UDim.new(1, 0)

local function label(name: string, pos: UDim2, anchor: Vector2, size: number, align: Enum.TextXAlignment): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.AnchorPoint = anchor
	l.Position = pos
	l.Size = UDim2.fromOffset(420, size + 6)
	l.Font = FONT
	l.TextSize = size
	l.TextColor3 = WHITE
	l.TextStrokeTransparency = 0.6
	l.TextXAlignment = align
	l.Text = ""
	l.Parent = frame
	return l
end
local rec = label("Rec", UDim2.new(0, 60, 0, 52), Vector2.new(0, 0), 18, Enum.TextXAlignment.Left)
local stars = label("Stars", UDim2.new(0.5, 0, 1, -110), Vector2.new(0.5, 1), 34, Enum.TextXAlignment.Center)
local reason = label("Reason", UDim2.new(0.5, 0, 1, -82), Vector2.new(0.5, 1), 18, Enum.TextXAlignment.Center)
local count = label("Count", UDim2.new(1, -60, 0, 52), Vector2.new(1, 0), 18, Enum.TextXAlignment.Right)

local flash = Instance.new("Frame")
flash.BackgroundColor3 = Color3.new(1, 1, 1)
flash.BackgroundTransparency = 1
flash.Size = UDim2.fromScale(1, 1)
flash.ZIndex = 20
flash.Parent = gui

-------------------------------------------------------------------------------- result card
local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(1, 0.5)
card.Position = UDim2.new(1, 320, 0.42, 0)
card.Size = UDim2.fromOffset(250, 128)
card.BackgroundColor3 = Color3.fromRGB(242, 236, 220)
card.BorderSizePixel = 0
card.Rotation = 3
card.Parent = gui
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 4)
local cardTitle = Instance.new("TextLabel")
cardTitle.BackgroundTransparency = 1
cardTitle.Position = UDim2.fromOffset(12, 8)
cardTitle.Size = UDim2.new(1, -24, 0, 18)
cardTitle.Font = Enum.Font.GothamBold
cardTitle.TextSize = 13
cardTitle.TextColor3 = Color3.fromRGB(150, 40, 30)
cardTitle.TextXAlignment = Enum.TextXAlignment.Left
cardTitle.Parent = card
local cardName = cardTitle:Clone()
cardName.Position = UDim2.fromOffset(12, 28)
cardName.Size = UDim2.new(1, -24, 0, 44)
cardName.TextSize = 20
cardName.TextWrapped = true
cardName.TextYAlignment = Enum.TextYAlignment.Top
cardName.TextColor3 = Color3.fromRGB(30, 28, 24)
cardName.Font = Enum.Font.SpecialElite
cardName.Parent = card
local cardStars = cardTitle:Clone()
cardStars.Position = UDim2.fromOffset(12, 76)
cardStars.Size = UDim2.new(1, -24, 0, 26)
cardStars.TextSize = 24
cardStars.TextColor3 = Color3.fromRGB(200, 150, 30)
cardStars.Font = Enum.Font.GothamBold
cardStars.Parent = card
local cardFoot = cardTitle:Clone()
cardFoot.Position = UDim2.fromOffset(12, 104)
cardFoot.TextColor3 = Color3.fromRGB(90, 86, 76)
cardFoot.Font = Enum.Font.Gotham
cardFoot.TextSize = 12
cardFoot.Parent = card

local function starText(n: number): string
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

local cardTween: Tween? = nil
local function showCard(title: string, name: string, n: number?, foot: string)
	cardTitle.Text = title
	cardName.Text = name
	cardStars.Text = if n then starText(n) else ""
	cardFoot.Text = foot
	if cardTween then
		cardTween:Cancel()
	end
	card.Position = UDim2.new(1, 320, 0.42, 0)
	cardTween = TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(1, -24, 0.42, 0) })
	cardTween:Play()
	task.delay(3.6, function()
		if cardName.Text == name then
			TweenService:Create(card, TweenInfo.new(0.4), { Position = UDim2.new(1, 320, 0.42, 0) }):Play()
		end
	end)
end

-------------------------------------------------------------------------------- input
local lastShot = 0

local function setAim(on: boolean)
	if State.role ~= "survivor" then
		on = false
	end
	if State.aiming == on then
		return
	end
	State.set("aiming", on)
	frame.Visible = on
	Action:FireServer("aim", on)
	Sfx.play("Ui", if on then "CamUp" else "CamDown", nil, { volume = 0.35 })
	ContextActionService:SetTitle("Camera", if on then "LOWER" else "CAMERA")
	if on then
		ContextActionService:BindActionAtPriority("Snap", function(_, st)
			if st == Enum.UserInputState.Begin then
				_G.HumSnap()
			end
			return Enum.ContextActionResult.Sink
		end, true, 3000, Enum.UserInputType.MouseButton1, Enum.KeyCode.E, Enum.KeyCode.ButtonR2)
		ContextActionService:SetTitle("Snap", "SNAP")
		ContextActionService:SetPosition("Snap", UDim2.new(1, -110, 1, -260))
	else
		ContextActionService:UnbindAction("Snap")
	end
end

_G.HumSnap = function()
	if not State.aiming or os.clock() - lastShot < C.PHOTO_COOLDOWN then
		return
	end
	lastShot = os.clock()
	local cam = workspace.CurrentCamera
	local cf = cam.CFrame
	flash.BackgroundTransparency = 0.1
	TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
	Sfx.play("Ui", "Shutter", nil, { volume = 0.7 })
	Action:FireServer("photo", cf.Position.X, cf.Position.Y, cf.Position.Z, cf.LookVector.X, cf.LookVector.Y,
		cf.LookVector.Z, State.lightOn)
end

local function onCamera(_, st: Enum.UserInputState, input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		setAim(st == Enum.UserInputState.Begin)
	elseif st == Enum.UserInputState.Begin then
		setAim(not State.aiming)
	end
	return Enum.ContextActionResult.Sink
end
local function bindCamera(on: boolean)
	if on then
		ContextActionService:BindAction("Camera", onCamera, true, Enum.KeyCode.Q, Enum.UserInputType.MouseButton2,
			Enum.KeyCode.ButtonL2)
		ContextActionService:SetTitle("Camera", "CAMERA")
		ContextActionService:SetPosition("Camera", UDim2.new(1, -95, 1, -245))
	else
		setAim(false)
		ContextActionService:UnbindAction("Camera")
	end
end
bindCamera(true)

State.changed:Connect(function(k)
	if k == "role" then
		bindCamera(State.role == "survivor")
	end
end)
player.CharacterAdded:Connect(function()
	setAim(false)
end)

-------------------------------------------------------------------------------- results
Event.OnClientEvent:Connect(function(what: string, r: any)
	if what ~= "photo" then
		return
	end
	local total = #LevelData.places
	local book = State.logbook
	local found = 0
	if book then
		for _ in book.places do
			found += 1
		end
	end
	if r.entity then
		local def = C.ENTITIES[r.entity]
		showCard(if r.entityNew then "NEW ENTITY LOGGED" else "ENTITY SIGHTED", def and def.name or r.entity, nil,
			"It's in your Logbook now. Run.")
		Sfx.play("Ui", "Sting", nil, { volume = 0.5 })
	elseif r.place then
		local title = if r.isNew then "NEW PLACE" elseif r.improved then "BETTER SHOT" else "ALREADY LOGGED"
		showCard(title, r.name, r.stars, ("Logbook %d/%d   best %s"):format(found, total, starText(r.best or r.stars)))
		if r.isNew or r.improved then
			Sfx.play("Ui", "Logged", nil, { volume = 0.6 })
		end
	else
		showCard("NOTHING HERE", "Just carpet and walls.", 0, r.reason or "")
	end
end)

-------------------------------------------------------------------------------- live preview
local blink = 0
RunService.RenderStepped:Connect(function(dt)
	if not State.aiming then
		return
	end
	blink += dt
	local cam = workspace.CurrentCamera
	local cf = cam.CFrame
	local p, l = cf.Position, cf.LookVector
	local place, n, why = PhotoRules.best(grid, { x = p.X, y = p.Y, z = p.Z }, { x = l.X, y = l.Y, z = l.Z }, State.lightOn)
	stars.Text = starText(n)
	stars.TextColor3 = if n >= 3 then Color3.fromRGB(255, 214, 90) elseif n >= 1 then WHITE else Color3.fromRGB(150, 145, 130)
	reason.Text = why
	ring.Color = if place and n >= 2 then Color3.fromRGB(255, 214, 90) else WHITE
	rec.Text = (if math.floor(blink * 2) % 2 == 0 then "● " else "  ") .. "REC   " .. os.date("%H:%M")
	local book = State.logbook
	local found = 0
	if book then
		for _ in book.places do
			found += 1
		end
	end
	count.Text = ("LOG %d/%d"):format(found, #LevelData.places)
end)
