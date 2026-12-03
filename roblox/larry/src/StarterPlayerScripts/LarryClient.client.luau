-- Raise a Larry client: draws and animates Larry (and Gerald), money bills that pop out and wait to be picked up,
-- care bars and Larry's level, the computer (LarryMart.exe: shop, recipe book, secrets), the stove, speech bubbles,
-- mice, visitors, music and sounds, and the things that happen when he's neglected... or at night.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")

local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
local Rig = require(ReplicatedStorage:WaitForChild("LarryRig"))
local Bank = require(ReplicatedStorage:WaitForChild("LarrySoundBank"))
local remotes = ReplicatedStorage:WaitForChild("LarryRemotes")
local R: { [string]: RemoteEvent } = {}
for _, n in { "Click", "Pet", "Feed", "Buy", "Clean", "Scoop", "Door", "ReadNote", "Notify", "Fx", "Tell", "Act" } do
	R[n] = remotes:WaitForChild(n) :: RemoteEvent
end

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local state = workspace:WaitForChild("LarryState")
local geraldState = workspace:WaitForChild("GeraldState")
local world = workspace:WaitForChild("World")
local furniture = world:WaitForChild("Furniture")

local function now(): number
	return workspace:GetServerTimeNow()
end
local function myHrp(): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end
local function decode(attr: string): { [string]: any }
	local ok, v = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute(attr) or "{}")
	end)
	return if ok and type(v) == "table" then v else {}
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

local music = loopSound("Music", 0.3, camera)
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
local GREEN = Color3.fromRGB(90, 210, 120)
local FONT = Enum.Font.FredokaOne

local gui = new("ScreenGui", { Name = "LarryHud", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
	player:WaitForChild("PlayerGui"))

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
local function pop(o: GuiObject, amount: number?)
	local s = o:FindFirstChildOfClass("UIScale") or new("UIScale", {}, o)
	s.Scale = amount or 1.18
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

---------------------------------------------------------------- care bars + Larry's level
local bars = new("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(210, 162), BackgroundColor3 = CREAM }, gui)
corner(bars, 16)
stroke(bars, INK, 3)
local moodLbl = label(bars, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 26), TextColor3 = INK,
	TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19, Text = "😺 Larry is Happy" })
local barFills: { [string]: Frame } = {}
local function bar(y: number, icon: string, color: Color3): Frame
	label(bars, { Position = UDim2.fromOffset(8, y), Size = UDim2.fromOffset(26, 24), Text = icon, TextSize = 20, TextStrokeTransparency = 1 })
	local back = new("Frame", { Position = UDim2.fromOffset(38, y + 4), Size = UDim2.new(1, -50, 0, 16),
		BackgroundColor3 = Color3.fromRGB(220, 210, 200) }, bars)
	corner(back, 8)
	local fill = new("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = color }, back)
	corner(fill, 8)
	return fill
end
barFills.Hunger = bar(36, "🍗", Color3.fromRGB(255, 150, 60))
barFills.Clean = bar(66, "🧼", Color3.fromRGB(80, 170, 255))
barFills.Happy = bar(96, "💗", PINK)
local levelLbl = label(bars, { Position = UDim2.fromOffset(10, 124), Size = UDim2.fromOffset(60, 26), Text = "LV 1", TextColor3 = INK,
	TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20 })
local xpBack = new("Frame", { Position = UDim2.fromOffset(70, 132), Size = UDim2.new(1, -82, 0, 12),
	BackgroundColor3 = Color3.fromRGB(220, 210, 200) }, bars)
corner(xpBack, 6)
local xpFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(170, 110, 255) }, xpBack)
corner(xpFill, 6)

---------------------------------------------------------------- toasts and banners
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
	task.delay(4.5, function()
		if t.Parent then
			TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1, TextStrokeTransparency = 1 }):Play()
			Debris:AddItem(t, 0.45)
		end
	end)
