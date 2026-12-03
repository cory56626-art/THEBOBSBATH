-- Raise a Larry client: draws and animates Larry, tap him for money (squish, coins, combos), care bars, Larry Mart,
-- petting, feeding, cleaning, music and sounds, and the things that happen when he's neglected... or at night.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
local Rig = require(ReplicatedStorage:WaitForChild("LarryRig"))
local Bank = require(ReplicatedStorage:WaitForChild("LarrySoundBank"))
local remotes = ReplicatedStorage:WaitForChild("LarryRemotes")
local R: { [string]: RemoteEvent } = {}
for _, n in { "Click", "Pet", "Feed", "Buy", "Clean", "Scoop", "Door", "ReadNote", "Notify", "Fx" } do
	R[n] = remotes:WaitForChild(n) :: RemoteEvent
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local state = workspace:WaitForChild("LarryState")
local world = workspace:WaitForChild("World")

local function now(): number
	return workspace:GetServerTimeNow()
end
local function myHrp(): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end

---------------------------------------------------------------- sounds and music
local function makeSound(name: string, volume: number, parent: Instance): Sound?
	local r = Bank.Regions[name]
	if not r then
		return nil
	end
	local snd = Instance.new("Sound")
	snd.SoundId = Bank.Ids[r[3] or 1]
	snd.PlaybackRegionsEnabled = true
	snd.PlaybackRegion = NumberRange.new(r[1], r[2])
	snd.Volume = volume
	snd.Parent = parent
	return snd
end

local function playSound(name: string, volume: number?, pitch: number?, at: Vector3?)
	local r = Bank.Regions[name]
	if not r then
		return
	end
	local holder: Instance = camera
	if at then
		local att = Instance.new("Attachment")
		att.WorldPosition = at
		att.Parent = workspace.Terrain
		holder = att
		Debris:AddItem(att, r[2] - r[1] + 1)
	end
	local snd = makeSound(name, volume or 0.7, holder) :: Sound
	snd.PlaybackSpeed = pitch or (0.95 + math.random() * 0.1)
	if at then
		snd.RollOffMinDistance = 15
		snd.RollOffMaxDistance = 120
	end
	snd:Play()
	Debris:AddItem(snd, (r[2] - r[1]) / snd.PlaybackSpeed + 0.5)
end

local function loopSound(name: string, volume: number, parent: Instance): Sound?
	local r = Bank.Regions[name]
	local snd = makeSound(name, volume, parent)
	if not snd or not r then
		return nil
	end
	snd.Looped = true
	snd.LoopRegion = NumberRange.new(r[1], r[2])
	snd:Play()
	return snd
end

local music = loopSound("Music", 0.32, camera)
local creepyMusic = loopSound("Drone", 0, camera)
local purrLoop = nil :: Sound?

---------------------------------------------------------------- UI helpers
local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, val in props do
		(o :: any)[k] = val
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local function corner(o: Instance, r: number?)
	new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, o)
end
local function stroke(o: Instance, color: Color3, thickness: number?)
	new("UIStroke", { Color = color, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(40, 30, 50)
local CREAM = Color3.fromRGB(255, 246, 230)
local PINK = Color3.fromRGB(255, 120, 160)
local GOLD = Color3.fromRGB(255, 205, 60)
local FONT = Enum.Font.FredokaOne

local gui = new("ScreenGui", { Name = "LarryHud", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	IgnoreGuiInset = false }, player:WaitForChild("PlayerGui"))

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local base = { BackgroundTransparency = 1, Font = FONT, TextColor3 = WHITE, TextSize = 18, TextStrokeTransparency = 0.5,
		TextStrokeColor3 = INK }
	for k, val in props do
		base[k] = val
	end
	return new("TextLabel", base, parent)
end
local function button(parent: Instance, text: string, color: Color3, size: UDim2): TextButton
	local b = new("TextButton", { Size = size, BackgroundColor3 = color, AutoButtonColor = true, Font = FONT, Text = text,
		TextColor3 = WHITE, TextScaled = true, TextStrokeTransparency = 0.4, TextStrokeColor3 = INK }, parent)
	corner(b, 14)
	stroke(b, INK, 3)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8) }, b)
	return b
end
local function pop(o: GuiObject)
	local s = o:FindFirstChildOfClass("UIScale") or new("UIScale", {}, o)
	s.Scale = 1.18
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

---------------------------------------------------------------- money
local moneyFrame = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(230, 52),
	BackgroundColor3 = Color3.fromRGB(70, 200, 110) }, gui)
corner(moneyFrame, 16)
stroke(moneyFrame, INK, 3)
local moneyLbl = label(moneyFrame, { Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "$0" })
new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, moneyFrame)
local shownMoney = player:GetAttribute("Money") or 0
local targetMoney = shownMoney
player:GetAttributeChangedSignal("Money"):Connect(function()
	local m = player:GetAttribute("Money") or 0
	if m > targetMoney then
		pop(moneyFrame)
	end
	targetMoney = m
end)

