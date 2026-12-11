-- What's on your screen: the stamina bar, the LEAVE button in a cabinet, your heartbeat and a dark edge when it's
-- close (red when it can see you), and when it gets you, why: what it knew about you that you didn't know it knew.
-- The place's owner also gets a MIND button: where it thinks everyone is, where it's going and the route it expects
-- you to take, drawn into the world.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local C = require(RS:WaitForChild("PacerConfig"))
local Sfx = require(RS:WaitForChild("Sfx"))
local State = require(script.Parent:WaitForChild("ClientState"))
local net = RS:WaitForChild("PacerNet")
local DeathEv = net:WaitForChild("Death")
local MindEv = net:WaitForChild("Mind")
local LeaveEv = net:WaitForChild("Leave")

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "PacerHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local FONT = Enum.Font.SpecialElite
local INK = Color3.fromRGB(236, 222, 180)

local function frame(props: any): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = props.Parent or gui
	return f
end

local function label(props: any): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = INK
	l.TextWrapped = true
	for k, v in props do
		(l :: any)[k] = v
	end
	return l
end

-- ------------------------------------------------------------------------------------------------ the edges
-- four gradients darken the edges of the screen; they close in as it gets near
local edges = {}
for i, spec in {
	{ UDim2.new(1, 0, 0.5, 0), UDim2.new(0, 0, 0, 0), 90 },
	{ UDim2.new(1, 0, 0.5, 0), UDim2.new(0, 0, 0.5, 0), -90 },
	{ UDim2.new(0.5, 0, 1, 0), UDim2.new(0, 0, 0, 0), 0 },
	{ UDim2.new(0.5, 0, 1, 0), UDim2.new(0.5, 0, 0, 0), 180 },
} do
	local f = frame({ Size = spec[1], Position = spec[2], BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 1 })
	local g = Instance.new("UIGradient")
	g.Rotation = spec[3]
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.6, 1),
		NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	edges[i] = f
end

-- ------------------------------------------------------------------------------------------------ stamina
local barBack = frame({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0, 220, 0, 6),
	BackgroundColor3 = Color3.fromRGB(30, 26, 16), BackgroundTransparency = 0.4,
})
local bar = frame({ Parent = barBack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = INK })
Instance.new("UICorner").Parent = barBack
Instance.new("UICorner").Parent = bar

-- ------------------------------------------------------------------------------------------------ cabinets
local leave = Instance.new("TextButton")
leave.AnchorPoint = Vector2.new(0.5, 1)
leave.Position = UDim2.new(0.5, 0, 1, -60)
leave.Size = UDim2.new(0, 180, 0, 54)
leave.BackgroundColor3 = Color3.fromRGB(26, 22, 14)
leave.BackgroundTransparency = 0.25
leave.Font = FONT
leave.TextSize = 26
leave.TextColor3 = INK
leave.Text = "LEAVE"
leave.Visible = false
leave.Parent = gui
Instance.new("UICorner").Parent = leave
leave.Activated:Connect(function()
	LeaveEv:FireServer()
end)
local hint = label({
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -120), Size = UDim2.new(0, 400, 0, 24),
	TextSize = 16, TextTransparency = 0.3, Text = "Stay still. It can't see in. It can hear the door.", Visible = false,
	Parent = gui,
})

-- ------------------------------------------------------------------------------------------------ dying
local dead = frame({ Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
	ZIndex = 20, Visible = false })
local deadTitle = label({ Parent = dead, ZIndex = 21, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.2, 0),
	Size = UDim2.new(0.9, 0, 0, 60), TextSize = 46, TextColor3 = Color3.fromRGB(255, 190, 110), Text = "" })
local deadWhy = label({ Parent = dead, ZIndex = 21, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.2, 76),
	Size = UDim2.new(0.8, 0, 0, 70), TextSize = 24, Text = "" })
local deadFacts = label({ Parent = dead, ZIndex = 21, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.2, 170),
	Size = UDim2.new(0.7, 0, 0, 200), TextSize = 18, TextTransparency = 0.15, TextYAlignment = Enum.TextYAlignment.Top,
	Text = "" })

local function why(r: any): string
	local code = r and r.code
	if code == "habit" then
		return `You've hidden in that cabinet {r.n} times. It went straight to it.`
	elseif code == "door" then
		return "It heard the cabinet door close."
	elseif code == "cabinet" then
		return "It worked out where you'd gone, and opened the door."
	elseif code == "turn" then
		return `You always turn {r.dir}. It was already there.`
	elseif code == "cutoff" then
		return "It didn't follow you. It went round the other way and met you."
	elseif code == "stalk" then
		return "The footsteps had stopped. It was already looking for you."
	elseif code == "chase" then
		return `It caught you at {r.mph} mph. Nobody keeps pace.`
	end
	return "It found you."