end
local function banner(text: string, color: Color3)
	local b = label(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(520, 80),
		Text = text, TextScaled = true, TextColor3 = color, TextStrokeTransparency = 0, ZIndex = 40, Rotation = -3 })
	pop(b, 1.8)
	task.delay(2.2, function()
		TweenService:Create(b, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		Debris:AddItem(b, 0.6)
	end)
end
local SOUND_FOR = { Error = "Tap", Buy = "Cash", Meow = "Meow1", Hiss = "Hiss", Scratch = "Scratch", Drone = "Sting", Level = "Combo" }
R.Notify.OnClientEvent:Connect(function(text, sound)
	toast(text, if sound == "Error" then Color3.fromRGB(190, 70, 80) elseif sound == "Buy" or sound == "Level" then Color3.fromRGB(60, 160, 90)
		elseif sound == "Drone" or sound == "Scratch" or sound == "Hiss" then Color3.fromRGB(90, 30, 40) else nil)
	if sound and SOUND_FOR[sound] then
		playSound(SOUND_FOR[sound], 0.6)
	end
end)

---------------------------------------------------------------- cats: Larry (and Gerald, the rival)
local catFolder = Instance.new("Folder")
catFolder.Name = "Cats"
catFolder.Parent = workspace

type Cat = { rig: any, state: Instance, pose: any, target: any, rootPos: Vector3, rootYaw: number, squish: number, squishVel: number,
	nextBlink: number, creepyTurn: number, isLarry: boolean }
local function newCat(look: any, st: Instance, isLarry: boolean): Cat
	local rig = Rig.build(catFolder, look)
	return { rig = rig, state = st, pose = Rig.defaultState(), target = Rig.defaultState(), rootPos = st:GetAttribute("Pos") or Vector3.zero,
		rootYaw = st:GetAttribute("Yaw") or 0, squish = 0, squishVel = 0, nextBlink = 2, creepyTurn = 0, isLarry = isLarry }
end
local larry = newCat(Rig.LARRY, state, true)
local gerald = newCat(Rig.GERALD, geraldState, false)
gerald.rig.model.Parent = nil
local rig = larry.rig

local function angleDiff(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

local function catTargetPos(cat: Cat, t: number): (Vector3, boolean)
	local st = cat.state
	local from = st:GetAttribute("From") or cat.rootPos
	local to = st:GetAttribute("To") or cat.rootPos
	if not st:GetAttribute("Moving") then
		return st:GetAttribute("Pos") or cat.rootPos, false
	end
	local dist = (to - from).Magnitude
	if dist < 0.01 then
		return to, false
	end
	local f = math.clamp((t - (st:GetAttribute("MoveStart") or t)) * (st:GetAttribute("Speed") or 7) / dist, 0, 1)
	return from:Lerp(to, f), f < 1
end

-- what each action looks like (smoothly blended)
local function poseFor(action: string, t: number)
	local tg = Rig.defaultState()
	if action == "walk" or action == "run" or action == "zoom" then
		tg.walk = 1
		tg.tailUp = 1
		tg.earsBack = if action == "zoom" then 0.7 else 0
	elseif action == "sit" or action == "zoompause" or action == "think" then
		tg.sit = 1
		tg.tailUp = 0
	elseif action == "loaf" or action == "perch" or action == "ride" then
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
	elseif action == "pounce" then
		tg.loaf = 0.5
		tg.paw = 1
		tg.earsBack = 0.4
		tg.slit = 0.8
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
	end
	return tg
end

local BLEND = { "walk", "sit", "loaf", "arch", "earsBack", "eyesOpen", "mouth", "headYaw", "headPitch", "headRoll", "headDown",
	"paw", "tailUp", "tailPuff", "glow", "slit", "scale" }

local function collarLevel(): number
	local owned = state:GetAttribute("Owned") or ""
	if state:GetAttribute("Ancient") or string.find(owned, "GoldCollar") then
		return 2
	elseif string.find(owned, "RedCollar") then
		return 1
	end
	return 0
end

local function stepCat(cat: Cat, dt: number)
	local t = now()
	local st = cat.state
	local action = st:GetAttribute("Action") or "sit"
	local goal, moving = catTargetPos(cat, t)
	if (goal - cat.rootPos).Magnitude > 12 then
		cat.rootPos = goal
	else
		cat.rootPos = cat.rootPos:Lerp(goal, math.min(1, dt * 12))
	end
	local yawGoal = st:GetAttribute("Yaw") or cat.rootYaw
	if moving then
		local to = st:GetAttribute("To") or goal
		local d = Vector3.new(to.X - cat.rootPos.X, 0, to.Z - cat.rootPos.Z)
		if d.Magnitude > 0.3 then
			yawGoal = math.atan2(-d.X, -d.Z)
		end
	end
	cat.rootYaw += angleDiff(cat.rootYaw, yawGoal) * math.min(1, dt * 8)
	local tg = poseFor(action, t)
	tg.scale = if cat.isLarry then (st:GetAttribute("Scale") or 1) else 0.85
	if not cat.isLarry then
		tg.eyesOpen = math.min(tg.eyesOpen, 0.5) -- Gerald is always this smug
	end
	local speed = if moving then (st:GetAttribute("Speed") or 7) else 0
	local pose = cat.pose
	pose.phase += dt * speed * 1.35 / tg.scale
	pose.t = t
	local lift = if action == "ride" then 0.6 else 0
	local root = CFrame.new(cat.rootPos + Vector3.new(0, lift, 0)) * CFrame.Angles(0, cat.rootYaw, 0)
	-- look at the player
	local hrp = myHrp()
	if hrp and action ~= "sleep" and action ~= "eat" and action ~= "groom" then
		local rel = root:PointToObjectSpace(hrp.Position + Vector3.new(0, 1.5, 0))
		local yaw = math.atan2(-rel.X, -rel.Z)
		if action == "creepy" then
			-- he slowly turns his head all the way around to look at you
			cat.creepyTurn = math.min(1, cat.creepyTurn + dt * 0.15)
			tg.headYaw = math.clamp(yaw, -math.pi * 0.95, math.pi * 0.95) * cat.creepyTurn
		elseif math.abs(yaw) < 1.9 and rel.Magnitude < 45 then
			tg.headYaw = math.clamp(yaw, -1.1, 1.1)
			tg.headPitch += math.clamp(math.atan2(rel.Y - 3, math.sqrt(rel.X ^ 2 + rel.Z ^ 2)) * 0.6, -0.3, 0.5)
		end
	end
	if action ~= "creepy" then
		cat.creepyTurn = 0
	end
	if t > cat.nextBlink then
		cat.nextBlink = t + 2.5 + math.random() * 4
	end
	if t > cat.nextBlink - 0.13 and tg.eyesOpen > 0.5 then
		tg.eyesOpen = 0.05
	end
	for _, k in BLEND do
		pose[k] += ((tg :: any)[k] - (pose :: any)[k]) * math.min(1, dt * 9)
	end
	pose.walk = tg.walk * math.clamp(speed / 7, 0, 1.4)
	pose.collar = if cat.isLarry then collarLevel() else 0
	cat.squishVel += (-cat.squish * 220 - cat.squishVel * 14) * dt
	cat.squish += cat.squishVel * dt
	pose.squish = cat.squish
	Rig.apply(cat.rig, Rig.pose(cat.rig, root, pose))
end

---------------------------------------------------------------- floating text, bursts
local function floatText(at: Vector3, text: string, color: Color3, size: number?)
	local att = Instance.new("Attachment")
	att.WorldPosition = at
	att.Parent = workspace.Terrain
	local g = new("BillboardGui", { Size = UDim2.fromOffset(160, 50), AlwaysOnTop = true, MaxDistance = 200,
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

---------------------------------------------------------------- bills on the floor
type BillFx = { part: BasePart, base: CFrame, born: number, from: Vector3, phase: number, gui: BillboardGui? }
local billFx: { [BasePart]: BillFx } = {}
local function setupBill(part: Instance)
	if not part:IsA("BasePart") or billFx[part] then
		return
	end
	local value = part:GetAttribute("Value") or 1
	local g = new("BillboardGui", { Size = UDim2.fromOffset(70, 26), StudsOffset = Vector3.new(0, 1.1, 0), AlwaysOnTop = false,
		MaxDistance = 70 }, part)
	label(g, { Size = UDim2.fromScale(1, 1), Text = Data.money(value), TextScaled = true, TextColor3 = Color3.fromRGB(140, 255, 150),
		TextStrokeTransparency = 0.2 })
	billFx[part] = { part = part, base = part.CFrame, born = os.clock(), from = part:GetAttribute("From") or part.Position,
		phase = math.random() * 6, gui = g }
end
CollectionService:GetInstanceAddedSignal("Bill"):Connect(setupBill)
CollectionService:GetInstanceRemovedSignal("Bill"):Connect(function(p)
	billFx[p :: BasePart] = nil
end)
for _, b in CollectionService:GetTagged("Bill") do
	setupBill(b)
end

local function stepBills(dt: number)
	local t = os.clock()
	local cam = camera.CFrame.Position
	for part, f in billFx do
		if not part.Parent then
			billFx[part] = nil
			continue
		end
		local age = t - f.born
		if age < 0.45 then
			-- popping out of Larry in an arc
			local k = age / 0.45
			local p = f.from:Lerp(f.base.Position, k) + Vector3.new(0, math.sin(k * math.pi) * 3.5, 0)
			part.CFrame = CFrame.new(p) * f.base.Rotation * CFrame.Angles(k * 9, 0, 0)
		elseif (part.Position - cam).Magnitude < 90 then
			f.phase += dt * 2.5
			part.CFrame = f.base * CFrame.new(0, 0.25 + math.sin(f.phase) * 0.15, 0) * CFrame.Angles(0, f.phase * 0.6, 0)
		end
	end
	local _ = dt
end

---------------------------------------------------------------- tapping: Larry, bills, mice, Gerald, messes
local combo, lastClickT = 0, -100
local comboLbl = label(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.78, 0.32), Size = UDim2.fromOffset(220, 60),
	TextScaled = true, TextColor3 = GOLD, Text = "", Rotation = -8 })
local clickTimes: { number } = {}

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
	if t - lastClickT <= Data.CLICK.comboGap then
		combo += 1
	else
		combo = 1
	end
	lastClickT = t
	larry.squishVel += 5
	playSound("Boop", 0.5, 0.9 + math.min(combo, 40) * 0.012 + math.random() * 0.06)
	if math.random() < 0.12 then
		playSound(if math.random() < 0.5 then "Mrrp" else "Meow1", 0.5, 1 + math.random() * 0.2, at)
	end
	if math.random() < 0.25 then
		burst(at, PINK, 3, 6)
	end
	if combo >= 5 then
		comboLbl.Text = ("x%d COMBO!"):format(combo)
		comboLbl.TextColor3 = if combo >= 100 then Color3.fromRGB(255, 90, 200) elseif combo >= 50 then Color3.fromRGB(255, 140, 60) else GOLD
		pop(comboLbl)
	end
end

local tapParams = RaycastParams.new()
tapParams.FilterType = Enum.RaycastFilterType.Include
local function tapAt(x: number, y: number)
	local ray = camera:ViewportPointToRay(x, y)
	local include: { Instance } = { catFolder }
	for _, name in { "Messes", "Bills" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(include, f)
		end
	end
	for _, m in CollectionService:GetTagged("Mouse") do
		table.insert(include, m)
	end
	tapParams.FilterDescendantsInstances = include
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 200, tapParams)
	if not hit then
		return
	end
	local inst = hit.Instance
	if Rig.owns(rig, inst) then
		clickLarry(hit.Position)
	elseif Rig.owns(gerald.rig, inst) then
		R.Act:FireServer("shoo")
		gerald.squishVel += 7
		playSound("Hiss", 0.4, 1.5, hit.Position)
		floatText(hit.Position + Vector3.new(0, 2, 0), "SHOO!", Color3.fromRGB(255, 120, 120), 0.9)
	elseif CollectionService:HasTag(inst, "Bill") then
		R.Act:FireServer("bill", inst)
	elseif CollectionService:HasTag(inst, "Mouse") or (inst.Parent and CollectionService:HasTag(inst.Parent, "Mouse")) then
		R.Act:FireServer("mouse", if CollectionService:HasTag(inst, "Mouse") then inst else inst.Parent)
	else
		local messes = workspace:FindFirstChild("Messes")
		local mess = inst
		while mess and mess.Parent ~= messes do
			mess = mess.Parent
		end
		if mess then
			R.Clean:FireServer(mess)
		end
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
	local p = Vector2.new(input.Position.X, input.Position.Y)
	if (p - s.pos).Magnitude < 18 and os.clock() - s.t < 0.35 then
		local inset = GuiService:GetGuiInset()
		tapAt(p.X, p.Y + inset.Y)
	end
end)

---------------------------------------------------------------- speech bubbles
local bubble = new("BillboardGui", { Size = UDim2.fromOffset(240, 60), StudsOffset = Vector3.new(0, 4.2, 0), AlwaysOnTop = true,
	MaxDistance = 90, Enabled = false }, rig.p.Head)
local bubbleLbl = label(bubble, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0, TextColor3 = INK,
	TextStrokeTransparency = 1, TextScaled = true, TextWrapped = true, Text = "" })