---------------------------------------------------------------- care bars
local bars = new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(200, 128), BackgroundColor3 = CREAM,
	BackgroundTransparency = 0.05 }, gui)
corner(bars, 16)
stroke(bars, INK, 3)
local moodLbl = label(bars, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 26), TextColor3 = INK,
	TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19, Text = "😺 Larry is Happy" })
local barFills: { [string]: Frame } = {}
for i, info in { { "Hunger", "🍗", Color3.fromRGB(255, 150, 60) }, { "Clean", "🧼", Color3.fromRGB(80, 170, 255) },
	{ "Happy", "💗", PINK } } do
	local y = 6 + i * 30
	label(bars, { Position = UDim2.fromOffset(8, y), Size = UDim2.fromOffset(26, 24), Text = info[2], TextSize = 20,
		TextStrokeTransparency = 1 })
	local back = new("Frame", { Position = UDim2.fromOffset(38, y + 4), Size = UDim2.new(1, -50, 0, 16),
		BackgroundColor3 = Color3.fromRGB(220, 210, 200) }, bars)
	corner(back, 8)
	local fill = new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = info[3] }, back)
	corner(fill, 8)
	barFills[info[1]] = fill
end

---------------------------------------------------------------- toasts
local toastHolder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 66),
	Size = UDim2.fromOffset(420, 140), BackgroundTransparency = 1 }, gui)
new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder }, toastHolder)
local toastN = 0
local function toast(text: string, color: Color3?)
	toastN += 1
	local t = label(toastHolder, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, Text = text,
		TextSize = 18, BackgroundTransparency = 0.1, BackgroundColor3 = color or Color3.fromRGB(60, 50, 80), LayoutOrder = toastN })
	corner(t, 12)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10) }, t)
	pop(t)
	local list = {}
	for _, c in toastHolder:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #list - 3 do
		list[i]:Destroy()
	end
	task.delay(4, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
			Debris:AddItem(t, 0.45)
		end
	end)
end
local SOUND_FOR = { Error = "Tap", Buy = "Cash", Meow = "Meow1", Hiss = "Hiss", Scratch = "Scratch", Drone = "Sting" }
R.Notify.OnClientEvent:Connect(function(text, sound)
	toast(text, if sound == "Error" then Color3.fromRGB(190, 70, 80) elseif sound == "Buy" then Color3.fromRGB(60, 160, 90)
		elseif sound == "Drone" or sound == "Scratch" then Color3.fromRGB(70, 20, 30) else nil)
	if sound and SOUND_FOR[sound] then
		playSound(SOUND_FOR[sound], 0.6)
	end
end)

---------------------------------------------------------------- Larry: the visual
local larryFolder = Instance.new("Folder")
larryFolder.Name = "LarryVisual"
larryFolder.Parent = workspace
local rig = Rig.build(larryFolder)
local pose = Rig.defaultState()
local target = Rig.defaultState()
local rootPos = state:GetAttribute("Pos") or Vector3.zero
local rootYaw = state:GetAttribute("Yaw") or 0
local squish, squishVel = 0, 0
local nextBlink = 2
local nextMeow = 8
local creepyTurn = 0