end

local function facts(k: any): string
	local lines = {}
	if (k.caught or 0) > 1 then
		table.insert(lines, `It has caught you {k.caught} times now.`)
	end
	if (k.turns or 0) >= 4 then
		local side, p = "left", k.left
		if k.right > p then
			side, p = "right", k.right
		end
		if k.straight > p then
			table.insert(lines, `At a corner you keep going straight {k.straight}% of the time.`)
		else
			table.insert(lines, `At a corner you turn {side} {p}% of the time.`)
		end
	end
	if (k.firsts or 0) >= 2 then
		if k.hideFirst >= 50 then
			table.insert(lines, `When you hear it, you hide first {k.hideFirst}% of the time.`)
		else
			table.insert(lines, `When you hear it, you run first {100 - k.hideFirst}% of the time.`)
		end
	end
	if k.favHere then
		table.insert(lines, "That cabinet was your favourite. It knows that.")
	elseif (k.favN or 0) >= 2 then
		table.insert(lines, "It knows which cabinet you like best.")
	end
	if (k.sessions or 0) > 1 then
		table.insert(lines, `It remembers you from {k.sessions - 1} other visit{if k.sessions > 2 then "s" else ""}.`)
	end
	if #lines == 0 then
		table.insert(lines, "It's learning. Next time it'll know a little more.")
	end
	return table.concat(lines, "\n")
end