corner(bubbleLbl, 16)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 4),
	PaddingBottom = UDim.new(0, 4) }, bubbleLbl)
local bubbleUntil = 0
local function say(text: string)
	bubbleLbl.Text = text
	bubble.Enabled = true
	bubbleUntil = os.clock() + 3.8
	pop(bubbleLbl, 1.3)
	playSound(if math.random() < 0.5 then "Mrrp" else "Meow2", 0.45, 1 + math.random() * 0.25, rig.p.Head.Position)
end

---------------------------------------------------------------- petting (a prompt on Larry's head)
local petPrompt = new("ProximityPrompt", { ActionText = "Pet Larry", ObjectText = "", HoldDuration = 0.6, KeyboardKeyCode = Enum.KeyCode.E,
	MaxActivationDistance = 12, RequiresLineOfSight = false, UIOffset = Vector2.new(0, -40) }, rig.p.Head)
petPrompt.Triggered:Connect(function()
	R.Pet:FireServer()
end)

---------------------------------------------------------------- inventory bar (tap food to give it to Larry)
local invBar = new("ScrollingFrame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(400, 78),
	BackgroundTransparency = 1, ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollBarThickness = 4, BorderSizePixel = 0 }, gui)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
	HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }, invBar)
local function refreshInv()
	for _, c in invBar:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local inv = decode("Inv")
	local list = table.clone(Data.FEEDABLE)
	table.insert(list, "Fertilizer")
	for _, name in list do
		local n = inv[name] or 0
		if n > 0 then
			local item = Data.ITEMS[name]
			local b = button(invBar, "", if item.kind == "dish" then Color3.fromRGB(255, 214, 160) else Color3.fromRGB(255, 236, 200),
				UDim2.fromOffset(66, 66))
			label(b, { Size = UDim2.fromScale(1, 0.7), Text = item.icon, TextScaled = true, TextStrokeTransparency = 1 })
			label(b, { Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), Text = "x" .. n, TextScaled = true })
			b.Activated:Connect(function()
				if name == "Fertilizer" then
					R.Act:FireServer("fertilize")
				else
					R.Feed:FireServer(name)
				end
				pop(b)
			end)
		end
	end