local function angleDiff(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

local function larryTargetPos(t: number): (Vector3, boolean)
	local from = state:GetAttribute("From") or rootPos
	local to = state:GetAttribute("To") or rootPos
	if not state:GetAttribute("Moving") then
		return state:GetAttribute("Pos") or rootPos, false
	end
	local dist = (to - from).Magnitude
	if dist < 0.01 then
		return to, false
	end
	local f = math.clamp((t - (state:GetAttribute("MoveStart") or t)) * (state:GetAttribute("Speed") or 7) / dist, 0, 1)
	return from:Lerp(to, f), f < 1
end

-- what each of Larry's actions looks like (smoothly blended)
local function poseFor(action: string, t: number)
	local tg = Rig.defaultState()
	tg.collar = target.collar
	tg.glow = 0
	if action == "walk" or action == "run" or action == "zoom" then
		tg.walk = 1
		tg.tailUp = 1
		tg.earsBack = if action == "zoom" then 0.7 else 0
	elseif action == "sit" or action == "zoompause" then
		tg.sit = 1
		tg.tailUp = 0
	elseif action == "loaf" or action == "perch" then
		tg.loaf = 1
		tg.tailUp = 0
		tg.eyesOpen = 0.75
	elseif action == "sleep" then
		tg.loaf = 1
		tg.tailUp = 0
		tg.eyesOpen = 0
		tg.headDown = 0.35
	elseif action == "eat" then
		tg.headDown = 1
		tg.tailUp = 0.6
		tg.headPitch = math.sin(t * 9) * 0.12
	elseif action == "groom" then
		tg.sit = 1
		tg.tailUp = 0
		tg.paw = 0.75 + math.sin(t * 7) * 0.2
		tg.headRoll = 0.3
		tg.headDown = 0.25
		tg.eyesOpen = 0.3
	elseif action == "play" then
		tg.loaf = 0.4 + math.sin(t * 5) * 0.3
		tg.paw = math.max(0, math.sin(t * 6))
		tg.tailUp = 0.6
		tg.earsBack = 0.3
	elseif action == "knock" then
		tg.paw = math.max(0, math.sin(t * 5))
		tg.tailUp = 1
	elseif action == "scratch" then
		tg.paw = 0.5 + math.sin(t * 14) * 0.5
		tg.arch = 0.25
		tg.tailUp = 1
	elseif action == "stare" then
		tg.sit = 1
		tg.tailUp = 0
		tg.eyesOpen = 1
		tg.slit = 0.6
		tg.headPitch = 0.15
	elseif action == "demand" then
		tg.sit = 1
		tg.tailUp = 1
		tg.headPitch = 0.3
		tg.mouth = math.max(0, math.sin(t * 3.2)) ^ 2
	elseif action == "purr" then
		tg.sit = 1
		tg.tailUp = 0.5
		tg.eyesOpen = 0.2
		tg.headRoll = 0.25
	elseif action == "hiss" then
		tg.arch = 1
		tg.earsBack = 1
		tg.mouth = 1
		tg.tailPuff = 1
		tg.slit = 1
	elseif action == "startle" then
		tg.arch = 0.7
		tg.earsBack = 0.8
		tg.slit = 1
		tg.tailPuff = 0.6
	elseif action == "litter" then
		tg.sit = 0.7
		tg.tailUp = 1
		tg.eyesOpen = 0.55
		tg.headPitch = 0.2
	elseif action == "creepy" then
		tg.sit = 1
		tg.tailUp = 0
		tg.glow = 1
		tg.slit = 1
		tg.eyesOpen = 1
	end
	return tg
end

local BLEND = { "walk", "sit", "loaf", "arch", "earsBack", "eyesOpen", "mouth", "headYaw", "headPitch", "headRoll", "headDown",
	"paw", "tailUp", "tailPuff", "glow", "slit" }

local function collarLevel(): number
	local owned = state:GetAttribute("Owned") or ""
	if string.find(owned, "GoldCollar") then
		return 2
	elseif string.find(owned, "RedCollar") then
		return 1
	end
	return 0
end

local function stepLarry(dt: number)
	local t = now()
	local action = state:GetAttribute("Action") or "sit"
	local goal, moving = larryTargetPos(t)
	-- glide toward where the server says he is
	if (goal - rootPos).Magnitude > 12 then
		rootPos = goal
	else
		rootPos = rootPos:Lerp(goal, math.min(1, dt * 12))
	end
	local yawGoal = state:GetAttribute("Yaw") or rootYaw
	if moving then
		local to = state:GetAttribute("To") or goal
		local d = Vector3.new(to.X - rootPos.X, 0, to.Z - rootPos.Z)
		if d.Magnitude > 0.3 then
			yawGoal = math.atan2(-d.X, -d.Z)
		end
	end
	rootYaw += angleDiff(rootYaw, yawGoal) * math.min(1, dt * 8)
	-- pose
	target = poseFor(if moving then action else action, t)
	target.collar = collarLevel()
	local speed = if moving then (state:GetAttribute("Speed") or 7) else 0
	pose.phase += dt * speed * 1.35
	pose.t = t
	-- look at the player
	local hrp = myHrp()
	local root = CFrame.new(rootPos) * CFrame.Angles(0, rootYaw, 0)
	if hrp and action ~= "sleep" and action ~= "eat" and action ~= "groom" then
		local rel = root:PointToObjectSpace(hrp.Position + Vector3.new(0, 1.5, 0))
		local yaw = math.atan2(-rel.X, -rel.Z)
		local maxYaw = if action == "creepy" then math.pi * 0.95 else 1.1
		if action == "creepy" then
			-- he slowly turns his head all the way around to look at you
			creepyTurn = math.min(1, creepyTurn + dt * 0.15)
			target.headYaw = math.clamp(yaw, -maxYaw, maxYaw) * creepyTurn
		elseif math.abs(yaw) < 1.9 and rel.Magnitude < 45 then
			target.headYaw = math.clamp(yaw, -maxYaw, maxYaw)
			target.headPitch += math.clamp(math.atan2(rel.Y - 3, math.sqrt(rel.X ^ 2 + rel.Z ^ 2)) * 0.6, -0.3, 0.5)
		end
	end
	if action ~= "creepy" then
		creepyTurn = 0
	end
	-- blink
	if t > nextBlink then
		nextBlink = t + 2.5 + math.random() * 4
	end
	if t > nextBlink - 0.13 and target.eyesOpen > 0.5 then
		target.eyesOpen = 0.05
	end
	for _, k in BLEND do
		pose[k] += ((target :: any)[k] - (pose :: any)[k]) * math.min(1, dt * 9)
	end
	pose.walk = target.walk * math.clamp(speed / 7, 0, 1.4) + (pose.walk - target.walk) * 0
	pose.collar = target.collar
	-- squash and stretch spring
	squishVel += (-squish * 220 - squishVel * 14) * dt
	squish += squishVel * dt
	pose.squish = squish
	local out = Rig.pose(rig, root, pose)
	Rig.apply(rig, out)
	-- random meows
	if t > nextMeow and not moving then
		nextMeow = t + 14 + math.random() * 26
		if action ~= "sleep" and action ~= "creepy" then
			playSound(if math.random() < 0.5 then "Mrrp" else "Meow2", 0.55, 0.9 + math.random() * 0.25, rootPos + Vector3.new(0, 3, 0))
		end
	end
end

---------------------------------------------------------------- tapping Larry: money!
local coinFolder = Instance.new("Folder")
coinFolder.Name = "Coins"
coinFolder.Parent = workspace
local combo, lastClickT = 0, -100
local comboLbl = label(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.78, 0.32), Size = UDim2.fromOffset(220, 60),
	TextScaled = true, TextColor3 = GOLD, Text = "", Rotation = -8 })
