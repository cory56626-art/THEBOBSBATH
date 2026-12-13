--!strict
-- Your weapons: the hotbar along the bottom (tap a slot, or press 1-9), and using what you hold.
--   On a phone: tap a dummy (or anywhere) to use the weapon there, or press the big USE button to use it where
--   you're looking. Hold USE (or the mouse) to keep firing.
--   The Grabber: tap a dummy to grab it by the bit you tapped; it hangs in front of you and swings as you turn the
--   camera. Tap again (or USE) to throw it where you tap; DROP (or Q) lets go.
-- The server decides what actually happens (Combat); this side turns you to face your target, plays your arm
-- swing, the shot and the recoil at once so it feels instant.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Weapons = require(RS:WaitForChild("Weapons"))
local Sfx = require(RS:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local State = require(script.Parent:WaitForChild("ClientState"))
local Arms = require(script.Parent:WaitForChild("Arms"))

local Net = RS:WaitForChild("Net")
local UseRemote = Net:WaitForChild("Use") :: RemoteEvent
local HoldRemote = Net:WaitForChild("Hold") :: UnreliableRemoteEvent
local FxRemote = Net:WaitForChild("Fx") :: RemoteEvent

local player = Players.LocalPlayer
local touch = UserInputService.TouchEnabled

local ORDER: { [string]: number } = {}
for i, w in Weapons.LIST do
	ORDER[w.id] = i
end

local MOVE: { [string]: string } = {
	fists = "jab",
	bat = "side",
	katana = "side",
	sledge = "overhead",
	pistol = "recoil",
	shotgun = "bigrecoil",
	rocket = "bigrecoil",
	grenade = "throw",
	gust = "push",
	medkit = "heal",
}

local sg, uiScale = Ui.screen("Hotbar", 2)

-------------------------------------------------------------------------------- state
local char: Model? = nil
local hum: Humanoid? = nil
local current: Tool? = nil
local currentW: any = nil
local nextUse = 0
local nextGrab = 0
local holding: { model: Model, part: BasePart }? = nil
local holdDist = 10
local held: { kind: string, t: number }? = nil -- the mouse or the USE button is being held down

local function dummyOf(inst: Instance?): Model?
	local m = inst and inst:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:GetAttribute("Dummy") then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-------------------------------------------------------------------------------- hotbar
local SLOT = 62
local hotbar = Ui.new("ScrollingFrame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -4),
	Size = UDim2.fromOffset(420, SLOT + 12),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.X,
	ScrollingDirection = Enum.ScrollingDirection.X,
	ScrollBarThickness = 0,
	ElasticBehavior = Enum.ElasticBehavior.Always,
}, sg)
local hbList = Ui.list(hotbar, Enum.FillDirection.Horizontal, 7, Enum.HorizontalAlignment.Center)
hbList.VerticalAlignment = Enum.VerticalAlignment.Center

local tip = Ui.title(sg, "", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -(SLOT + 22)),
	Size = UDim2.fromOffset(460, 40),
	TextSize = 16,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Bottom,
	TextTransparency = 1,
})
local tipStroke = tip:FindFirstChildOfClass("UIStroke") :: UIStroke
tipStroke.Transparency = 1
local tipToken = 0
local function showTip(text: string, secs: number?)
	tipToken += 1
	local my = tipToken
	tip.Text = text
	tip.TextTransparency = 0
	tipStroke.Transparency = 0
	Ui.pop(tip, 0.1)
	task.delay(secs or 2.6, function()
		if my == tipToken then
			Ui.tween(tip, 0.4, { TextTransparency = 1 })
			Ui.tween(tipStroke, 0.4, { Transparency = 1 })
		end
	end)
end

type Slot = { tool: Tool, button: TextButton, stroke: UIStroke, id: string, name: TextLabel }
local slots: { Slot } = {}

local function tools(): { Tool }
	local out = {}
	local seen: { [string]: boolean } = {}
	for _, where in { player:FindFirstChildOfClass("Backpack"), char } do
		if where then
			for _, t in where:GetChildren() do
				local id = t:GetAttribute("WeaponId")
				if t:IsA("Tool") and type(id) == "string" and ORDER[id] and not seen[id] then
					seen[id] = true
					table.insert(out, t)
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return ORDER[a:GetAttribute("WeaponId") :: string] < ORDER[b:GetAttribute("WeaponId") :: string]
	end)
	return out
end