end
player:GetAttributeChangedSignal("Inv"):Connect(refreshInv)
refreshInv()

---------------------------------------------------------------- the computer: LarryMart.exe
local pc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.new(0.94, 0, 0.84, 0),
	BackgroundColor3 = Color3.fromRGB(235, 238, 245), Visible = false, ZIndex = 20 }, gui)
new("UISizeConstraint", { MaxSize = Vector2.new(580, 640) }, pc)
corner(pc, 10)
stroke(pc, Color3.fromRGB(30, 40, 70), 4)
local titleBar = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Color3.fromRGB(40, 90, 170), ZIndex = 21 }, pc)
corner(titleBar, 10)
label(titleBar, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -70, 1, 0), Text = "🐈‍⬛ LarryMart.exe", TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
local closePc = button(titleBar, "✕", Color3.fromRGB(220, 70, 80), UDim2.fromOffset(36, 32))
closePc.AnchorPoint = Vector2.new(1, 0.5)
closePc.Position = UDim2.new(1, -6, 0.5, 0)
closePc.ZIndex = 23
local tabsFrame = new("Frame", { Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 0, 36), BackgroundTransparency = 1,
	ZIndex = 21 }, pc)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, tabsFrame)
local pcList = new("ScrollingFrame", { Position = UDim2.fromOffset(10, 88), Size = UDim2.new(1, -20, 1, -98), BackgroundTransparency = 1,
	CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0, ZIndex = 21 }, pc)
new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, pcList)
local pcTab = "SHOP"
local tabButtons: { [string]: TextButton } = {}

local function clearList()
	for _, c in pcList:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end
local function header(text: string, order: number)
	label(pcList, { Size = UDim2.new(1, 0, 0, 28), Text = text, TextColor3 = Color3.fromRGB(200, 90, 120), TextSize = 20,
		TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 22 })
end
local function card(order: number, icon: string, title: string, desc: string, btnText: string?, btnColor: Color3?, onClick: (() -> ())?)
	local c = new("Frame", { Size = UDim2.new(1, -8, 0, 74), BackgroundColor3 = WHITE, LayoutOrder = order, ZIndex = 22 }, pcList)
	corner(c, 12)
	stroke(c, Color3.fromRGB(210, 215, 230), 2)
	label(c, { Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(58, 58), Text = icon, TextScaled = true, TextStrokeTransparency = 1,
		ZIndex = 23 })
	label(c, { Position = UDim2.fromOffset(74, 5), Size = UDim2.new(1, -194, 0, 26), Text = title, TextColor3 = INK, TextStrokeTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19, ZIndex = 23 })
	label(c, { Position = UDim2.fromOffset(74, 31), Size = UDim2.new(1, -194, 0, 40), Text = desc, TextColor3 = Color3.fromRGB(100, 100, 115),
		TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
		TextSize = 14, Font = Enum.Font.Gotham, ZIndex = 23 })
	if btnText then
		local b = button(c, btnText, btnColor or GREEN, UDim2.fromOffset(104, 46))
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -10, 0.5, 0)
		b.ZIndex = 24
		b.Activated:Connect(function()
			if onClick then
				onClick()
				pop(b)
			end
		end)
	end
end

local buildPc
local function shopTab()
	local owned = string.split(state:GetAttribute("Owned") or "", ",")
	local money = player:GetAttribute("Money") or 0
	local inv = decode("Inv")
	local order = 0
	for _, section in Data.SHOP do
		order += 1
		header(section.title, order)
		for _, name in section.items do
			order += 1
			local item = Data.ITEMS[name]
			local have = (item.kind == "upgrade" or item.kind == "decor") and table.find(owned, name) ~= nil
			local count = if item.kind == "food" or item.kind == "treat" or item.kind == "ingredient" then (inv[name] or 0) else 0
			card(order, item.icon, item.name .. (if count > 0 then ("  (x%d)"):format(count) else ""), item.desc or "",
				if have then "OWNED" else Data.money(item.price),
				if have then Color3.fromRGB(150, 150, 160) elseif money >= item.price then GREEN else Color3.fromRGB(200, 170, 170),
				function()
					if not have then
						R.Buy:FireServer(name)
						task.delay(0.35, function()
							if pc.Visible then
								buildPc()
							end
						end)
					end
				end)
		end
	end