local clickTimes: { number } = {}

local function floatText(at: Vector3, text: string, color: Color3, size: number?)
	local att = Instance.new("Attachment")
	att.WorldPosition = at
	att.Parent = workspace.Terrain
	local g = new("BillboardGui", { Size = UDim2.fromOffset(140, 50), AlwaysOnTop = true, MaxDistance = 200,
		StudsOffset = Vector3.new(math.random() * 2 - 1, 0, 0) }, att)
	local l = label(g, { Size = UDim2.fromScale(1, 1), Text = text, TextScaled = true, TextColor3 = color, TextStrokeTransparency = 0,
		Rotation = math.random(-12, 12) })
	local sc = new("UIScale", { Scale = (size or 1) * 0.4 }, l)
	TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = size or 1 }):Play()
	TweenService:Create(g, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffset = g.StudsOffset + Vector3.new(0, 4.5, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.6),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(att, 1.3)
end

local function burst(at: Vector3, color: Color3, count: number, speed: number?)
	local att = Instance.new("Attachment")
	att.WorldPosition = at
	att.Parent = workspace.Terrain
	local pe = new("ParticleEmitter", { Color = ColorSequence.new(color), LightEmission = 0.4, Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new((speed or 10) * 0.6, speed or 10), SpreadAngle = Vector2.new(180, 180), Rate = 0, Drag = 3,
		Acceleration = Vector3.new(0, -20, 0), Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new(0) }, att)
	pe:Emit(count)
	Debris:AddItem(att, 1.5)
end

-- little gold coins that pop out of Larry and bounce on the floor
local function coins(at: Vector3, n: number)
	for _ = 1, n do
		local c = new("Part", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.6, 0.6), Color = GOLD,
			Material = Enum.Material.Metal, CanCollide = true, CanQuery = false, CanTouch = false, Massless = true,
			CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0) }, coinFolder)
		c.AssemblyLinearVelocity = Vector3.new(math.random() * 16 - 8, 18 + math.random() * 8, math.random() * 16 - 8)
		c.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, 0)
		task.delay(0.9, function()
			if c.Parent then
				TweenService:Create(c, TweenInfo.new(0.3), { Transparency = 1, Size = Vector3.new(0.05, 0.1, 0.1) }):Play()
			end
		end)
		Debris:AddItem(c, 1.25)
	end
end

local function clickLarry(at: Vector3)
	local t = os.clock()
	for i = #clickTimes, 1, -1 do
		if t - clickTimes[i] > 1 then
			table.remove(clickTimes, i)
		end
	end
	if #clickTimes >= Data.CLICK.maxPerSecond then
		return
	end
	table.insert(clickTimes, t)
	R.Click:FireServer()
	local value = player:GetAttribute("ClickValue") or 1
	if t - lastClickT <= Data.CLICK.comboGap then
		combo += 1
	else
		combo = 1
	end
	lastClickT = t
	squishVel += 5
	floatText(at + Vector3.new(0, 1, 0), "+" .. Data.money(value), Color3.fromRGB(120, 255, 140), 1 + math.min(combo, 60) / 120)
	coins(at, if combo % 10 == 0 then 6 else 1)
	playSound("Boop", 0.5, 0.9 + math.min(combo, 40) * 0.012 + math.random() * 0.06)
	if math.random() < 0.12 then
		playSound(if math.random() < 0.5 then "Mrrp" else "Meow1", 0.5, 1 + math.random() * 0.2, at)
	end
	if math.random() < 0.25 then
		burst(at, PINK, 3, 6)
	end
	if combo >= 5 then
		comboLbl.Text = ("x%d COMBO!"):format(combo)
		comboLbl.TextColor3 = if combo >= 100 then Color3.fromRGB(255, 90, 200) elseif combo >= 50 then Color3.fromRGB(255, 140, 60)
			else GOLD
		pop(comboLbl)
	end
end