DeathEv.OnClientEvent:Connect(function(reason: any, knowledge: any)
	deadTitle.Text = "THE PACER"
	deadWhy.Text = why(reason)
	deadFacts.Text = facts(knowledge or {})
	dead.Visible = true
	dead.BackgroundTransparency = 1
	for _, l in { deadTitle, deadWhy, deadFacts } do
		l.TextTransparency = 1
	end
	task.delay(C.KILL_TIME - 0.4, function()
		TweenService:Create(dead, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
		task.wait(0.6)
		TweenService:Create(deadTitle, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
		task.wait(0.5)
		TweenService:Create(deadWhy, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
		task.wait(0.8)
		TweenService:Create(deadFacts, TweenInfo.new(1.6), { TextTransparency = 0.15 }):Play()
	end)
end)
player.CharacterAdded:Connect(function()
	if dead.Visible then
		TweenService:Create(dead, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
		for _, l in { deadTitle, deadWhy, deadFacts } do
			TweenService:Create(l, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
		end
		task.delay(1.6, function()
			dead.Visible = false
		end)
	end
end)

-- ------------------------------------------------------------------------------------------------ the owner's view
local isOwner = RunService:IsStudio() or game.CreatorId == player.UserId
local mindOn = false
local mindFolder: Folder? = nil
local tiles: { BasePart } = {}
local dots: { BasePart } = {}
local goalPart: BasePart? = nil
local mindText: TextLabel? = nil
local CELL = RS:GetAttribute("Cell") or C.CELL
local W = RS:GetAttribute("GridW") or 78

local function cellPos(i: number, y: number): Vector3
	local x, z = (i - 1) % W, (i - 1) // W
	return Vector3.new((x + 0.5) * CELL, y, (z + 0.5) * CELL)
end

local function mark(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.Transparency = 1
	p.Parent = mindFolder
	return p
end

if isOwner then
	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(1, 0)
	btn.Position = UDim2.new(1, -12, 0, 60)
	btn.Size = UDim2.new(0, 84, 0, 34)
	btn.BackgroundColor3 = Color3.fromRGB(26, 22, 14)
	btn.BackgroundTransparency = 0.3
	btn.Font = FONT
	btn.TextSize = 18
	btn.TextColor3 = INK
	btn.Text = "MIND"
	btn.Parent = gui
	Instance.new("UICorner").Parent = btn
	mindText = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 100), Size = UDim2.new(0, 260, 0, 90),
		TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, Text = "",
		Visible = false, Parent = gui })
	btn.Activated:Connect(function()
		mindOn = not mindOn
		btn.TextColor3 = if mindOn then Color3.fromRGB(255, 120, 90) else INK
		MindEv:FireServer(mindOn)
		if mindOn and not mindFolder then
			local f = Instance.new("Folder")
			f.Name = "PacerMind"
			f.Parent = workspace.CurrentCamera
			mindFolder = f
			for k = 1, 48 do
				tiles[k] = mark("Belief", Vector3.new(CELL - 0.3, 0.08, CELL - 0.3), Color3.fromRGB(255, 60, 40))
			end
			for k = 1, 40 do
				dots[k] = mark("Route", Vector3.new(0.7, 0.7, 0.7), Color3.fromRGB(80, 200, 255), Enum.PartType.Ball)
			end
			goalPart = mark("Goal", Vector3.new(0.6, 9, 0.6), Color3.fromRGB(255, 220, 90))
		end
		if mindFolder then
			mindFolder.Parent = if mindOn then workspace.CurrentCamera else nil
		end
		if mindText then
			mindText.Visible = mindOn
		end
	end)
	MindEv.OnClientEvent:Connect(function(snap: any)
		if not mindOn then
			return
		end
		local top = snap.top or {}
		local peak = if top[1] then math.max(top[1][2], 1e-3) else 1
		for k, p in tiles do
			local e = top[k]
			if e then
				p.Position = cellPos(e[1], 0.1)
				p.Transparency = 1 - math.clamp(0.15 + 0.7 * e[2] / peak, 0, 0.85)
			else
				p.Transparency = 1
			end
		end
		local route = snap.route or {}
		for k, p in dots do
			local i = route[k]
			if i then
				p.Position = cellPos(i, 1.2)
				p.Transparency = 0.2
			else
				p.Transparency = 1
			end
		end
		if goalPart then
			if snap.goal then
				goalPart.Position = cellPos(snap.goal, 4.5)
				goalPart.Transparency = 0.3
			else
				goalPart.Transparency = 1
			end
		end
		if mindText then
			local mass = if top[1] then math.floor(top[1][2] * 100 + 0.5) else 0
			mindText.Text = `{string.upper(snap.state or "")}{if (snap.stage or 0) > 0 then "  stage " .. snap.stage else ""}`
				.. `\nhunting: {snap.focusName or "nobody"}`
				.. `\nheading for: {snap.goalKind or "-"}`
				.. `\nsurest cell: {mass}%`
		end
	end)
end

-- ------------------------------------------------------------------------------------------------ every frame
local beat: Sound? = Sfx.loop("World", "Heartbeat", nil, { volume = 0 })
local pant: Sound? = Sfx.loop("World", "Panting", nil, { volume = 0 })
local seesAt = 0
local fear = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	-- stamina
	local f = State.stamina / C.STAMINA
	bar.Size = UDim2.new(f, 0, 1, 0)
	bar.BackgroundColor3 = if State.winded then Color3.fromRGB(190, 80, 60) else INK
	barBack.Visible = f < 0.999 or State.sprinting
	-- cabinets
	leave.Visible = State.hidden and not State.dead
	hint.Visible = leave.Visible
	-- can it see me? (a line from its bulb to my eyes, and I'm in front of it)
	if now >= seesAt then
		seesAt = now + 0.1
		local sees = false
		local bulb = State.bulbPos
		local cam = workspace.CurrentCamera
		if bulb and not State.hidden and not State.dead then
			local eye = cam.CFrame.Position
			local d = eye - bulb
			local fwd = Vector3.new(-math.sin(State.pacerLook), 0, -math.cos(State.pacerLook))
			local flat = Vector3.new(d.X, 0, d.Z)
			if flat.Magnitude < C.SIGHT and flat.Magnitude > 0.1 and fwd:Dot(flat.Unit) > math.cos(C.FOV + 0.3) then
				rayParams.FilterDescendantsInstances = { State.pacerModel, player.Character, cam } :: { Instance }
				sees = workspace:Raycast(bulb, d, rayParams) == nil
			end
		end
		State.pacerSees = sees
	end
	-- fear: how near it is, louder when it's coming for you and when it can see you
	local d = State.pacerDist
	local hunting = State.pacerState == "chase" or State.pacerState == "hunt"
	local want = math.clamp(1 - d / 80, 0, 1) * (if hunting then 1 else 0.55)
	if State.pacerSees then
		want = math.max(want, 0.55)
	end
	if State.dead then
		want = 0
	end
	fear += (want - fear) * math.min(1, dt * (if want > fear then 3 else 0.7))
	for _, e in edges do
		e.BackgroundColor3 = Color3.new(0, 0, 0):Lerp(Color3.fromRGB(70, 6, 0), if State.pacerSees then 1 else 0)
		e.BackgroundTransparency = 1 - math.clamp(0.25 + fear * 0.75, 0, 1)
	end
	if beat then
		beat.Volume = fear * 1.6
		beat.PlaybackSpeed = 0.85 + fear * 0.65
	end
	if pant then
		local p = if State.winded then 0.7 elseif State.stamina < 40 then 0.35 else 0
		pant.Volume += (p - pant.Volume) * math.min(1, dt * 2)
	end
end)