end
local function recipeTab()
	local found = decode("Recipes")
	header("RECIPE BOOK (cook on the stove: up to 3 ingredients)", 1)
	local order = 1
	for key, dish in Data.RECIPES do
		order += 1
		local item = Data.ITEMS[dish]
		local known = found[dish] == true
		local parts = string.split(key, "+")
		for i, p in parts do
			parts[i] = Data.ITEMS[p].name
		end
		card(order, if known then item.icon else "❓", if known then item.name else "???",
			if known then table.concat(parts, " + ") .. (if dish == "MidnightStew" then " (only at night)" else "")
				else ("%d ingredients. Experiment!"):format(#parts))
	end
	order += 1
	card(order, "💩", "Burnt Mush", "What you get when it doesn't work. Larry will not eat it.")
end
local SECRETS = {
	{ "note", "📜", "The Note", "Found under the basement door one night." },
	{ "key1", "🗝️", "Key Piece I", "Something hard came up with a hairball." },
	{ "key2", "🗝️", "Key Piece II", "Deep in the couch cushions." },
	{ "key3", "🗝️", "Key Piece III", "Cooked something at midnight..." },
	{ "basement", "🚪", "The Basement", "You went down there." },
	{ "ledger", "📕", "The Larry Ledger", "How long has Larry been here?" },
	{ "collar", "📿", "The Ancient Collar", "It was always his." },
	{ "?", "❔", "???", "Some secrets are still hidden. Larry knows." },
}
local function secretTab()
	local found = decode("Secrets")
	header("SECRETS", 1)
	for i, sct in SECRETS do
		local known = found[sct[1]] == true
		card(i + 1, if known then sct[2] else "🔒", if known then sct[3] else "???", if known then sct[4] else "Not found yet.")
	end
end
buildPc = function()
	clearList()
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == pcTab then Color3.fromRGB(40, 90, 170) else Color3.fromRGB(140, 150, 175)
	end
	if pcTab == "SHOP" then
		shopTab()
	elseif pcTab == "RECIPES" then
		recipeTab()
	else
		secretTab()
	end
end
for i, name in { "SHOP", "RECIPES", "SECRETS" } do
	local b = button(tabsFrame, name, Color3.fromRGB(140, 150, 175), UDim2.fromOffset(120, 34))
	b.LayoutOrder = i
	b.ZIndex = 22
	b.Activated:Connect(function()
		pcTab = name
		buildPc()
		playSound("Tap", 0.4)
	end)
	tabButtons[name] = b
end
local function openPc()
	pc.Visible = true
	buildPc()
	playSound("Tap", 0.5)
end
closePc.Activated:Connect(function()
	pc.Visible = false
end)
player:GetAttributeChangedSignal("Money"):Connect(function()
	if pc.Visible and pcTab == "SHOP" then
		buildPc()
	end
end)

---------------------------------------------------------------- the stove
local stoveUi = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(380, 330),
	BackgroundColor3 = Color3.fromRGB(255, 240, 220), Visible = false, ZIndex = 25 }, gui)
corner(stoveUi, 18)
stroke(stoveUi, INK, 4)
label(stoveUi, { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -70, 0, 34), Text = "🍳 THE STOVE", TextColor3 = INK,
	TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 26, ZIndex = 26 })
local closeStove = button(stoveUi, "✕", Color3.fromRGB(220, 70, 80), UDim2.fromOffset(40, 36))
closeStove.AnchorPoint = Vector2.new(1, 0)
closeStove.Position = UDim2.new(1, -8, 0, 8)
closeStove.ZIndex = 27
local potLbl = label(stoveUi, { Position = UDim2.fromOffset(14, 48), Size = UDim2.new(1, -28, 0, 40), Text = "Pot: (empty)",
	TextColor3 = INK, TextStrokeTransparency = 1, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 26 })
local ingGrid = new("Frame", { Position = UDim2.fromOffset(14, 92), Size = UDim2.new(1, -28, 0, 150), BackgroundTransparency = 1,
	ZIndex = 26 }, stoveUi)
new("UIGridLayout", { CellSize = UDim2.fromOffset(78, 70), CellPadding = UDim2.fromOffset(6, 6) }, ingGrid)
local pot: { string } = {}
local cookBtn = button(stoveUi, "COOK!", Color3.fromRGB(240, 120, 50), UDim2.fromOffset(170, 52))
cookBtn.AnchorPoint = Vector2.new(1, 1)
cookBtn.Position = UDim2.new(1, -14, 1, -12)
cookBtn.ZIndex = 27
local clearBtn = button(stoveUi, "EMPTY POT", Color3.fromRGB(140, 140, 150), UDim2.fromOffset(150, 52))
clearBtn.AnchorPoint = Vector2.new(0, 1)
clearBtn.Position = UDim2.new(0, 14, 1, -12)
clearBtn.ZIndex = 27
local function buildStove()
	for _, c in ingGrid:GetChildren() do
		if c:IsA("GuiButton") then
			c:Destroy()
		end
	end
	local inv = decode("Inv")
	local used: { [string]: number } = {}
	for _, n in pot do
		used[n] = (used[n] or 0) + 1
	end
	local names = {}
	for _, n in pot do
		table.insert(names, Data.ITEMS[n].icon)
	end
	potLbl.Text = "Pot: " .. (if #pot == 0 then "(empty)" else table.concat(names, " + "))
	for _, name in Data.INGREDIENTS do
		local left = (inv[name] or 0) - (used[name] or 0)
		local item = Data.ITEMS[name]
		local b = button(ingGrid, "", if left > 0 then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(200, 195, 190), UDim2.new())
		b.ZIndex = 27
		label(b, { Size = UDim2.fromScale(1, 0.65), Text = item.icon, TextScaled = true, TextStrokeTransparency = 1, ZIndex = 28 })
		label(b, { Position = UDim2.fromScale(0, 0.6), Size = UDim2.fromScale(1, 0.4), Text = "x" .. left, TextScaled = true,
			TextColor3 = INK, TextStrokeTransparency = 1, ZIndex = 28 })
		b.Activated:Connect(function()
			if left > 0 and #pot < 3 then
				table.insert(pot, name)
				playSound("Pour", 0.4, 1.4)
				buildStove()
			elseif left <= 0 then
				toast(("No %s. Buy it on the computer."):format(item.name), Color3.fromRGB(190, 70, 80))
			end
		end)
	end
end
cookBtn.Activated:Connect(function()
	if #pot == 0 then
		return
	end
	R.Act:FireServer("cook", pot)
	pot = {}
	stoveUi.Visible = false
end)
clearBtn.Activated:Connect(function()
	pot = {}
	buildStove()
end)
closeStove.Activated:Connect(function()
	stoveUi.Visible = false
end)
player:GetAttributeChangedSignal("Inv"):Connect(function()
	if stoveUi.Visible then
		buildStove()
	end
end)

---------------------------------------------------------------- the note / ledger panel
local notePanel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 380),
	BackgroundColor3 = Color3.fromRGB(245, 238, 215), Visible = false, ZIndex = 30, Rotation = -2 }, gui)