---------------------------------------------------------------- taps: Larry, messes, everything
local tapParams = RaycastParams.new()
tapParams.FilterType = Enum.RaycastFilterType.Include
local function tapAt(x: number, y: number)
	local ray = camera:ViewportPointToRay(x, y)
	local include = { rig.model :: Instance }
	local messes = workspace:FindFirstChild("Messes")
	if messes then
		table.insert(include, messes)
	end
	tapParams.FilterDescendantsInstances = include
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, tapParams)
	if not hit then
		return
	end
	if Rig.owns(rig, hit.Instance) then
		clickLarry(hit.Position)
		return
	end
	local mess = hit.Instance
	while mess and mess.Parent ~= messes do
		mess = mess.Parent
	end
	if mess then
		R.Clean:FireServer(mess)
	end
end
local touchStart: { [any]: { pos: Vector2, t: number } } = {}
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local m = UserInputService:GetMouseLocation()
		tapAt(m.X, m.Y)
	elseif input.UserInputType == Enum.UserInputType.Touch then
		touchStart[input] = { pos = Vector2.new(input.Position.X, input.Position.Y), t = os.clock() }
	end
end)
UserInputService.InputEnded:Connect(function(input, processed)
	local s = touchStart[input]
	touchStart[input] = nil
	if processed or not s or input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	-- a quick tap (not a camera drag)
	local p = Vector2.new(input.Position.X, input.Position.Y)
	if (p - s.pos).Magnitude < 18 and os.clock() - s.t < 0.35 then
		local inset = game:GetService("GuiService"):GetGuiInset()
		tapAt(p.X, p.Y + inset.Y)
	end
end)

---------------------------------------------------------------- petting (a prompt on Larry's head)
local petPrompt = new("ProximityPrompt", { ActionText = "Pet Larry", ObjectText = "", HoldDuration = 0.6, KeyboardKeyCode = Enum.KeyCode.E,
	MaxActivationDistance = 12, RequiresLineOfSight = false, UIOffset = Vector2.new(0, -40) }, rig.p.Head)
petPrompt.Triggered:Connect(function()
	R.Pet:FireServer()
end)

---------------------------------------------------------------- inventory bar (tap food to give it to Larry)
local invBar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(330, 74),
	BackgroundTransparency = 1 }, gui)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
	HorizontalAlignment = Enum.HorizontalAlignment.Center }, invBar)
local function refreshInv()
	for _, c in invBar:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local ok, inv = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Inv") or "{}")
	end)
	inv = if ok and type(inv) == "table" then inv else {}
	for _, name in Data.SHOP[1].items do
		local n = inv[name] or 0
		if n > 0 then
			local item = Data.ITEMS[name]
			local b = button(invBar, "", Color3.fromRGB(255, 236, 200), UDim2.fromOffset(70, 70))
			label(b, { Size = UDim2.fromScale(1, 0.7), Text = item.icon, TextScaled = true, TextStrokeTransparency = 1 })
			label(b, { Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), Text = "x" .. n, TextScaled = true })
			b.Activated:Connect(function()
				R.Feed:FireServer(name)
				pop(b)
			end)
		end
	end
end
player:GetAttributeChangedSignal("Inv"):Connect(refreshInv)
refreshInv()

---------------------------------------------------------------- Larry Mart
local shopBtn = button(gui, "🛒 SHOP", Color3.fromRGB(255, 120, 160), UDim2.fromOffset(120, 54))
shopBtn.AnchorPoint = Vector2.new(1, 0)
shopBtn.Position = UDim2.new(1, -10, 0, 10)
local shop = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.new(0.92, 0, 0.82, 0),
	BackgroundColor3 = CREAM, Visible = false, ZIndex = 20 }, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(560, 620) }, shop)
corner(shop, 22)
stroke(shop, INK, 4)
label(shop, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -80, 0, 40), Text = "🐈‍⬛ LARRY MART", TextColor3 = INK,
	TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 30, ZIndex = 21 })