local SLOT_ON = Ui.BLUE
local function paintSlots()
	for _, s in slots do
		local on = s.tool == current
		s.stroke.Color = if on then Ui.WHITE else Ui.INK
		s.stroke.Thickness = if on then 3 else 2.5
		s.button.BackgroundColor3 = if on then SLOT_ON else Ui.DARK
		s.button.BackgroundTransparency = if on then 0 else 0.08
		s.name.TextColor3 = if on then Ui.WHITE else Ui.GREY
	end
end

local function equip(tool: Tool?)
	if not hum then
		return
	end
	if not tool or tool == current then
		hum:UnequipTools()
		return
	end
	hum:EquipTool(tool)
end

local rebuildQueued = false
local function rebuild()
	rebuildQueued = false
	for _, s in slots do
		s.button:Destroy()
	end
	table.clear(slots)
	for i, tool in tools() do
		local id = tool:GetAttribute("WeaponId") :: string
		local w = Weapons.BY_ID[id]
		local b = Ui.button(hotbar, "", {
			Size = UDim2.fromOffset(SLOT, SLOT),
			BackgroundColor3 = Ui.DARK,
			LayoutOrder = i,
		}, function()
			equip(tool)
		end)
		local stroke = Ui.stroke(b, 2.5, Ui.INK)
		Ui.icon(id, b, { Size = UDim2.new(1, -8, 1, -14), Position = UDim2.fromOffset(4, 2) })
		local name = Ui.title(b, w.name, {
			TextSize = 11,
			TextColor3 = Ui.GREY,
			Size = UDim2.new(1, -4, 0, 12),
			Position = UDim2.new(0, 2, 1, -12),
			TextTruncate = Enum.TextTruncate.AtEnd,
			StrokeThickness = 1.5,
		})
		if not touch and i <= 9 then
			local key = Ui.new("Frame", {
				BackgroundColor3 = Ui.INK,
				BackgroundTransparency = 0.2,
				Size = UDim2.fromOffset(16, 16),
				Position = UDim2.fromOffset(-4, -4),
				ZIndex = 3,
			}, b)
			Ui.round(key)
			Ui.title(key, tostring(i), { TextSize = 11, TextColor3 = Ui.YELLOW, ZIndex = 3, StrokeThickness = 1 })
		end
		table.insert(slots, { tool = tool, button = b, stroke = stroke, id = id, name = name })
	end
	hotbar.Size = UDim2.fromOffset(math.min(#slots * (SLOT + 7) + 8, 7 * (SLOT + 7) + 8), SLOT + 12)
	paintSlots()
end
local function queueRebuild()
	if not rebuildQueued then
		rebuildQueued = true
		task.defer(rebuild)
	end
end

-------------------------------------------------------------------------------- the USE and DROP buttons (touch)
local useBtn = Ui.button(sg, "Use", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -150, 1, -120),
	Size = UDim2.fromOffset(84, 84),
	BackgroundColor3 = Ui.ORANGE,
	TextSize = 22,
	Visible = false,
})
Ui.round(useBtn)
Ui.stroke(useBtn, 3, Ui.INK)
local dropBtn = Ui.button(sg, "Drop", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -150, 1, -190),
	Size = UDim2.fromOffset(70, 40),
	BackgroundColor3 = Ui.PANEL2,
	TextSize = 17,
	Visible = false,
})

-- where USE aims (the middle of the screen, a little high): a small ring, on touch screens
local aimGui = Ui.new("ScreenGui", {
	Name = "Aim",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = 0,
}, player:WaitForChild("PlayerGui"))
local reticle = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.fromOffset(22, 22),
	Visible = false,
}, aimGui)
Ui.round(reticle)
Ui.stroke(reticle, 2, Color3.new(1, 1, 1), 0.25)
local reticleDot = Ui.new("Frame", {
	BackgroundColor3 = Color3.new(1, 1, 1),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(4, 4),
}, reticle)
Ui.round(reticleDot)
Ui.stroke(reticleDot, 1, Ui.INK, 0.4)

-- sit the USE button just up and left of Roblox's jump button, wherever that is on this screen
local function placeButtons()
	local pg = player:FindFirstChild("PlayerGui")
	local tg = pg and pg:FindFirstChild("TouchGui")
	local jump = tg and tg:FindFirstChild("JumpButton", true) :: GuiObject?
	if jump and jump.AbsoluteSize.X > 0 then
		local sc = uiScale.Scale
		local origin = sg.AbsolutePosition
		local c = (jump.AbsolutePosition + jump.AbsoluteSize / 2 - origin) / sc
		local r = jump.AbsoluteSize.X / sc
		useBtn.Position = UDim2.fromOffset(c.X - r * 0.95, c.Y - r * 0.6)
		-- up and to the left of USE, clear of the dummy card above it
		dropBtn.Position = UDim2.fromOffset(c.X - r * 0.95 - 72, c.Y - r * 0.6 - 46)
	end