stroke(notePanel, Color3.fromRGB(120, 100, 70), 2)
local noteText = label(notePanel, { Position = UDim2.fromOffset(18, 16), Size = UDim2.new(1, -36, 1, -76), Text = "",
	TextColor3 = Color3.fromRGB(50, 40, 40), TextStrokeTransparency = 1, Font = Enum.Font.IndieFlower, TextScaled = true,
	TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 31 })
local noteClose = button(notePanel, "...okay", Color3.fromRGB(120, 90, 80), UDim2.fromOffset(120, 40))
noteClose.AnchorPoint = Vector2.new(0.5, 1)
noteClose.Position = UDim2.new(0.5, 0, 1, -12)
noteClose.ZIndex = 32
noteClose.Activated:Connect(function()
	notePanel.Visible = false
end)
local function showNote(text: string)
	noteText.Text = text
	notePanel.Visible = true
	playSound("Sting", 0.6)
end

---------------------------------------------------------------- prompts in the room
local function prompt(parent: Instance, action: string, object: string, hold: number, onTrigger: () -> ()): ProximityPrompt
	local p = new("ProximityPrompt", { ActionText = action, ObjectText = object, HoldDuration = hold, KeyboardKeyCode = Enum.KeyCode.E,
		MaxActivationDistance = 12, RequiresLineOfSight = false }, parent)
	p.Triggered:Connect(onTrigger)
	return p