local closeShop = button(shop, "✕", Color3.fromRGB(230, 80, 90), UDim2.fromOffset(44, 44))
closeShop.AnchorPoint = Vector2.new(1, 0)
closeShop.Position = UDim2.new(1, -10, 0, 8)
closeShop.ZIndex = 22
local list = new("ScrollingFrame", { Position = UDim2.fromOffset(12, 58), Size = UDim2.new(1, -24, 1, -70), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0, ZIndex = 21 }, shop)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local function buildShop()
	for _, c in list:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	local owned = state:GetAttribute("Owned") or ""
	local money = player:GetAttribute("Money") or 0
	local order = 0
	for _, section in Data.SHOP do
		order += 1
		label(list, { Size = UDim2.new(1, 0, 0, 28), Text = section.title, TextColor3 = Color3.fromRGB(200, 90, 120), TextSize = 20,
			TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 22 })
		for _, name in section.items do
			order += 1
			local item = Data.ITEMS[name]
			local have = (item.kind == "upgrade" or item.kind == "decor") and table.find(string.split(owned, ","), name) ~= nil
			local card = new("Frame", { Size = UDim2.new(1, -8, 0, 76), BackgroundColor3 = WHITE, LayoutOrder = order, ZIndex = 22 }, list)
			corner(card, 14)
			stroke(card, Color3.fromRGB(230, 210, 190), 2)
			label(card, { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(60, 60), Text = item.icon, TextScaled = true,
				TextStrokeTransparency = 1, ZIndex = 23 })
			label(card, { Position = UDim2.fromOffset(76, 6), Size = UDim2.new(1, -196, 0, 26), Text = item.name, TextColor3 = INK,
				TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, ZIndex = 23 })
			label(card, { Position = UDim2.fromOffset(76, 32), Size = UDim2.new(1, -196, 0, 40), Text = item.desc,
				TextColor3 = Color3.fromRGB(110, 100, 110), TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextSize = 14, Font = Enum.Font.Gotham, ZIndex = 23 })
			local afford = money >= item.price
			local b = button(card, if have then "OWNED" else Data.money(item.price),
				if have then Color3.fromRGB(150, 150, 160) elseif afford then Color3.fromRGB(70, 200, 110) else Color3.fromRGB(200, 170, 170),
				UDim2.fromOffset(104, 48))
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, -10, 0.5, 0)
			b.ZIndex = 24
			b.Activated:Connect(function()
				if not have then
					R.Buy:FireServer(name)
					pop(b)
					task.delay(0.4, function()
						if shop.Visible then
							buildShop()
						end
					end)
				end
			end)
		end
	end
end
shopBtn.Activated:Connect(function()
	shop.Visible = not shop.Visible
	if shop.Visible then
		buildShop()
		playSound("Tap", 0.5)
	end
end)
closeShop.Activated:Connect(function()
	shop.Visible = false
end)
player:GetAttributeChangedSignal("Money"):Connect(function()
	if shop.Visible then
		buildShop()
	end
end)

---------------------------------------------------------------- the note
local notePanel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(340, 300),
	BackgroundColor3 = Color3.fromRGB(245, 238, 215), Visible = false, ZIndex = 30, Rotation = -2 }, gui)
stroke(notePanel, Color3.fromRGB(120, 100, 70), 2)
local noteText = label(notePanel, { Position = UDim2.fromOffset(18, 16), Size = UDim2.new(1, -36, 1, -70), Text = "",
	TextColor3 = Color3.fromRGB(50, 40, 40), TextStrokeTransparency = 1, Font = Enum.Font.IndieFlower, TextSize = 20,
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 31 })
local noteClose = button(notePanel, "...okay", Color3.fromRGB(120, 90, 80), UDim2.fromOffset(120, 40))
noteClose.AnchorPoint = Vector2.new(0.5, 1)
noteClose.Position = UDim2.new(0.5, 0, 1, -12)
noteClose.ZIndex = 32
noteClose.Activated:Connect(function()
	notePanel.Visible = false
end)

---------------------------------------------------------------- prompts in the room
local function prompt(parent: Instance, action: string, object: string, hold: number, onTrigger: () -> ()): ProximityPrompt
	local p = new("ProximityPrompt", { ActionText = action, ObjectText = object, HoldDuration = hold, KeyboardKeyCode = Enum.KeyCode.E,
		MaxActivationDistance = 12, RequiresLineOfSight = false }, parent)
	p.Triggered:Connect(onTrigger)
	return p
end
local furniture = world:WaitForChild("Furniture")
local bowls = furniture:WaitForChild("Bowls")
local foodPart = bowls:WaitForChild("Food") :: BasePart
local foodSize = foodPart.Size
local foodCF = foodPart.CFrame
prompt(bowls:WaitForChild("FoodBowl"), "Fill bowl", "Larry's bowl", 0, function()
	local ok, inv = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Inv") or "{}")
	end)
	inv = if ok then inv else {}
	for _, name in { "Kibble", "Tuna", "Salmon" } do
		if (inv[name] or 0) > 0 then
			R.Feed:FireServer(name)
			return
		end
	end
	toast("No food! Buy some in the SHOP.", Color3.fromRGB(190, 70, 80))
end)
local litterBox = furniture:WaitForChild("LitterBox")
local sand = litterBox:WaitForChild("Sand") :: BasePart
local scoopPrompt = prompt(litterBox:WaitForChild("Box"), "Scoop", "Litter box", 0.8, function()
	R.Scoop:FireServer()
end)
local door = world:WaitForChild("BasementDoor")
prompt(door:WaitForChild("Door"), "Open", "Basement", 0.3, function()
	R.Door:FireServer()
end)
local function setupMess(m: Instance)
	if m:IsA("BasePart") and not m:FindFirstChildOfClass("ProximityPrompt") then
		prompt(m, "Clean up", m:GetAttribute("Kind") or "Mess", 0.3, function()
			R.Clean:FireServer(m)
		end)
		playSound("Splat", 0.5, nil, m.Position)
	end