end
task.spawn(function()
	while true do
		placeButtons()
		task.wait(2)
	end
end)

local function updateButtons()
	useBtn.Visible = touch and currentW ~= nil
	dropBtn.Visible = holding ~= nil
	reticle.Visible = touch and currentW ~= nil and holding == nil
	local color = Ui.ORANGE
	if holding then
		useBtn.Text = "Throw"
		useBtn.TextSize = 19
		color = Ui.RED
	else
		local kind = currentW and currentW.kind
		useBtn.Text = if kind == "grab" then "Grab" elseif kind == "heal" then "Heal" else "Use"
		useBtn.TextSize = 22
		color = if kind == "grab" then Ui.BLUE elseif kind == "heal" then Ui.GREEN else Ui.ORANGE
	end
	useBtn.BackgroundColor3 = color
end

-------------------------------------------------------------------------------- aiming
local function camera(): Camera
	return workspace.CurrentCamera
end

local function rayParams(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local ex: { Instance } = {}
	if char then
		table.insert(ex, char)
	end
	for _, name in { "Fx", "ClientFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(ex, f)
		end
	end
	p.FilterDescendantsInstances = ex
	return p
end

local function cast(ray: Ray): (Vector3, Instance?)
	local r = workspace:Raycast(ray.Origin, ray.Direction * 700, rayParams())
	if r then
		return r.Position, r.Instance
	end
	return ray.Origin + ray.Direction * 700, nil
end

-- where the screen centre points (the USE button aims there)
local function centreRay(): Ray
	local v = camera().ViewportSize
	return camera():ViewportPointToRay(v.X / 2, v.Y * 0.45)
end

local function headPos(): Vector3?
	local h = char and char:FindFirstChild("Head") :: BasePart?
	return h and h.Position
end

local function face(target: Vector3)
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local flat = Vector3.new(target.X - hrp.Position.X, 0, target.Z - hrp.Position.Z)
	if flat.Magnitude > 0.5 then
		hrp.CFrame = CFrame.lookAt(hrp.Position, hrp.Position + flat)
	end
end

-- the dummy nearest a point, for the HUD card
local function nearestDummy(pos: Vector3, within: number): Model?
	local folder = workspace:FindFirstChild("Dummies")
	if not folder then
		return nil
	end
	local best, bd = nil, within
	for _, m in folder:GetChildren() do
		local p = m:IsA("Model") and m.PrimaryPart
		if p then
			local d = (p.Position - pos).Magnitude
			if d < bd then
				best, bd = m, d
			end
		end
	end
	return best
end

-------------------------------------------------------------------------------- using it
local lastGrabHint = 0

local function muzzleOf(): Attachment?
	local t = current
	local h = t and t:FindFirstChild("Handle")
	local m = h and h:FindFirstChild("Muzzle")
	return if m and m:IsA("Attachment") then m else nil
end

local function localShot(w: any)
	local m = muzzleOf()
	if m then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 200, 120)
		light.Range = 12
		light.Brightness = 6
		light.Parent = m
		local flash = Instance.new("ParticleEmitter")
		flash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		flash.Color = ColorSequence.new(Color3.fromRGB(255, 210, 120))
		flash.LightEmission = 1
		flash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
		flash.Lifetime = NumberRange.new(0.05, 0.08)
		flash.Speed = NumberRange.new(8, 14)
		flash.SpreadAngle = Vector2.new(12, 12)
		flash.EmissionDirection = Enum.NormalId.Front
		flash.Rate = 0
		flash.Parent = m
		flash:Emit(if w.id == "shotgun" then 10 else 5)
		task.delay(0.06, function()
			light:Destroy()
		end)
		task.delay(0.3, function()
			flash:Destroy()
		end)
	end
	local parent: Instance? = if m then m else (char and char:FindFirstChild("Head"))
	if w.id == "pistol" then
		Sfx.any("Guns", { "Pistol1", "Pistol2", "Pistol3" }, parent, { volume = 0.9, pitch = 0.95 + math.random() * 0.1, range = 300 })
		State.shake(0.25)
	elseif w.id == "shotgun" then
		Sfx.any("Guns", { "Shotgun", "Shotgun2" }, parent, { volume = 1, pitch = 0.95 + math.random() * 0.08, range = 300 })
		State.shake(0.6)
	elseif w.id == "rocket" then
		Sfx.play("Guns", "Rocket", parent, { volume = 1, range = 250 })
		State.shake(0.5)
	end
end

-- for the flight recorder: what each use aimed at (the first few as lines, the rest as counters)
local noted = 0
local function note(w: any, target: Vector3, part: Instance?, d: Model?)
	local cc = _G.ClientCount
	if type(cc) == "function" then
		cc("use." .. w.id)
		cc(if d then "aim.dummy" elseif part then "aim.world" else "aim.sky")
	end
	local log = _G.ClientLog
	if noted < 10 and type(log) == "function" then
		noted += 1
		local head = headPos()
		log(("used %s on %s%s, %.1f studs away (reach %d)"):format(w.id, if d then d.Name .. " " else "",
			if part then part.Name else "the sky", if head then (target - head).Magnitude else -1, w.range or 0))
	end
end

local function use(target: Vector3, part: Instance?)
	local w = currentW
	if not w or not hum or hum.Health <= 0 then
		return
	end
	local now = os.clock()
	local d = dummyOf(part)
	if w.kind == "grab" then
		if now < nextGrab then
			return
		end
		if holding then
			nextGrab = now + 0.3
			face(target)
			UseRemote:FireServer({ w = w.id, target = target })
			Arms.play(char, "push")
			return
		end
		if not d then
			-- a near miss still grabs the dummy right there (the server holds it by the nearest body part)
			d = nearestDummy(target, 4)
		end
		if not d then
			if now - lastGrabHint > 3 then
				lastGrabHint = now
				showTip("Tap a dummy to grab it")
			end
			return
		end
		local head = headPos()
		if head and (target - head).Magnitude > w.range then
			showTip("Too far away: get closer")
			return
		end
		nextGrab = now + 0.3
		note(w, target, part, d)
		holdDist = if head then math.clamp((target - head).Magnitude, 7, 16) else 10
		UseRemote:FireServer({ w = w.id, target = target, part = part })
		State.setFocus(d)
		return
	end
	if now < nextUse then
		return
	end
	nextUse = now + w.cooldown
	note(w, target, part, d)
	face(target)
	UseRemote:FireServer({ w = w.id, target = target, part = part })
	local move = MOVE[w.id]
	if move then
		Arms.play(char, move)
	end
	if w.kind == "gun" or w.kind == "rocket" then
		localShot(w)
	elseif w.kind == "melee" or w.kind == "throw" or w.kind == "gust" then
		Sfx.any("Hits", { "Whoosh1", "Whoosh2", "Whoosh3" }, char and char:FindFirstChild("HumanoidRootPart"), {
			volume = if w.id == "fists" then 0.3 else 0.5,
			pitch = if w.id == "sledge" then 0.75 elseif w.id == "fists" then 1.3 else 1,
		})
	end
	local focus = d or nearestDummy(target, if w.kind == "melee" then 9 else 4)
	if focus then
		State.setFocus(focus)
	end
end

-- a tap or click at a point on the screen
local function useAtScreen(pos: Vector2)
	local target, part = cast(camera():ScreenPointToRay(pos.X, pos.Y))
	if not currentW then
		local cc = _G.ClientCount
		if type(cc) == "function" then
			cc("tap.noweapon")
		end
		local d = dummyOf(part)
		if d then
			State.setFocus(d)
		end
		return
	end
	use(target, part)
end

-- the USE button, or holding the mouse down: aim through the middle of the screen
local function useAtCentre()
	if not currentW then
		return
	end
	local target, part = cast(centreRay())
	local head = headPos()
	if currentW.kind == "melee" or currentW.kind == "heal" then
		-- close work: whatever is just in front of you
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (not head or (target - head).Magnitude > currentW.range + 3) then
			local look = camera().CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = if flat.Magnitude > 0.01 then flat.Unit else hrp.CFrame.LookVector
			target = hrp.Position + flat * math.min(4, currentW.range * 0.7)
			part = nil
		end
	end
	use(target, part)
end

local function drop()
	if holding and currentW then
		UseRemote:FireServer({ w = "grabber", a = "drop" })
	end
end

useBtn.MouseButton1Down:Connect(function()
	held = { kind = "button", t = os.clock() }
	useAtCentre()
end)
useBtn.MouseButton1Up:Connect(function()
	held = nil
end)
useBtn.MouseLeave:Connect(function()
	if held and held.kind == "button" then
		held = nil
	end
end)
dropBtn.Activated:Connect(drop)

-------------------------------------------------------------------------------- input
local taps: { [InputObject]: { at: Vector2, t: number } } = {}
local KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
}

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 then
		held = { kind = "mouse", t = os.clock() }
		useAtScreen(Vector2.new(input.Position.X, input.Position.Y))
	elseif t == Enum.UserInputType.Touch then
		taps[input] = { at = Vector2.new(input.Position.X, input.Position.Y), t = os.clock() }
	elseif t == Enum.UserInputType.Keyboard then
		local n = KEYS[input.KeyCode]
		if n then
			local s = slots[n]
			if s then
				equip(s.tool)
			end
		elseif input.KeyCode == Enum.KeyCode.Q then
			drop()
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 then
		if held and held.kind == "mouse" then
			held = nil
		end
	elseif t == Enum.UserInputType.Touch then
		local tap = taps[input]
		taps[input] = nil
		if tap then
			local now = Vector2.new(input.Position.X, input.Position.Y)
			-- a tap, not a drag to turn the camera
			if (now - tap.at).Magnitude < 16 and os.clock() - tap.t < 0.4 then
				useAtScreen(now)
			end
		end
	end