end
local bowls = furniture:WaitForChild("Bowls")
local foodPart = bowls:WaitForChild("Food") :: BasePart
local foodSize = foodPart.Size
local foodCF = foodPart.CFrame
prompt(bowls:WaitForChild("FoodBowl"), "Fill bowl", "Larry's bowl", 0, function()
	local inv = decode("Inv")
	for _, name in { "Kibble", "Tuna", "Salmon" } do
		if (inv[name] or 0) > 0 then
			R.Feed:FireServer(name)
			return
		end
	end
	toast("No food! Buy some on the computer.", Color3.fromRGB(190, 70, 80))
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
local desk = world:WaitForChild("ComputerDesk")
prompt(desk:WaitForChild("Computer"), "Use computer", "LarryMart.exe", 0, openPc)
local stove = world:WaitForChild("Stove")
local flame = stove:WaitForChild("Flame") :: BasePart
prompt(stove:WaitForChild("Cooktop"), "Cook", "Stove", 0, function()
	pot = {}
	stoveUi.Visible = true
	buildStove()
end)
prompt(furniture:WaitForChild("CouchBase"), "Search cushions", "Couch", 0.8, function()
	R.Act:FireServer("search")
end)
local frontDoor = world:WaitForChild("FrontDoor")
local doorPrompt = prompt(frontDoor:WaitForChild("Door"), "Open door", "Front door", 0.2, function()
	local bell = workspace:GetAttribute("Doorbell")
	if bell == "kid" then
		R.Act:FireServer("letIn")
	elseif bell == "package" then
		R.Act:FireServer("package")
	end
end)
local basement = world:WaitForChild("Basement")
prompt(basement:WaitForChild("StairsUp"), "Go upstairs", "Stairs", 0.3, function()
	R.Act:FireServer("upstairs")
end)
prompt(basement:WaitForChild("Ledger"), "Read", "The Larry Ledger", 0.3, function()
	R.Act:FireServer("ledger")
end)
local collarPrompt = prompt(basement:WaitForChild("AncientCollar"), "Take", "Ancient Collar", 1.5, function()
	R.Act:FireServer("collar")
end)
local waterPrompt: ProximityPrompt? = nil
local function setupDecor(m: Instance)
	if m.Name == "MoneyPlant" and not waterPrompt then
		local pot_ = m:WaitForChild("PlantPot", 5)
		if pot_ then
			waterPrompt = prompt(pot_, "Water", "Money Plant", 0.5, function()
				R.Act:FireServer("water")
			end)
		end
	end
end
local decorFolder = world:WaitForChild("Decor")
decorFolder.ChildAdded:Connect(setupDecor)
for _, m in decorFolder:GetChildren() do
	task.spawn(setupDecor, m)
end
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
local outageUntil = 0
local cookingUntil = 0
local inBasement = false
local outside = world:FindFirstChild("Outside")
local watcher = outside and outside:FindFirstChild("Watcher") :: BasePart?
local underGlow = door:FindFirstChild("UnderGlow") :: BasePart?

R.Fx.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "collect" then
		if c == player.UserId then
			playSound("Boop", 0.45, 1.5 + math.random() * 0.2)
			floatText(a + Vector3.new(0, 2, 0), "+" .. Data.money(b), Color3.fromRGB(120, 255, 140), 0.9)
		end
	elseif kind == "combo" then
		if c == player.UserId then
			local head = rig.p.Head.Position + Vector3.new(0, 2, 0)
			floatText(head, ("COMBO x%d! +%s"):format(a, Data.money(b)), Color3.fromRGB(255, 120, 200), 1.6)
			playSound("Combo", 0.7)
		end
	elseif kind == "say" then
		say(a)
	elseif kind == "levelup" then
		banner(("LARRY LEVEL %d!"):format(a), Color3.fromRGB(190, 130, 255))
		burst(b + Vector3.new(0, 4, 0), Color3.fromRGB(190, 130, 255), 50, 18)
		burst(b + Vector3.new(0, 4, 0), GOLD, 40, 14)
		playSound("Combo", 0.9, 0.8)
		larry.squishVel -= 8
	elseif kind == "pet" then
		playSound("Purr", 0.8, 1, a + Vector3.new(0, 2, 0))
		burst(a + Vector3.new(0, 4, 0), PINK, 10, 6)
		floatText(a + Vector3.new(0, 5, 0), "💗", PINK, 1.4)
	elseif kind == "pour" then
		playSound("Pour", 0.8, nil, a)
	elseif kind == "eat" then
		playSound("Crunch", 0.7, nil, a)
		burst(a + Vector3.new(0, 3, 0), Color3.fromRGB(255, 220, 150), 12, 6)
	elseif kind == "buy" then
		playSound("Cash", 0.8)
	elseif kind == "clean" then
		playSound("Swish", 0.7, nil, a)
		burst(a + Vector3.new(0, 1, 0), Color3.fromRGB(180, 230, 255), 14, 8)
	elseif kind == "scoop" then
		playSound("Swish", 0.7, 0.8, a)
	elseif kind == "hairball" then
		playSound("Hack", 0.9, nil, a + Vector3.new(0, 2, 0))
	elseif kind == "knock" then
		playSound("Thud", 0.9, nil, a)
	elseif kind == "zoomies" then
		playSound("Whoosh", 0.8, nil, a)
		playSound("Meow1", 0.7, 1.3, a)
	elseif kind == "hiss" then
		playSound("Hiss", 0.8, nil, a + Vector3.new(0, 2, 0))
	elseif kind == "income" then
		playSound("Boop", 0.3, 1.8)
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
		elseif a == "outage" then
			outageUntil = os.clock() + 12
			playSound("Thud", 0.8, 0.6)
			task.delay(5, function()
				playSound("Scratch", 0.9, 0.8, door:GetPivot().Position)
			end)
		end
	elseif kind == "note" then
		showNote(a)
	elseif kind == "cooking" then
		cookingUntil = os.clock() + (b or 3)
		playSound("Pour", 0.5, 0.7, a)
	elseif kind == "cooked" then
		local item = Data.ITEMS[a]
		local at = stove:GetPivot().Position + Vector3.new(0, 4, 0)
		floatText(at, item.icon .. " " .. item.name, if a == "BurntMush" then Color3.fromRGB(160, 120, 90) else GOLD, 1.3)
		burst(at, if a == "BurntMush" then Color3.fromRGB(70, 60, 50) else GOLD, 25, 8)
		playSound(if a == "BurntMush" then "Splat" else "Combo", 0.7)
	elseif kind == "water" then
		playSound("Pour", 0.6, 0.6, a)
		burst(a + Vector3.new(0, 3, 0), Color3.fromRGB(120, 190, 255), 18, 6)
	elseif kind == "fertilize" then
		playSound("Splat", 0.7, 0.8, a)
		burst(a + Vector3.new(0, 3, 0), Color3.fromRGB(130, 100, 60), 18, 6)
		floatText(a + Vector3.new(0, 5, 0), "3x GROWTH!", GREEN, 1)
	elseif kind == "grow" then
		burst(a + Vector3.new(0, 4, 0), GREEN, 14, 5)
	elseif kind == "mice" then
		playSound("Mrrp", 0.6, 2.2, a)
	elseif kind == "squeak" then
		playSound("Boop", 0.6, 2.6, a)
		burst(a, Color3.fromRGB(200, 200, 200), 8, 6)
	elseif kind == "gerald" then
		playSound("Sting", 0.5)
		playSound("Meow2", 0.8, 0.75, a)
	elseif kind == "shoo" then
		gerald.squishVel += 4
	elseif kind == "steal" then
		playSound("Boop", 0.6, 0.6, a)
		floatText(a + Vector3.new(0, 2, 0), "STOLEN!", Color3.fromRGB(255, 90, 90), 1)
	elseif kind == "geraldOut" then
		playSound(if b then "Combo" else "Meow2", 0.7, if b then 1 else 0.7, a)
		burst(a + Vector3.new(0, 2, 0), Color3.fromRGB(240, 190, 180), 20, 10)
	elseif kind == "doorbell" then
		playSound("Combo", 0.6, 0.5, a)
		task.delay(0.35, function()
			playSound("Combo", 0.6, 0.4, a)
		end)
	elseif kind == "kid" or kind == "door" or kind == "package" then
		playSound("Thud", 0.5, 1.3, a)
	end
end)

R.Tell.OnClientEvent:Connect(function(kind, a)
	if kind == "secret" then
		banner("SECRET FOUND!", GOLD)
		playSound("Sting", 0.6, 1.2)
	elseif kind == "basement" then
		inBasement = a == true
		if inBasement then
			playSound("Sting", 0.7, 0.8)
			toast("...", Color3.fromRGB(40, 20, 25))
		end
	elseif kind == "note" then
		showNote(a)
	end
end)