end
CollectionService:GetInstanceAddedSignal("Mess"):Connect(setupMess)
for _, m in CollectionService:GetTagged("Mess") do
	setupMess(m)
end
local function setupNote(n: Instance)
	if n:IsA("BasePart") then
		prompt(n, "Read", "A note", 0.3, function()
			R.ReadNote:FireServer()
		end)
	end
end
CollectionService:GetInstanceAddedSignal("Note"):Connect(setupNote)
for _, n in CollectionService:GetTagged("Note") do
	setupNote(n)
end

---------------------------------------------------------------- effects from the server
local cc = Lighting:FindFirstChild("Mood") :: ColorCorrectionEffect?
local creepy = false
local flickerUntil = 0
local watcher = world:FindFirstChild("Outside") and world.Outside:FindFirstChild("Watcher") :: BasePart?
local underGlow = door:FindFirstChild("UnderGlow") :: BasePart?

R.Fx.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "combo" then
		local who, bonus = c, b
		if who == player.UserId then
			local head = rig.p.Head.Position + Vector3.new(0, 2, 0)
			floatText(head, ("COMBO x%d! +%s"):format(a, Data.money(bonus)), Color3.fromRGB(255, 120, 200), 1.6)
			coins(head, 12)
			playSound("Combo", 0.7)
		end
	elseif kind == "pet" then
		playSound("Purr", 0.8, 1, a + Vector3.new(0, 2, 0))
		burst(a + Vector3.new(0, 4, 0), PINK, 10, 6)
		floatText(a + Vector3.new(0, 5, 0), "💗", PINK, 1.4)
	elseif kind == "pour" then
		playSound("Pour", 0.8, nil, a)
	elseif kind == "buy" then
		playSound("Cash", 0.8)
		burst(rig.p.Head.Position + Vector3.new(0, 2, 0), GOLD, 25, 14)
	elseif kind == "clean" then
		playSound("Swish", 0.7, nil, a)
		burst(a + Vector3.new(0, 1, 0), Color3.fromRGB(180, 230, 255), 14, 8)
		floatText(a + Vector3.new(0, 2, 0), "+$" .. Data.CARE.cleanPay .. " ✨", Color3.fromRGB(160, 230, 255), 1)
	elseif kind == "scoop" then
		playSound("Swish", 0.7, 0.8, a)
	elseif kind == "hairball" then
		playSound("Hack", 0.9, nil, a + Vector3.new(0, 2, 0))
	elseif kind == "knock" then
		playSound("Thud", 0.9, nil, a)
		task.delay(0.4, function()
			playSound("Mrrp", 0.6, 1.1, a + Vector3.new(0, 2, 0))
		end)
	elseif kind == "zoomies" then
		playSound("Whoosh", 0.8, nil, a)
		playSound("Meow1", 0.7, 1.3, a)
	elseif kind == "hiss" then
		playSound("Hiss", 0.8, nil, a + Vector3.new(0, 2, 0))
	elseif kind == "income" then
		local cam = world:FindFirstChild("Decor") and world.Decor:FindFirstChild("LarryCam")
		local where = if cam then cam:GetPivot().Position + Vector3.new(0, 3, 0) else rig.p.Head.Position
		floatText(where, "+" .. Data.money(a), Color3.fromRGB(120, 255, 140), 0.9)
	elseif kind == "scratch" then
		playSound("Scratch", 0.9, nil, door:GetPivot().Position)
	elseif kind == "creepy" then
		creepy = a == true
		playSound(if creepy then "Sting" else "Mrrp", 0.8)
	elseif kind == "night" then
		if a == "watcher" and watcher then
			watcher.Transparency = 0
			playSound("Sting", 0.4)
			task.delay(7, function()
				watcher.Transparency = 1
			end)
		elseif a == "scratch" then
			playSound("Scratch", 0.8, nil, door:GetPivot().Position)
		elseif a == "lights" then
			flickerUntil = os.clock() + 2.5
		end
	elseif kind == "note" then
		noteText.Text = a
		notePanel.Visible = true
		playSound("Sting", 0.6)
	end
end)

---------------------------------------------------------------- the room reacts
local lights: { Light } = {}
for _, d in world:GetDescendants() do
	if d:IsA("PointLight") then
		table.insert(lights, d)
	end
end
local lightBase: { [Light]: number } = {}
for _, l in lights do
	lightBase[l] = l.Brightness
end
local clock = furniture:FindFirstChild("Clock")
local hourHand = clock and clock:FindFirstChild("HourHand") :: BasePart?
local minuteHand = clock and clock:FindFirstChild("MinuteHand") :: BasePart?
local clockCenter = clock and (clock:FindFirstChild("Face") :: BasePart).Position
local tvScreen = furniture:FindFirstChild("TVScreen") :: BasePart?
local nextTv = 0