end)

-------------------------------------------------------------------------------- the grab
FxRemote.OnClientEvent:Connect(function(kind: string, info: any)
	if type(info) ~= "table" or info.player ~= player then
		return
	end
	if kind == "grab" and info.model and info.part then
		holding = { model = info.model, part = info.part }
		Sfx.play("World", "Grab", nil, { volume = 0.5 })
		if not touch then
			showTip("Click to throw it  ·  Q to drop it", 4)
		else
			showTip("Turn the camera to swing it. Throw to fling it.", 4)
		end
		updateButtons()
	elseif kind == "drop" or kind == "fling" then
		holding = nil
		updateButtons()
	end
end)

local holdAcc = 0
RunService.Heartbeat:Connect(function(dt)
	-- keep firing while held down
	if held and currentW and currentW.kind ~= "grab" and currentW.kind ~= "heal" and os.clock() - held.t > 0.18 then
		if os.clock() >= nextUse then
			if held.kind == "button" then
				useAtCentre()
			else
				local m = UserInputService:GetMouseLocation()
				local target, part = cast(camera():ViewportPointToRay(m.X, m.Y))
				use(target, part)
			end
		end
	end
	-- where the Grabber is pulling: in front of you, along the camera's line, at the distance you grabbed it
	if holding then
		holdAcc += dt
		if holdAcc >= 1 / 20 then
			holdAcc = 0
			local head = headPos()
			if head then
				local cam = camera().CFrame
				local along = (head - cam.Position):Dot(cam.LookVector)
				local p = cam.Position + cam.LookVector * (math.max(along, 0) + holdDist) + Vector3.new(0, 1.5, 0)
				HoldRemote:FireServer(p)
			end
		end
	end
end)