---------------------------------------------------------------- the room reacts
local lights: { Light } = {}
for _, d in world:GetDescendants() do
	if d:IsA("PointLight") and not d:IsDescendantOf(basement) then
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
local clockFace = clock and clock:FindFirstChild("Face") :: BasePart?
local tvScreen = furniture:FindFirstChild("TVScreen") :: BasePart?
local nextTv = 0
local plantLbl: BillboardGui? = nil

local function stepRoom(dt: number)
	local t = os.clock()
	local creepyAmt = if creepy or inBasement then 1 else 0
	if cc then
		cc.TintColor = Color3.fromRGB(255, 246, 236):Lerp(Color3.fromRGB(255, 150, 150), creepyAmt * 0.8)
		cc.Saturation = 0.12 - creepyAmt * 0.6
	end
	if music then
		music.Volume += ((0.3 * (1 - creepyAmt)) - music.Volume) * math.min(1, dt * 2)
	end
	if creepyMusic then
		creepyMusic.Volume += ((0.5 * creepyAmt) - creepyMusic.Volume) * math.min(1, dt * 2)
	end
	local out = t < outageUntil
	local flicker = (creepy and math.random() < 0.08) or t < flickerUntil
	for _, l in lights do
		l.Brightness = if out then 0 elseif flicker and math.random() < 0.6 then lightBase[l] * 0.1 else lightBase[l] * (1 - creepyAmt * 0.5)
	end
	larry.pose.glow = if out then 1 else larry.pose.glow
	if underGlow then
		underGlow.Transparency = if creepy or out then 0.1 + math.random() * 0.3 else 0.6
	end
	-- the bowl, the litter box, the clock, the TV, the stove, the plant
	local f = math.clamp((state:GetAttribute("Bowl") or 0) / 100, 0, 1)
	foodPart.Transparency = if f < 0.02 then 1 else 0
	foodPart.Size = Vector3.new(foodSize.X * (0.6 + 0.4 * f), foodSize.Y * (0.3 + 0.9 * f), foodSize.Z * (0.6 + 0.4 * f))
	foodPart.CFrame = foodCF + Vector3.new(0, -0.15 + 0.2 * f, 0)
	local litter = state:GetAttribute("Litter") or 0
	sand.Color = Color3.fromRGB(226, 214, 184):Lerp(Color3.fromRGB(120, 100, 70), litter / 100)
	scoopPrompt.Enabled = litter >= 15
	if hourHand and minuteHand and clockFace then
		local h = Lighting.ClockTime
		local center = clockFace.Position
		local function hand(p: BasePart, angle: number, len: number)
			p.CFrame = CFrame.new(center + Vector3.new(0.45, 0, 0)) * CFrame.Angles(-angle, 0, 0) * CFrame.new(0, len / 2, 0)
		end
		hand(hourHand, (h % 12) / 12 * math.pi * 2, 1.1)
		hand(minuteHand, (h % 1) * math.pi * 2, 1.5)
	end
	if tvScreen and t > nextTv then
		nextTv = t + 0.4 + math.random() * 0.8
		tvScreen.Color = Color3.fromHSV(math.random(), 0.4, 0.6)
	end
	flame.Transparency = if t < cookingUntil then 0.1 + math.random() * 0.3 else 1
	local bell = workspace:GetAttribute("Doorbell") or ""
	doorPrompt.Enabled = bell ~= ""
	doorPrompt.ActionText = if bell == "kid" then "Let them in" elseif bell == "package" then "Open package" else "Open door"
	collarPrompt.Enabled = not decode("Secrets").collar
	if waterPrompt then
		local wet = (state:GetAttribute("PlantWater") or 0) > now()
		waterPrompt.Enabled = not wet
		if not plantLbl then
			plantLbl = new("BillboardGui", { Size = UDim2.fromOffset(110, 30), StudsOffset = Vector3.new(0, 6.5, 0), AlwaysOnTop = true,
				MaxDistance = 70 }, waterPrompt.Parent)
			label(plantLbl :: any, { Size = UDim2.fromScale(1, 1), Text = "💧 thirsty", TextScaled = true })
		end
		(plantLbl :: BillboardGui).Enabled = not wet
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
	if os.clock() > bubbleUntil then
		bubble.Enabled = false
	end
	-- Gerald shows up only while he's here
	local active = geraldState:GetAttribute("Active") == true
	if active and not gerald.rig.model.Parent then
		gerald.rootPos = geraldState:GetAttribute("Pos") or gerald.rootPos
		gerald.rig.model.Parent = catFolder
	elseif not active and gerald.rig.model.Parent then
		gerald.rig.model.Parent = nil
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
	levelLbl.Text = "LV " .. (state:GetAttribute("Level") or 1)
	local xp, need = state:GetAttribute("XP") or 0, state:GetAttribute("XPNext") or 40
	xpFill.Size = xpFill.Size:Lerp(UDim2.fromScale(math.clamp(xp / need, 0, 1), 1), math.min(1, dt * 6))
	if os.clock() - lastClickT > Data.CLICK.comboGap then
		combo = 0
		comboLbl.Text = ""
	end
end

RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(stepCat, larry, dt)
	if not ok then
		warn("[Larry] " .. tostring(err))
	end
	if gerald.rig.model.Parent then
		ok, err = pcall(stepCat, gerald, dt)
		if not ok then
			warn("[Larry] gerald " .. tostring(err))
		end
	end
	ok, err = pcall(stepBills, dt)
	if not ok then
		warn("[Larry] bills " .. tostring(err))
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
	toast("This is Larry. Tap him and he drops cash! 💵 Walk over it to grab it.", Color3.fromRGB(60, 160, 90))
	task.wait(4.5)
	toast("Shop on the COMPUTER (by the TV). Cook on the STOVE. Keep him fed, clean and happy...", Color3.fromRGB(70, 60, 110))
end)