local function stepRoom(dt: number)
	local t = os.clock()
	-- creepy mood: red tint, flickering lights, a low drone instead of the music
	local creepyAmt = if creepy then 1 else 0
	if cc then
		cc.TintColor = Color3.fromRGB(255, 246, 236):Lerp(Color3.fromRGB(255, 150, 150), creepyAmt * 0.8)
		cc.Saturation = 0.12 - creepyAmt * 0.6
	end
	if music then
		music.Volume += ((0.32 * (1 - creepyAmt)) - music.Volume) * math.min(1, dt * 2)
	end
	if creepyMusic then
		creepyMusic.Volume += ((0.5 * creepyAmt) - creepyMusic.Volume) * math.min(1, dt * 2)
	end
	local flicker = (creepy and math.random() < 0.08) or t < flickerUntil
	for _, l in lights do
		l.Brightness = if flicker and math.random() < 0.6 then lightBase[l] * 0.1 else lightBase[l] * (1 - creepyAmt * 0.5)
	end
	if underGlow then
		underGlow.Transparency = if creepy then 0.1 + math.random() * 0.3 else 0.6
	end
	-- the bowl, the litter box, the clock, the TV
	local bowl = state:GetAttribute("Bowl") or 0
	local f = math.clamp(bowl / 100, 0, 1)
	foodPart.Transparency = if f < 0.02 then 1 else 0
	foodPart.Size = Vector3.new(foodSize.X * (0.6 + 0.4 * f), foodSize.Y * (0.3 + 0.9 * f), foodSize.Z * (0.6 + 0.4 * f))
	foodPart.CFrame = foodCF + Vector3.new(0, -0.15 + 0.2 * f, 0)
	local litter = state:GetAttribute("Litter") or 0
	sand.Color = Color3.fromRGB(226, 214, 184):Lerp(Color3.fromRGB(120, 100, 70), litter / 100)
	scoopPrompt.Enabled = litter >= 15
	if hourHand and minuteHand and clockCenter then
		local h = Lighting.ClockTime
		local function hand(p: BasePart, angle: number, len: number)
			p.CFrame = CFrame.new(clockCenter + Vector3.new(0.45, 0, 0)) * CFrame.Angles(-angle, 0, 0) * CFrame.new(0, len / 2, 0)
		end
		hand(hourHand, (h % 12) / 12 * math.pi * 2, 1.1)
		hand(minuteHand, (h % 1) * math.pi * 2, 1.5)
	end
	if tvScreen and t > nextTv then
		nextTv = t + 0.4 + math.random() * 0.8
		tvScreen.Color = Color3.fromHSV(math.random(), 0.4, 0.6)
	end
	-- purring while he's content
	local action = state:GetAttribute("Action")
	if action == "purr" or action == "sleep" then
		if not purrLoop then
			purrLoop = loopSound("Purr", 0, rig.p.Head)
			if purrLoop then
				purrLoop.RollOffMaxDistance = 60
			end
		end
		if purrLoop then
			purrLoop.Volume = if action == "purr" then 0.8 else 0.35
		end
	elseif purrLoop then
		purrLoop:Destroy()
		purrLoop = nil
	end
	if action == "eat" and math.random() < dt * 3 then
		playSound("Crunch", 0.5, nil, rig.p.Head.Position)
	end
end

---------------------------------------------------------------- HUD refresh
local function stepHud(dt: number)
	shownMoney += (targetMoney - shownMoney) * math.min(1, dt * 10)
	if math.abs(targetMoney - shownMoney) < 0.5 then
		shownMoney = targetMoney
	end
	moneyLbl.Text = "💵 " .. Data.money(shownMoney + 0.5)
	for name, fill in barFills do
		local v = (state:GetAttribute(name) or 50) / 100
		fill.Size = fill.Size:Lerp(UDim2.fromScale(math.clamp(v, 0.02, 1), 1), math.min(1, dt * 6))
		fill.BackgroundTransparency = if v < 0.25 and os.clock() % 0.8 < 0.4 then 0.5 else 0
	end
	local mood = state:GetAttribute("Mood") or 50
	local name, face = Data.moodName(mood)
	moodLbl.Text = if creepy then "👁️ Larry is... watching" else ("%s Larry is %s"):format(face, name)
	moodLbl.TextColor3 = if creepy then Color3.fromRGB(200, 30, 40) else INK
	if os.clock() - lastClickT > Data.CLICK.comboGap then
		combo = 0
		comboLbl.Text = ""
	end
end

RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(stepLarry, dt)
	if not ok then
		warn("[Larry] " .. tostring(err))
	end
	ok, err = pcall(stepHud, dt)
	if not ok then
		warn("[Larry] hud " .. tostring(err))
	end
end)
RunService.Heartbeat:Connect(function(dt)
	local ok, err = pcall(stepRoom, dt)
	if not ok then
		warn("[Larry] room " .. tostring(err))
	end
end)

task.delay(2, function()
	toast("This is Larry. Tap him for money! 💵", Color3.fromRGB(60, 160, 90))
	task.wait(4)
	toast("Keep him fed 🍗, clean 🧼 and happy 💗. Don't let him get... upset.", Color3.fromRGB(70, 60, 110))
end)