-------------------------------------------------------------------------------- character
local function onTool(tool: Instance, added: boolean)
	if not tool:IsA("Tool") then
		return
	end
	if added then
		current = tool
		local id = tool:GetAttribute("WeaponId")
		currentW = if type(id) == "string" then Weapons.BY_ID[id] else nil
		if currentW then
			showTip(currentW.name .. ": " .. currentW.blurb)
			Sfx.play("Ui", "Click", nil, { volume = 0.35, pitch = 0.8 })
		end
	elseif tool == current then
		current = nil
		currentW = nil
		if holding then
			holding = nil
		end
	end
	paintSlots()
	updateButtons()
	queueRebuild()
end

local function onCharacter(c: Model)
	char = c
	hum = c:WaitForChild("Humanoid", 10) :: Humanoid?
	current, currentW, holding = nil, nil, nil
	c.ChildAdded:Connect(function(t)
		onTool(t, true)
	end)
	c.ChildRemoved:Connect(function(t)
		onTool(t, false)
	end)
	for _, t in c:GetChildren() do
		onTool(t, true)
	end
	local bp = player:WaitForChild("Backpack", 10)
	if bp then
		bp.ChildAdded:Connect(queueRebuild)
		bp.ChildRemoved:Connect(queueRebuild)
	end
	queueRebuild()
	updateButtons()
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- the first time: point at the hotbar
task.spawn(function()
	task.wait(4)
	if not current then
		showTip(if touch then "Pick a weapon below, then tap a dummy" else "Pick a weapon (1-9), then click a dummy", 5)
	end
end)
