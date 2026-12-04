-- Raise a Larry client: draws and animates Larry (and Gerald), money bills that pop out and wait to be picked up,
-- care bars and Larry's level, the computer (LarryMart.exe: food, helpers, upgrades, furniture, recipes, secrets),
-- the pantry and the things you carry, the pot on the stove, the helpers walking around, the quest and its arrow,
-- the calendar and Larry's birthday, starving (and exploding), speech bubbles, mice, visitors, music and sounds,
-- and the things that happen when he's neglected... or at night.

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
local Props = require(ReplicatedStorage:WaitForChild("LarryProps"))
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
local toastHolder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.fromOffset(400, 140), BackgroundTransparency = 1 }, gui)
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
	if cat.isLarry then
		-- after he explodes he's gone until you adopt him again
		if st:GetAttribute("Dead") then
			cat.rig.model.Parent = nil
			return
		elseif not cat.rig.model.Parent then
			cat.rig.model.Parent = catFolder
			cat.rootPos = st:GetAttribute("Pos") or cat.rootPos
		end
	end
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
	local shake = 0
	local starveEnd = if cat.isLarry then (st:GetAttribute("StarveEnd") or 0) else 0
	if starveEnd > 0 then
		-- starving: he swells up, trembles and groans
		local k = math.clamp(1 - (starveEnd - t) / Data.STARVE.seconds, 0, 1)
		tg.scale *= 1 + 0.55 * k
		tg.earsBack = math.max(tg.earsBack, 0.7)
		tg.eyesOpen = math.min(tg.eyesOpen, 0.45 + 0.4 * k)
		tg.mouth = math.max(tg.mouth, 0.25 + 0.25 * math.sin(t * 7))
		tg.tailPuff = math.max(tg.tailPuff, k)
		shake = 0.03 + 0.22 * k * k
	end
	if not cat.isLarry then
		tg.eyesOpen = math.min(tg.eyesOpen, 0.5) -- Gerald is always this smug
	end
	local speed = if moving then (st:GetAttribute("Speed") or 7) else 0
	local pose = cat.pose
	pose.phase += dt * speed * 1.35 / tg.scale
	pose.t = t
	local lift = if action == "ride" then 0.6 else 0
	local jitter = if shake > 0 then Vector3.new((math.random() - 0.5) * shake, 0, (math.random() - 0.5) * shake) else Vector3.zero
	local root = CFrame.new(cat.rootPos + jitter + Vector3.new(0, lift, 0)) * CFrame.Angles(0, cat.rootYaw, 0)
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
local shelfFolder = new("Folder", { Name = "PantryItems" }, workspace)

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
	local include: { Instance } = { catFolder, shelfFolder }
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
	elseif inst:IsDescendantOf(shelfFolder) then
		local m = inst:FindFirstAncestorOfClass("Model")
		local name = m and m:GetAttribute("Item")
		local hrp = myHrp()
		if name and hrp and (hrp.Position - inst.Position).Magnitude > 16 then
			toast("Walk up to the PANTRY to take it.", Color3.fromRGB(70, 60, 110))
		elseif name then
			R.Act:FireServer("take", name)
		end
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

---------------------------------------------------------------- holding things (take from the pantry; use it somewhere)
local pantry, stepHeld
do
	local heldModel: Model? = nil
	local heldName = ""
	local holdLbl = label(gui, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(300, 44),
		BackgroundColor3 = Color3.fromRGB(60, 50, 80), BackgroundTransparency = 0.1, TextSize = 18, Visible = false, Text = "" })
	corner(holdLbl, 12)
	local putBackBtn = button(holdLbl, "PUT BACK", Color3.fromRGB(150, 150, 160), UDim2.fromOffset(96, 34))
	putBackBtn.AnchorPoint = Vector2.new(1, 0.5)
	putBackBtn.Position = UDim2.new(1, -5, 0.5, 0)
	putBackBtn.Activated:Connect(function()
		R.Act:FireServer("putBack")
	end)
	local function hintFor(name: string): string
		local item = Data.ITEMS[name]
		if not item then
			return ""
		end
		if item.kind == "food" then
			return "→ pour it in Larry's BOWL"
		elseif item.kind == "ingredient" then
			return "→ put it in the POT on the stove"
		elseif name == "Fertilizer" then
			return "→ give it to the MONEY PLANT"
		end
		return "→ walk up to Larry and feed him"
	end
	local function refreshHeld()
		local name = player:GetAttribute("Holding") or ""
		if name == heldName then
			return
		end
		heldName = name
		if heldModel then
			heldModel:Destroy()
			heldModel = nil
		end
		holdLbl.Visible = name ~= ""
		if name ~= "" then
			local item = Data.ITEMS[name]
			holdLbl.Text = ("  %s %s %s"):format(item.icon, item.name, hintFor(name))
			holdLbl.TextXAlignment = Enum.TextXAlignment.Left
			holdLbl.Size = UDim2.fromOffset(math.max(300, #holdLbl.Text * 8 + 110), 44)
			heldModel = Props.item(name)
			heldModel.Parent = workspace
			pop(holdLbl)
		end
	end
	player:GetAttributeChangedSignal("Holding"):Connect(refreshHeld)
	function stepHeld()
		if not heldModel then
			return
		end
		local char = player.Character
		local hand = char and (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm"))
		if hand and hand:IsA("BasePart") then
			Props.place(heldModel, hand.CFrame * CFrame.new(0, -0.6, -0.5))
		end
	end

	---------------------------------------------------------------- the pantry: what you bought sits on the shelves
	pantry = furniture:WaitForChild("Pantry")
	local slots: { BasePart } = {}
	for i = 1, 16 do
		local s = pantry:FindFirstChild("Slot" .. i)
		if s and s:IsA("BasePart") then
			slots[i] = s
		end
	end
	local function item_icon(n: string): string
		return Data.ITEMS[n].icon
	end
	local PANTRY_ORDER = { "Kibble", "Tuna", "Salmon", "Catnip", "Fish", "Milk", "Egg", "Flour", "Cheese", "MysteryMeat", "Fertilizer" }
	local shelfItems: { [string]: { model: Model, prompt: ProximityPrompt, count: TextLabel, slot: number } } = {}
	local function refreshPantry()
		local inv = decode("Inv")
		local list = {}
		for _, n in PANTRY_ORDER do
			if (inv[n] or 0) > 0 then
				table.insert(list, n)
			end
		end
		for _, n in Data.FEEDABLE do
			if Data.ITEMS[n].kind == "dish" and (inv[n] or 0) > 0 then
				table.insert(list, n)
			end
		end
		local keep = {}
		for i, n in list do
			if i > #slots then
				break
			end
			keep[n] = true
			local e = shelfItems[n]
			if not e or e.slot ~= i then
				if e then
					e.model:Destroy()
				end
				local m = Props.item(n)
				m:SetAttribute("Item", n)
				m.Parent = shelfFolder
				Props.place(m, slots[i].CFrame)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						d.CanQuery = true -- tap it to take it
					end
				end
				local anchor = m.PrimaryPart :: BasePart
				local item = Data.ITEMS[n]
				local pr = new("ProximityPrompt", { ActionText = "Take", ObjectText = item.name, HoldDuration = 0, KeyboardKeyCode = Enum.KeyCode.E,
					MaxActivationDistance = 9, RequiresLineOfSight = false, Style = Enum.ProximityPromptStyle.Default }, anchor)
				pr.Triggered:Connect(function()
					R.Act:FireServer("take", n)
				end)
				local g = new("BillboardGui", { Size = UDim2.fromOffset(64, 22), StudsOffset = Vector3.new(0, 1.5, 0), MaxDistance = 30 }, anchor)
				local cl = label(g, { Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "" })
				e = { model = m, prompt = pr, count = cl, slot = i }
				shelfItems[n] = e
			end
			e.count.Text = item_icon(n) .. " x" .. inv[n]
		end
		for n, e in shelfItems do
			if not keep[n] then
				e.model:Destroy()
				shelfItems[n] = nil
			end
		end
	end
	player:GetAttributeChangedSignal("Inv"):Connect(refreshPantry)
	refreshPantry()
end

---------------------------------------------------------------- the computer: LarryMart.exe
local pc, openPc
do
	pc = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.new(0.96, 0, 0.88, 0),
		BackgroundColor3 = Color3.fromRGB(235, 238, 245), Visible = false, ZIndex = 20 }, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(600, 660) }, pc)
	corner(pc, 10)
	stroke(pc, Color3.fromRGB(30, 40, 70), 4)
	local titleBar = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = Color3.fromRGB(40, 90, 170), ZIndex = 21 }, pc)
	corner(titleBar, 10)
	local pcMoney = label(titleBar, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -70, 1, 0), Text = "🐈‍⬛ LarryMart.exe", TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
	local closePc = button(titleBar, "✕", Color3.fromRGB(220, 70, 80), UDim2.fromOffset(36, 32))
	closePc.AnchorPoint = Vector2.new(1, 0.5)
	closePc.Position = UDim2.new(1, -6, 0.5, 0)
	closePc.ZIndex = 23
	local tabsFrame = new("Frame", { Position = UDim2.fromOffset(8, 46), Size = UDim2.new(1, -16, 0, 74), BackgroundTransparency = 1,
		ZIndex = 21 }, pc)
	new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 34), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder },
		tabsFrame)
	local pcList = new("ScrollingFrame", { Position = UDim2.fromOffset(10, 126), Size = UDim2.new(1, -20, 1, -136), BackgroundTransparency = 1,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, BorderSizePixel = 0, ZIndex = 21 }, pc)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, pcList)
	local pcTab = "FOOD"
	local tabButtons: { [string]: TextButton } = {}

	local function clearList()
		for _, c in pcList:GetChildren() do
			if not c:IsA("UIListLayout") then
				c:Destroy()
			end
		end
	end
	local function header(text: string, order: number)
		label(pcList, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, TextColor3 = Color3.fromRGB(60, 70, 110),
			TextSize = 17, TextWrapped = true, TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = order, ZIndex = 22 })
	end
	local function stars(n: number, max: number): string
		return string.rep("★", n) .. string.rep("☆", max - n)
	end
	local function card(order: number, icon: string, title: string, desc: string, btnText: string?, btnColor: Color3?, onClick: (() -> ())?,
		highlight: boolean?)
		local c = new("Frame", { Size = UDim2.new(1, -8, 0, 84), BackgroundColor3 = if highlight then Color3.fromRGB(255, 248, 210) else WHITE,
			LayoutOrder = order, ZIndex = 22 }, pcList)
		corner(c, 12)
		stroke(c, if highlight then GOLD else Color3.fromRGB(210, 215, 230), if highlight then 3 else 2)
		label(c, { Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(60, 60), Text = icon, TextScaled = true, TextStrokeTransparency = 1,
			ZIndex = 23 })
		label(c, { Position = UDim2.fromOffset(74, 5), Size = UDim2.new(1, -196, 0, 26), Text = title, TextColor3 = INK, TextStrokeTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, ZIndex = 23 })
		label(c, { Position = UDim2.fromOffset(74, 32), Size = UDim2.new(1, -196, 0, 48), Text = desc, TextColor3 = Color3.fromRGB(90, 90, 105),
			TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true,
			TextSize = 14, Font = Enum.Font.GothamMedium, ZIndex = 23 })
		if highlight then
			label(c, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, -2), Size = UDim2.fromOffset(110, 18),
				Text = "⭐ RECOMMENDED", TextScaled = true, TextColor3 = Color3.fromRGB(200, 140, 0), TextStrokeTransparency = 1, ZIndex = 24 })
		end
		if btnText then
			local b = button(c, btnText, btnColor or GREEN, UDim2.fromOffset(108, 50))
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, -10, 0.5, 4)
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
	local function buy(name: string)
		R.Buy:FireServer(name)
		task.delay(0.35, function()
			if pc.Visible then
				buildPc()
			end
		end)
	end
	local function priceBtn(price: number?): (string, Color3)
		if not price then
			return "MAX", Color3.fromRGB(150, 150, 160)
		end
		local money = player:GetAttribute("Money") or 0
		return Data.money(price), if money >= price then GREEN else Color3.fromRGB(200, 165, 165)
	end
	local function tiers(): { [string]: number }
		local ok, v = pcall(function()
			return HttpService:JSONDecode(state:GetAttribute("Tiers") or "{}")
		end)
		return if ok and type(v) == "table" then v else {}
	end
	local function staffLv(): { [string]: number }
		local ok, v = pcall(function()
			return HttpService:JSONDecode(state:GetAttribute("Staff") or "{}")
		end)
		return if ok and type(v) == "table" then v else {}
	end
	-- the cheapest useful thing you can afford next
	local function recommended(): string?
		local money = player:GetAttribute("Money") or 0
		local best, bestPrice = nil, math.huge
		local tr, sl = tiers(), staffLv()
		for name, up in Data.UPGRADES do
			local nt = up.tiers[(tr[name] or 0) + 1]
			if nt and nt.price < bestPrice and nt.price <= money * 1.5 then
				best, bestPrice = name, nt.price
			end
		end
		for name, st in Data.STAFF do
			local lvl = sl[name] or 0
			local price = if lvl == 0 then st.hire else st.upgrade[lvl]
			if price and price < bestPrice and price <= money * 1.5 then
				best, bestPrice = name, price
			end
		end
		return best
	end

	local function foodTab()
		local inv = decode("Inv")
		local order = 0
		header("Bought food appears on the PANTRY shelf in the kitchen. Take it, then pour it in Larry's bowl.", 0)
		for _, section in Data.FOOD_SHOP do
			order += 1
			header(section.title, order)
			for _, name in section.items do
				order += 1
				local item = Data.ITEMS[name]
				local txt, col = priceBtn(item.price)
				card(order, item.icon, item.name .. (if (inv[name] or 0) > 0 then ("  (have %d)"):format(inv[name]) else ""), item.desc or "", txt, col,
					function()
						buy(name)
					end)
			end
		end
	end
	local function helpersTab()
		local sl = staffLv()
		local rec = recommended()
		header("Helpers walk around and do chores for you. Each level makes them faster and teaches them something new.", 0)
		for i, name in Data.STAFF_ORDER do
			local st = Data.STAFF[name]
			local lvl = sl[name] or 0
			local price = if lvl == 0 then st.hire elseif lvl < 5 then st.upgrade[lvl] else nil
			local txt, col = priceBtn(price)
			local desc = if lvl == 0 then ("Hire: %s"):format(st.does[1])
				elseif lvl < 5 then ("Level %d now. Next: %s"):format(lvl, st.does[lvl + 1]) else "Fully trained!"
			card(i, st.icon, ("%s  %s"):format(st.name, stars(lvl, 5)), desc, if lvl == 0 then "HIRE " .. txt elseif price then txt else "MAX", col,
				function()
					if price then
						buy(name)
					end
				end, rec == name)
		end
	end
	local function upgradesTab()
		local tr = tiers()
		local rec = recommended()
		header("Each upgrade has levels. Buy them in order; every level is better.", 0)
		for i, name in Data.UPGRADE_ORDER do
			local up = Data.UPGRADES[name]
			local lvl = tr[name] or 0
			local nt = up.tiers[lvl + 1]
			local cur = up.tiers[lvl]
			local txt, col = priceBtn(nt and nt.price)
			local desc = (if cur then ("Now: %s (%s)."):format(cur.name, cur.desc) else up.what .. ".")
				.. (if nt then (" Next: %s, %s"):format(nt.name, nt.desc) else " Maxed out!")
			card(i, up.icon, ("%s  %s"):format(up.name, stars(lvl, #up.tiers)), desc, txt, col, function()
				if nt then
					buy(name)
				end
			end, rec == name)
		end
	end
	local function stuffTab()
		local owned = string.split(state:GetAttribute("Owned") or "", ",")
		header("Furniture for Larry's apartment.", 0)
		for i, name in Data.STUFF do
			local item = Data.ITEMS[name]
			local have = table.find(owned, name) ~= nil
			local txt, col = priceBtn(item.price)
			card(i, item.icon, item.name, item.desc, if have then "OWNED" else txt, if have then Color3.fromRGB(150, 150, 160) else col, function()
				if not have then
					buy(name)
				end
			end)
		end
	end
	local function recipeTab()
		local found = decode("Recipes")
		header("Take ingredients from the PANTRY, put up to 3 in the POT on the stove, then cook. Find the recipes!", 1)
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
	local TABS = { { "FOOD", "🍗 FOOD", foodTab }, { "HELPERS", "👵 HELPERS", helpersTab }, { "UPGRADES", "⬆️ UPGRADES", upgradesTab },
		{ "STUFF", "🛋️ STUFF", stuffTab }, { "RECIPES", "📖 RECIPES", recipeTab }, { "SECRETS", "🔒 SECRETS", secretTab } }
	buildPc = function()
		clearList()
		pcMoney.Text = "🐈‍⬛ LarryMart.exe     💵 " .. Data.money(player:GetAttribute("Money") or 0)
		for _, tab in TABS do
			local b = tabButtons[tab[1]]
			b.BackgroundColor3 = if tab[1] == pcTab then Color3.fromRGB(40, 90, 170) else Color3.fromRGB(140, 150, 175)
			if tab[1] == pcTab then
				tab[3]()
			end
		end
	end
	for i, tab in TABS do
		local b = button(tabsFrame, tab[2], Color3.fromRGB(140, 150, 175), UDim2.new())
		b.LayoutOrder = i
		b.ZIndex = 22
		b.Activated:Connect(function()
			pcTab = tab[1]
			buildPc()
			playSound("Tap", 0.4)
		end)
		tabButtons[tab[1]] = b
	end
	function openPc()
		pc.Visible = true
		buildPc()
		playSound("Tap", 0.5)
	end
	closePc.Activated:Connect(function()
		pc.Visible = false
	end)
	player:GetAttributeChangedSignal("Money"):Connect(function()
		if pc.Visible then
			buildPc()
		end
	end)
	-- tools/test_client.luau drives the tabs through this (nil for real players)
	if _G.LARRY_TEST then
		_G.LARRY_TEST.pc = { open = openPc, tab = function(name: string)
			pcTab = name
			buildPc()
		end }
	end
end

---------------------------------------------------------------- the stove: ingredients go in a real pot
local stove, flame, potPart, cookingUntil, potCount
do
	stove = world:WaitForChild("Stove")
	flame = stove:WaitForChild("Flame") :: BasePart
	potPart = stove:WaitForChild("Pot") :: BasePart
	local potFolder = new("Folder", { Name = "PotItems" }, workspace)
	local potGui = new("BillboardGui", { Size = UDim2.fromOffset(170, 34), StudsOffset = Vector3.new(0, 2.6, 0), MaxDistance = 45,
		Enabled = false }, potPart)
	local potLbl = label(potGui, { Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "", BackgroundTransparency = 0.2,
		BackgroundColor3 = Color3.fromRGB(60, 50, 80) })
	corner(potLbl, 10)
	local potShown = "-"
	cookingUntil = 0
	function potCount(): number
		local s = workspace:GetAttribute("Pot") or ""
		return if s == "" then 0 else #string.split(s, ",")
	end
	local function refreshPot()
		local s = workspace:GetAttribute("Pot") or ""
		if s == potShown then
			return
		end
		local grew = #s > #potShown and potShown ~= "-"
		potShown = s
		potFolder:ClearAllChildren()
		local list = if s == "" then {} else string.split(s, ",")
		local icons = {}
		for i, n in list do
			local item = Data.ITEMS[n]
			if item then
				table.insert(icons, item.icon)
				local m = Props.item(n)
				m.Parent = potFolder
				local a = i * 2.2
				Props.place(m, CFrame.new(potPart.Position + Vector3.new(math.cos(a) * 0.35, 0.3 + i * 0.14, math.sin(a) * 0.35))
					* CFrame.Angles(0.5, a, 0.35))
			end
		end
		potGui.Enabled = #list > 0
		potLbl.Text = ("🍲 %s  (%d/3)"):format(table.concat(icons, "+"), #list)
		if grew then
			pop(potLbl)
			playSound("Pour", 0.45, 1.4, potPart.Position)
			burst(potPart.Position + Vector3.new(0, 1, 0), Color3.fromRGB(220, 240, 255), 8, 5)
		end
	end
	workspace:GetAttributeChangedSignal("Pot"):Connect(refreshPot)
	refreshPot()
end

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
local holdingItem, goesInPot, bowls, foodPart, foodSize, foodCF, litterBox, sand, scoopPrompt, door, desk, doorPrompt, basement, collarPrompt, waterPrompt, plantPot, stepPrompts
do
	local HINT = Color3.fromRGB(70, 60, 110)
	local BAD = Color3.fromRGB(190, 70, 80)
	local function prompt(parent: Instance, action: string, object: string, hold: number, onTrigger: () -> ()): ProximityPrompt
		local p = new("ProximityPrompt", { ActionText = action, ObjectText = object, HoldDuration = hold, KeyboardKeyCode = Enum.KeyCode.E,
			MaxActivationDistance = 12, RequiresLineOfSight = false }, parent)
		p.Triggered:Connect(onTrigger)
		return p
	end
	function holdingItem(): (string, any)
		local n = player:GetAttribute("Holding") or ""
		return n, Data.ITEMS[n]
	end
	function goesInPot(n: string, item: any): boolean
		return item ~= nil and (item.kind == "ingredient" or n == "Catnip")
	end
	-- the bowl: pour the food you're holding
	bowls = furniture:WaitForChild("Bowls")
	foodPart = bowls:WaitForChild("Food") :: BasePart
	foodSize = foodPart.Size
	foodCF = foodPart.CFrame
	local bowlPrompt = prompt(bowls:WaitForChild("FoodBowl"), "Fill bowl", "Larry's bowl", 0, function()
		local n, item = holdingItem()
		if item and item.kind == "food" then
			R.Feed:FireServer(n)
		elseif item and (item.kind == "dish" or item.kind == "treat") then
			toast(("Walk up to Larry and feed him the %s."):format(item.name), HINT)
		elseif item then
			toast("That doesn't go in the bowl.", BAD)
		else
			toast("Take food from the PANTRY first (the shelves in the kitchen), then pour it here.", HINT)
		end
	end)
	-- Larry: feed him what you're holding (treats and dishes)
	local feedPrompt = new("ProximityPrompt", { ActionText = "Feed", ObjectText = "Larry", HoldDuration = 0, KeyboardKeyCode = Enum.KeyCode.F,
		MaxActivationDistance = 12, RequiresLineOfSight = false, UIOffset = Vector2.new(0, 40), Enabled = false }, rig.p.Head)
	feedPrompt.Triggered:Connect(function()
		local n = holdingItem()
		if n ~= "" then
			R.Feed:FireServer(n)
		end
	end)
	litterBox = furniture:WaitForChild("LitterBox")
	sand = litterBox:WaitForChild("Sand") :: BasePart
	scoopPrompt = prompt(litterBox:WaitForChild("Box"), "Scoop", "Litter box", 0.8, function()
		R.Scoop:FireServer()
	end)
	door = world:WaitForChild("BasementDoor")
	prompt(door:WaitForChild("Door"), "Open", "Basement", 0.3, function()
		R.Door:FireServer()
	end)
	desk = world:WaitForChild("ComputerDesk")
	prompt(desk:WaitForChild("Computer"), "Use computer", "LarryMart.exe", 0, openPc)
	-- the stove: add what you're holding to the pot, then cook
	local cooktop = stove:WaitForChild("Cooktop")
	local addPrompt = prompt(cooktop, "Add to pot", "Stove", 0, function()
		R.Act:FireServer("addPot")
	end)
	local cookPrompt = prompt(cooktop, "Cook!", "Pot", 0.6, function()
		R.Act:FireServer("cookPot")
	end)
	cookPrompt.KeyboardKeyCode = Enum.KeyCode.F
	cookPrompt.UIOffset = Vector2.new(0, 60)
	local stoveHint = prompt(cooktop, "Cook", "Stove", 0, function()
		toast("Take ingredients from the PANTRY and put them in the pot (up to 3). Recipes are on the computer.", HINT)
	end)
	prompt(furniture:WaitForChild("CouchBase"), "Search cushions", "Couch", 0.8, function()
		R.Act:FireServer("search")
	end)
	local frontDoor = world:WaitForChild("FrontDoor")
	doorPrompt = prompt(frontDoor:WaitForChild("Door"), "Open door", "Front door", 0.2, function()
		local bell = workspace:GetAttribute("Doorbell")
		if bell == "kid" then
			R.Act:FireServer("letIn")
		elseif bell == "package" then
			R.Act:FireServer("package")
		end
	end)
	basement = world:WaitForChild("Basement")
	prompt(basement:WaitForChild("StairsUp"), "Go upstairs", "Stairs", 0.3, function()
		R.Act:FireServer("upstairs")
	end)
	prompt(basement:WaitForChild("Ledger"), "Read", "The Larry Ledger", 0.3, function()
		R.Act:FireServer("ledger")
	end)
	collarPrompt = prompt(basement:WaitForChild("AncientCollar"), "Take", "Ancient Collar", 1.5, function()
		R.Act:FireServer("collar")
	end)
	-- the Money Plant: water it, or give it fertilizer from the litter box
	waterPrompt = nil
	plantPot = nil
	local function setupDecor(m: Instance)
		if m.Name == "MoneyPlant" and not waterPrompt then
			local pot_ = m:WaitForChild("PlantPot", 5)
			if pot_ and pot_:IsA("BasePart") then
				plantPot = pot_
				waterPrompt = prompt(pot_, "Water", "Money Plant", 0.5, function()
					if holdingItem() == "Fertilizer" then
						R.Act:FireServer("fertilize")
					else
						R.Act:FireServer("water")
					end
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
	-- birthday presents and the cake
	local function setupGift(g: Instance)
		if g:IsA("BasePart") then
			prompt(g, "Open present", "🎁", 0.4, function()
				R.Act:FireServer("gift", g)
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal("Gift"):Connect(setupGift)
	for _, g in CollectionService:GetTagged("Gift") do
		setupGift(g)
	end
	local function setupCake(c: Instance)
		if not c:IsA("BasePart") then
			return
		end
		prompt(c, "Give Larry the cake", "🎂 Birthday cake", 0.5, function()
			R.Act:FireServer("cake")
		end)
		-- candles
		local top = c.Position + Vector3.new(0, c.Size.X / 2, 0)
		for k = 1, 3 do
			local a = k * 2.1
			local at = top + Vector3.new(math.cos(a) * 0.7, 0.35, math.sin(a) * 0.7)
			new("Part", { Name = "Candle", Size = Vector3.new(0.15, 0.7, 0.15), CFrame = CFrame.new(at), Anchored = true, CanCollide = false,
				CanQuery = false, Color = Color3.fromHSV(k / 3, 0.5, 1) }, c)
			local fl = new("Part", { Name = "CandleFlame", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.22,
				CFrame = CFrame.new(at + Vector3.new(0, 0.45, 0)), Anchored = true, CanCollide = false, CanQuery = false,
				Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 190, 70) }, c)
			new("PointLight", { Color = Color3.fromRGB(255, 190, 120), Range = 6, Brightness = 1 }, fl)
		end
	end
	CollectionService:GetInstanceAddedSignal("Cake"):Connect(setupCake)
	for _, c in CollectionService:GetTagged("Cake") do
		setupCake(c)
	end

	-- which prompts show depends on what you're holding
	function stepPrompts()
		local n, item = holdingItem()
		local food = item ~= nil and item.kind == "food"
		bowlPrompt.ActionText = if food then "Pour " .. item.name else "Fill bowl"
		feedPrompt.Enabled = item ~= nil and (item.kind == "dish" or item.kind == "treat")
		feedPrompt.ActionText = if item then "Feed " .. item.name else "Feed"
		local pc_ = potCount()
		local cooking = os.clock() < cookingUntil
		addPrompt.Enabled = goesInPot(n, item) and pc_ < 3 and not cooking
		addPrompt.ActionText = if item then ("Add %s to pot"):format(item.name) else "Add to pot"
		cookPrompt.Enabled = pc_ > 0 and not cooking
		cookPrompt.ActionText = ("Cook! (%d in pot)"):format(pc_)
		stoveHint.Enabled = not addPrompt.Enabled and not cookPrompt.Enabled and not cooking
		if waterPrompt then
			local fert = n == "Fertilizer"
			local wet = (state:GetAttribute("PlantWater") or 0) > now()
			waterPrompt.Enabled = fert or not wet
			waterPrompt.ActionText = if fert then "Fertilize" else "Water"
		end
	end
end

---------------------------------------------------------------- helpers walking around (Grandma Ruth, Mop-Bot 3000, Sir Barnaby)
local stepHelpers
do
	local staffFolder = workspace:WaitForChild("Staff")
	local helperFolder = new("Folder", { Name = "Helpers" }, workspace)
	type Helper = { rig: any, pos: Vector3, yaw: number, phase: number, tagLbl: TextLabel, carryLbl: TextLabel, tier: number }
	local helpers: { [Instance]: Helper } = {}
	local function addHelper(f: Instance)
		if helpers[f] or not Data.STAFF[f.Name] then
			return
		end
		local hr = Props.staff(f.Name)
		hr.model.Parent = helperFolder
		local tag = new("BillboardGui", { Size = UDim2.fromOffset(180, 48), StudsOffset = Vector3.new(0, 2.6, 0), AlwaysOnTop = true,
			MaxDistance = 70 }, hr.p.Head)
		local tagLbl = label(tag, { Size = UDim2.new(1, 0, 0.55, 0), TextScaled = true, Text = "" })
		local carryLbl = label(tag, { Position = UDim2.fromScale(0, 0.55), Size = UDim2.new(1, 0, 0.45, 0), TextScaled = true, Text = "",
			TextColor3 = Color3.fromRGB(140, 255, 150) })
		local p = f:GetAttribute("Pos") or Vector3.zero
		helpers[f] = { rig = hr, pos = p, yaw = f:GetAttribute("Yaw") or 0, phase = 0, tagLbl = tagLbl, carryLbl = carryLbl, tier = -1 }
		burst(p + Vector3.new(0, 3, 0), WHITE, 25, 10)
	end
	staffFolder.ChildAdded:Connect(addHelper)
	staffFolder.ChildRemoved:Connect(function(f)
		local h = helpers[f]
		if h then
			h.rig.model:Destroy()
			helpers[f] = nil
		end
	end)
	for _, f in staffFolder:GetChildren() do
		addHelper(f)
	end
	function stepHelpers(dt: number)
		local t = now()
		for f, h in helpers do
			local from = f:GetAttribute("From") or h.pos
			local to = f:GetAttribute("To") or h.pos
			local speed = f:GetAttribute("Speed") or 6
			local goal, moving = f:GetAttribute("Pos") or h.pos, false
			if f:GetAttribute("Moving") then
				local dist = (to - from).Magnitude
				if dist > 0.01 then
					local k = math.clamp((t - (f:GetAttribute("MoveStart") or t)) * speed / dist, 0, 1)
					goal, moving = from:Lerp(to, k), k < 1
				else
					goal = to
				end
			end
			if (goal - h.pos).Magnitude > 12 then
				h.pos = goal
			else
				h.pos = h.pos:Lerp(goal, math.min(1, dt * 12))
			end
			h.yaw += angleDiff(h.yaw, f:GetAttribute("Yaw") or h.yaw) * math.min(1, dt * 8)
			if moving then
				h.phase += dt * speed * 1.5
			end
			local action = if moving then "walk" else (f:GetAttribute("Action") or "idle")
			local root = CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0)
			Rig.apply(h.rig, Props.poseStaff(h.rig, root, { walk = if moving then 1 else 0, phase = h.phase, action = action, t = t }))
			local tier = f:GetAttribute("Tier") or 1
			if tier ~= h.tier then
				h.tier = tier
				local st = Data.STAFF[f.Name]
				h.tagLbl.Text = ("%s %s %s"):format(st.icon, st.name, string.rep("★", tier))
			end
			h.carryLbl.Text = f:GetAttribute("Carry") or ""
		end
	end
end

---------------------------------------------------------------- guidance: the quest, a glowing trail to where it happens, labels on things
local inBasement, showSaved, stepGuide, calBoard
do
	inBasement = false
	local saveFrame = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10), Size = UDim2.fromOffset(132, 40),
		BackgroundColor3 = Color3.fromRGB(40, 35, 60), BackgroundTransparency = 0.15, Visible = false }, gui)
	corner(saveFrame, 12)
	local saveIconLbl = label(saveFrame, { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(36, 36), Text = "💾", TextScaled = true,
		TextStrokeTransparency = 1 })
	local saveTextLbl = label(saveFrame, { Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -46, 1, 0), Text = "Saving...", TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left })
	local saveN = 0
	function showSaved()
		saveN += 1
		local my = saveN
		saveFrame.Visible = true
		saveFrame.BackgroundTransparency = 0.15
		saveIconLbl.TextTransparency = 0
		saveTextLbl.TextTransparency = 0
		saveTextLbl.TextStrokeTransparency = 0.5
		saveIconLbl.Text = "💾"
		saveTextLbl.Text = "Saving..."
		saveIconLbl.Rotation = 0
		TweenService:Create(saveIconLbl, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Rotation = 360 }):Play()
		task.delay(0.9, function()
			if my ~= saveN then
				return
			end
			saveIconLbl.Text = "✅"
			saveTextLbl.Text = "Saved!"
			pop(saveFrame, 1.1)
			task.delay(1.6, function()
				if my ~= saveN then
					return
				end
				local ti = TweenInfo.new(0.5)
				TweenService:Create(saveFrame, ti, { BackgroundTransparency = 1 }):Play()
				TweenService:Create(saveIconLbl, ti, { TextTransparency = 1 }):Play()
				TweenService:Create(saveTextLbl, ti, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				task.delay(0.55, function()
					if my == saveN then
						saveFrame.Visible = false
					end
				end)
			end)
		end)
	end

	local questFrame = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 56), Size = UDim2.fromOffset(300, 58),
		BackgroundColor3 = Color3.fromRGB(255, 250, 225) }, gui)
	corner(questFrame, 14)
	local questStroke = new("UIStroke", { Color = GOLD, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, questFrame)
	local questLbl = label(questFrame, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 34), TextScaled = true, TextWrapped = true,
		TextColor3 = INK, TextStrokeTransparency = 1, Text = "", TextXAlignment = Enum.TextXAlignment.Left })
	local questBack = new("Frame", { Position = UDim2.new(0, 10, 1, -14), Size = UDim2.new(1, -20, 0, 8),
		BackgroundColor3 = Color3.fromRGB(225, 215, 190) }, questFrame)
	corner(questBack, 4)
	local questFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD }, questBack)
	corner(questFill, 4)

	local trailFolder = new("Folder", { Name = "GuideTrail" }, workspace)
	local DOTS = 9
	local dots: { BasePart } = {}
	for i = 1, DOTS do
		dots[i] = new("Part", { Name = "Dot", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.55, Anchored = true, CanCollide = false,
			CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = GOLD, Transparency = 1 }, trailFolder)
	end
	local marker = new("Part", { Name = "Marker", Size = Vector3.one * 1.1, Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = GOLD, Transparency = 1 }, trailFolder)
	local markerGui = new("BillboardGui", { Size = UDim2.fromOffset(140, 30), StudsOffset = Vector3.new(0, 1.6, 0), AlwaysOnTop = true,
		MaxDistance = 300, Enabled = false }, marker)
	local markerLbl = label(markerGui, { Size = UDim2.fromScale(1, 1), Text = "", TextScaled = true, TextColor3 = GOLD, TextStrokeTransparency = 0 })

	local calModel = furniture:WaitForChild("Calendar")
	calBoard = calModel:WaitForChild("CalendarBoard") :: BasePart
	local function partTop(p: Instance?, extra: number?): Vector3?
		if p and p:IsA("BasePart") then
			return p.Position + Vector3.new(0, p.Size.Y / 2 + (extra or 1.4), 0)
		end
		return nil
	end
	local function nearestBill(): Vector3?
		local hrp = myHrp()
		local best, bd = nil, math.huge
		for part in billFx do
			if part.Parent then
				local d = if hrp then (part.Position - hrp.Position).Magnitude else 0
				if d < bd then
					best, bd = part.Position, d
				end
			end
		end
		return if best then best + Vector3.new(0, 1.8, 0) else nil
	end
	local function larryTop(): Vector3
		return rig.p.Head.Position + Vector3.new(0, 2.4, 0)
	end
	local function targetPos(key: string): (Vector3?, string)
		if key == "Larry" then
			return larryTop(), "LARRY"
		elseif key == "Bills" then
			local b = nearestBill()
			if b then
				return b, "GRAB IT!"
			end
			return larryTop(), "TAP LARRY"
		elseif key == "Computer" then
			return partTop(desk:FindFirstChild("Computer")), "COMPUTER"
		elseif key == "Pantry" then
			return partTop(pantry:FindFirstChild("PantryUse"), 2.6), "PANTRY"
		elseif key == "Bowl" then
			return partTop(bowls:FindFirstChild("FoodBowl"), 1.8), "BOWL"
		elseif key == "Litter" then
			return partTop(litterBox:FindFirstChild("Box"), 1.8), "LITTER BOX"
		elseif key == "Stove" then
			return partTop(stove:FindFirstChild("Cooktop"), 2.4), "STOVE"
		elseif key == "Calendar" then
			return calBoard.Position + Vector3.new(1.2, 3.8, 0), "CALENDAR"
		elseif key == "Basement" then
			return partTop(door:FindFirstChild("Door"), 1), "BASEMENT"
		elseif key == "Plant" then
			return partTop(plantPot, 3), "MONEY PLANT"
		end
		return nil, ""
	end
	local function hasFood(): boolean
		local inv = decode("Inv")
		for _, n in Data.FEEDABLE do
			local it = Data.ITEMS[n]
			if (inv[n] or 0) > 0 and not it.refuse then
				return true
			end
		end
		return false
	end
	-- where should the player go right now? (target, marker text, panel text, urgent?)
	local function guide(): (Vector3?, string, string, boolean)
		if state:GetAttribute("Dead") then
			return nil, "", "💀 Larry is gone...", true
		end
		local n, item = holdingItem()
		local starveEnd = state:GetAttribute("StarveEnd") or 0
		if starveEnd > 0 then
			local left = math.max(0, math.ceil(starveEnd - now()))
			local txt = ("⚠️ LARRY IS STARVING! %d:%02d"):format(left // 60, left % 60)
			if item and item.kind == "food" then
				local p = targetPos("Bowl")
				return p, "POUR IT!", txt .. "  Pour it in the BOWL!", true
			elseif item and (item.kind == "dish" or item.kind == "treat") then
				return larryTop(), "FEED HIM!", txt .. "  Feed him!", true
			elseif hasFood() then
				local p = targetPos("Pantry")
				return p, "FOOD!", txt .. "  Get food from the PANTRY!", true
			end
			local p = targetPos("Computer")
			return p, "BUY FOOD!", txt .. "  Buy food on the COMPUTER!", true
		end
		if item then
			if item.kind == "food" then
				local p = targetPos("Bowl")
				return p, "BOWL", ("Pour the %s in Larry's BOWL"):format(item.name), false
			elseif goesInPot(n, item) and (player:GetAttribute("QuestTarget") == "Stove" or item.kind == "ingredient") then
				local p = targetPos("Stove")
				return p, "POT", ("Put the %s in the POT on the stove"):format(item.name), false
			elseif n == "Fertilizer" then
				local p = targetPos("Plant")
				return p, "PLANT", "Give the fertilizer to the MONEY PLANT", false
			end
			return larryTop(), "LARRY", ("Feed the %s to Larry"):format(item.name), false
		end
		if (state:GetAttribute("Litter") or 0) >= 70 then
			local p = targetPos("Litter")
			return p, "SCOOP!", "🧻 The litter box is full! Scoop it.", true
		end
		if (state:GetAttribute("Hunger") or 100) < 25 and (state:GetAttribute("Bowl") or 0) < 5 then
			if hasFood() then
				local p = targetPos("Pantry")
				return p, "FOOD", "🍗 Larry is hungry! Take food from the PANTRY.", true
			end
			local p = targetPos("Computer")
			return p, "BUY FOOD", "🍗 Larry is hungry! Buy food on the COMPUTER.", true
		end
		local key = player:GetAttribute("QuestTarget") or ""
		local q = player:GetAttribute("Quest") or ""
		local goal = player:GetAttribute("QuestGoal") or 0
		local txt = "📋 " .. q .. (if goal > 1 then ("  (%d/%d)"):format(player:GetAttribute("QuestProg") or 0, goal) else "")
		if key == "" then
			return nil, "", txt, false
		end
		local p, mk = targetPos(key)
		return p, mk, txt, false
	end
	function stepGuide(dt: number)
		local target, mk, txt, urgent = guide()
		questLbl.Text = txt
		questLbl.TextColor3 = if urgent then Color3.fromRGB(200, 30, 40) else INK
		questStroke.Color = if urgent then (if os.clock() % 0.6 < 0.3 then Color3.fromRGB(230, 40, 50) else GOLD) else GOLD
		local goal = player:GetAttribute("QuestGoal") or 0
		local prog = if goal > 0 and not urgent then (player:GetAttribute("QuestProg") or 0) / goal else 0
		questFill.Size = questFill.Size:Lerp(UDim2.fromScale(math.clamp(prog, 0, 1), 1), math.min(1, dt * 6))
		questBack.Visible = goal > 1 and not urgent
		local hrp = myHrp()
		local col = if urgent then Color3.fromRGB(255, 70, 70) else GOLD
		if not target or not hrp or inBasement or pc.Visible then
			marker.Transparency = 1
			markerGui.Enabled = false
			for _, d in dots do
				d.Transparency = 1
			end
			return
		end
		local t = os.clock()
		marker.Transparency = 0.1
		marker.Color = col
		marker.CFrame = CFrame.new(target + Vector3.new(0, math.sin(t * 4) * 0.35, 0)) * CFrame.Angles(0, t * 2.5, 0)
			* CFrame.Angles(math.rad(45), 0, math.rad(35))
		markerGui.Enabled = true
		markerLbl.Text = mk
		markerLbl.TextColor3 = col
		local a = Vector3.new(hrp.Position.X, 0.45, hrp.Position.Z)
		local b = Vector3.new(target.X, 0.45, target.Z)
		local dist = (b - a).Magnitude
		local show = dist > 6
		local scroll = (t * 1.4) % 1
		for i, d in dots do
			local f = ((i - 1) + scroll) / DOTS
			local p = a:Lerp(b, f)
			d.Position = p + Vector3.new(0, math.abs(math.sin((f * dist) * 0.5 - t * 4)) * 0.25, 0)
			d.Color = col
			local fade = math.min(f * 6, (1 - f) * 4, 1)
			d.Transparency = if show then 1 - 0.85 * math.clamp(fade, 0, 1) else 1
		end
	end

	-- labels on the important things
	local function objLabel(p: Instance?, text: string, up: number)
		if not p or not p:IsA("BasePart") then
			return
		end
		local g = new("BillboardGui", { Size = UDim2.fromOffset(150, 28), StudsOffset = Vector3.new(0, up, 0), MaxDistance = 55,
			LightInfluence = 0 }, p)
		local l = label(g, { Size = UDim2.fromScale(1, 1), Text = text, TextScaled = true, BackgroundTransparency = 0.3,
			BackgroundColor3 = Color3.fromRGB(40, 35, 60) })
		corner(l, 8)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3) }, l)
	end
	objLabel(desk:FindFirstChild("Computer"), "💻 COMPUTER: shop", 2.4)
	objLabel(pantry:FindFirstChild("PantryUse"), "🥫 PANTRY: tap food", 5)
	objLabel(stove:FindFirstChild("Cooktop"), "🍳 STOVE", 3.4)
	objLabel(bowls:FindFirstChild("FoodBowl"), "🥣 BOWL", 2.2)
	objLabel(litterBox:FindFirstChild("Box"), "🚽 LITTER BOX", 2.6)
	objLabel(calBoard, "📅 CALENDAR", 3.8)
end

---------------------------------------------------------------- the calendar (on the wall and on the HUD)
local refreshCalendar
do
	local CAL = Data.CALENDAR
	local calGui = new("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 50,
		LightInfluence = 0.4, ClipsDescendants = true }, calBoard)
	local calTop = new("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = Color3.fromRGB(200, 60, 70), BorderSizePixel = 0 }, calGui)
	local calMonth = label(calTop, { Size = UDim2.new(1, 0, 0.66, 0), Text = "", TextScaled = true })
	local calYear = label(calTop, { Position = UDim2.fromScale(0, 0.62), Size = UDim2.new(1, 0, 0.36, 0), Text = "", TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 220, 220) })
	local calTheme = label(calGui, { Position = UDim2.fromOffset(8, 64), Size = UDim2.new(1, -16, 0, 50), Text = "", TextScaled = true,
		TextWrapped = true, TextColor3 = INK, TextStrokeTransparency = 1 })
	local calDays: { TextLabel } = {}
	for i = 1, CAL.daysPerMonth do
		local col, row = (i - 1) % 2, (i - 1) // 2
		local d = label(calGui, { Position = UDim2.fromOffset(12 + col * 116, 118 + row * 66), Size = UDim2.fromOffset(110, 60), Text = "",
			TextScaled = true, TextColor3 = INK, TextStrokeTransparency = 1, BackgroundTransparency = 0, BackgroundColor3 = WHITE })
		corner(d, 8)
		stroke(d, Color3.fromRGB(200, 195, 185), 2)
		calDays[i] = d
	end
	local calFoot = label(calGui, { Position = UDim2.fromOffset(6, 252), Size = UDim2.new(1, -12, 0, 44), Text = "", TextScaled = true,
		TextWrapped = true, TextColor3 = Color3.fromRGB(90, 90, 100), TextStrokeTransparency = 1 })

	local dateChip = new("Frame", { Position = UDim2.fromOffset(10, 178), Size = UDim2.fromOffset(210, 32), BackgroundColor3 = CREAM }, gui)
	corner(dateChip, 12)
	stroke(dateChip, INK, 3)
	local dateLbl = label(dateChip, { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 1, 0), Text = "", TextScaled = true,
		TextColor3 = INK, TextStrokeTransparency = 1, TextXAlignment = Enum.TextXAlignment.Left })
	new("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, dateChip)

	local function secondsToNewDay(): number
		return ((6 - Lighting.ClockTime) % 24) * (CAL.dayMinutes * 60 / 24)
	end
	function refreshCalendar()
		local m = state:GetAttribute("Month") or 1
		local dom = state:GetAttribute("DayOfMonth") or 1
		local year = state:GetAttribute("Year") or 1
		local theme = Data.MONTHS[m]
		local left = math.floor(secondsToNewDay())
		calMonth.Text = string.upper(CAL.months[m])
		calYear.Text = ("Year %d"):format(year)
		calTheme.Text = ("%s %s: %s"):format(theme.icon, theme.name, theme.desc)
		for i, d in calDays do
			local bday = m == CAL.birthday.month and i == CAL.birthday.day
			local today = i == dom
			d.Text = ("%d%s"):format(i, if bday then " 🎂" else "")
			d.BackgroundColor3 = if today then Color3.fromRGB(255, 225, 120) elseif i < dom then Color3.fromRGB(225, 222, 215) else WHITE
			d.TextColor3 = if bday then Color3.fromRGB(220, 60, 120) else INK
		end
		local bdayIn = ""
		local bm, bd = CAL.birthday.month, CAL.birthday.day
		local day = state:GetAttribute("Day") or 0
		local target = (day // (CAL.daysPerMonth * 12)) * CAL.daysPerMonth * 12 + (bm - 1) * CAL.daysPerMonth + (bd - 1)
		if target < day then
			target += CAL.daysPerMonth * 12
		end
		if target == day then
			bdayIn = "🎂 TODAY is Larry's birthday!"
		else
			bdayIn = ("🎂 Larry's birthday in %d day%s"):format(target - day, if target - day == 1 then "" else "s")
		end
		calFoot.Text = ("1 day = %d minutes. Next day in %d:%02d\n%s"):format(CAL.dayMinutes, left // 60, left % 60, bdayIn)
		dateLbl.Text = ("📅 %s %d  ·  ☀️ %d:%02d"):format(string.sub(CAL.months[m], 1, 3), dom, left // 60, left % 60)
		if state:GetAttribute("Birthday") then
			dateLbl.Text = ("🎂 BIRTHDAY!  ·  %d:%02d"):format(left // 60, left % 60)
		end
	end
end

---------------------------------------------------------------- birthday party, month decorations, the memorial shelf
local confetti, stepParty, buildMonthDecor
do
	local spotsFolder = world:FindFirstChild("Spots")
	local function spotPos(name: string, fallback: Vector3): Vector3
		local s = spotsFolder and spotsFolder:FindFirstChild(name)
		if s and s:IsA("BasePart") then
			return Vector3.new(s.Position.X, 0, s.Position.Z)
		end
		return fallback
	end
	local rugPos = spotPos("Rug", Vector3.new(-2, 0, 2))
	local partyFolder = new("Folder", { Name = "PartyDecor" }, workspace)
	local hatFolder = new("Folder", { Name = "PartyHat" }, nil)
	local hatParts = Props.partyHat()
	for _, p in hatParts do
		p.Parent = hatFolder
	end
	local partyOn = false
	local balloons: { { m: Model, base: Vector3, ph: number } } = {}
	local partyBanner: TextLabel? = nil
	local nextConfetti = 0
	function confetti(at: Vector3, n: number?)
		for _ = 1, 3 do
			burst(at, Color3.fromHSV(math.random(), 0.75, 1), (n or 30) // 3, 14)
		end
	end
	local function setParty(on: boolean)
		if on == partyOn then
			return
		end
		partyOn = on
		partyFolder:ClearAllChildren()
		table.clear(balloons)
		partyBanner = nil
		hatFolder.Parent = if on then workspace else nil
		if not on then
			return
		end
		for i = 1, 9 do
			local b = Props.balloon(Color3.fromHSV((i * 0.13) % 1, 0.7, 1))
			b.Parent = partyFolder
			local a = i / 9 * math.pi * 2
			table.insert(balloons, { m = b, base = rugPos + Vector3.new(math.cos(a) * 10, 0, math.sin(a) * 8), ph = i * 1.3 })
		end
		local holder = new("Part", { Name = "BannerHolder", Size = Vector3.one * 0.2, Transparency = 1, Anchored = true, CanCollide = false,
			CanQuery = false, CanTouch = false, CFrame = CFrame.new(rugPos + Vector3.new(0, 11.5, 0)) }, partyFolder)
		local g = new("BillboardGui", { Size = UDim2.new(16, 0, 2.6, 0), MaxDistance = 150, LightInfluence = 0 }, holder)
		partyBanner = label(g, { Size = UDim2.fromScale(1, 1), Text = "🎉 HAPPY BIRTHDAY LARRY! 🎉", TextScaled = true, TextStrokeTransparency = 0 })
	end
	function stepParty(dt: number)
		setParty(workspace:GetAttribute("Party") == true)
		if not partyOn then
			return
		end
		local t = os.clock()
		for _, b in balloons do
			Props.place(b.m, CFrame.new(b.base + Vector3.new(math.sin(t * 0.7 + b.ph) * 0.4, math.sin(t * 1.3 + b.ph) * 0.5, 0))
				* CFrame.Angles(0, 0, math.sin(t + b.ph) * 0.08))
		end
		if partyBanner then
			partyBanner.TextColor3 = Color3.fromHSV((t * 0.25) % 1, 0.6, 1)
		end
		if t > nextConfetti then
			nextConfetti = t + 0.7
			confetti(rugPos + Vector3.new(math.random(-9, 9), 10, math.random(-7, 7)), 18)
		end
		-- a party hat on Larry
		local head = rig.p.Head
		local hide = state:GetAttribute("Dead") == true
		local base = head.CFrame * CFrame.new(0.15, head.Size.Y * 0.42, 0.1) * CFrame.Angles(0, 0, 0.25)
		for i, p in hatParts do
			p.Transparency = if hide then 1 else 0
			p.CFrame = base * CFrame.new(0, 0.12 + (i - 1) * 0.26, 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
		local _ = dt
	end

	local monthFolder = new("Folder", { Name = "MonthDecor" }, workspace)
	local decorMonth = 0
	local function deco(props: { [string]: any }): BasePart
		props.Anchored = true
		props.CanCollide = false
		props.CanQuery = false
		props.CanTouch = false
		return new("Part", props, monthFolder)
	end
	function buildMonthDecor(m: number)
		if m == decorMonth then
			return
		end
		decorMonth = m
		monthFolder:ClearAllChildren()
		if m == 12 then
			-- a holiday tree with lights, and snow outside
			local base = Vector3.new(28, 0, 8)
			deco({ Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.8, 0.8), Color = Color3.fromRGB(110, 70, 40),
				CFrame = CFrame.new(base + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
			for i = 1, 5 do
				local r = 5.2 - i * 0.85
				deco({ Name = "Leaves", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.3, r, r), Color = Color3.fromRGB(40, 130, 70),
					CFrame = CFrame.new(base + Vector3.new(0, 1.2 + i * 1.15, 0)) * CFrame.Angles(0, 0, math.pi / 2) })
				for k = 1, 4 do
					local a = k / 4 * math.pi * 2 + i
					deco({ Name = "Light", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35, Material = Enum.Material.Neon,
						Color = Color3.fromHSV((k * 0.25 + i * 0.1) % 1, 0.7, 1),
						CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r / 2, 1.0 + i * 1.15, math.sin(a) * r / 2)) })
				end
			end
			local star = deco({ Name = "Star", Size = Vector3.new(0.8, 0.8, 0.3), Material = Enum.Material.Neon,
				Color = Color3.fromRGB(255, 220, 80), CFrame = CFrame.new(base + Vector3.new(0, 7.8, 0)) * CFrame.Angles(0, 0, math.pi / 4) })
			new("PointLight", { Color = Color3.fromRGB(255, 220, 140), Range = 12, Brightness = 1.2 }, star)
			local sky = deco({ Name = "SnowCloud", Size = Vector3.new(110, 1, 40), Transparency = 1, CFrame = CFrame.new(0, 34, -52) })
			new("ParticleEmitter", { Color = ColorSequence.new(WHITE), Size = NumberSequence.new(0.25), Rate = 260, Lifetime = NumberRange.new(7, 9),
				Speed = NumberRange.new(4, 6), EmissionDirection = Enum.NormalId.Bottom, SpreadAngle = Vector2.new(12, 12), LightEmission = 0.4,
				Acceleration = Vector3.new(0.6, 0, 0) }, sky)
		elseif m == 10 then
			-- pumpkins
			for i, at in { Vector3.new(-15, 0, 22), Vector3.new(-6, 0, -22), Vector3.new(29, 0, -4), Vector3.new(-29, 0, -14) } do
				local s = 1.6 + (i % 2) * 0.5
				local pk = deco({ Name = "Pumpkin", Size = Vector3.new(s * 1.2, s, s * 1.2), Color = Color3.fromRGB(240, 130, 30),
					CFrame = CFrame.new(at + Vector3.new(0, s / 2, 0)) })
				new("SpecialMesh", { MeshType = Enum.MeshType.Sphere }, pk)
				deco({ Name = "Stem", Size = Vector3.new(0.25, 0.5, 0.25), Color = Color3.fromRGB(80, 120, 40),
					CFrame = CFrame.new(at + Vector3.new(0, s + 0.15, 0)) })
				new("PointLight", { Color = Color3.fromRGB(255, 150, 50), Range = 7, Brightness = 0.8 }, pk)
			end
		elseif m == 2 then
			-- hearts on the walls
			for i = 1, 6 do
				local part = deco({ Name = "Heart", Size = Vector3.one * 0.2, Transparency = 1,
					CFrame = CFrame.new(-20 + i * 7, 13 + (i % 2), (if i % 2 == 0 then -23.5 else 23.5)) })
				local g = new("BillboardGui", { Size = UDim2.new(2.5, 0, 2.5, 0), MaxDistance = 90, LightInfluence = 0 }, part)
				label(g, { Size = UDim2.fromScale(1, 1), Text = "💘", TextScaled = true, TextStrokeTransparency = 1 })
			end
		end
	end

	local urnFolder = new("Folder", { Name = "Urns" }, workspace)
	local urnShown = ""
	local function refreshUrns()
		local s = state:GetAttribute("Urns") or "[]"
		if s == urnShown then
			return
		end
		urnShown = s
		urnFolder:ClearAllChildren()
		local ok, list = pcall(function()
			return HttpService:JSONDecode(s)
		end)
		if not ok or type(list) ~= "table" then
			return
		end
		for k, u in list do
			local spot = furniture:FindFirstChild("UrnSpot" .. k)
			if spot and spot:IsA("BasePart") and type(u) == "table" then
				local m = Props.urn()
				m.Parent = urnFolder
				Props.place(m, CFrame.new(spot.Position + Vector3.new(0, 0.05, 0)))
				local g = new("BillboardGui", { Size = UDim2.fromOffset(90, 34), StudsOffset = Vector3.new(0, 1.3, 0), MaxDistance = 22 },
					m.PrimaryPart)
				label(g, { Size = UDim2.fromScale(1, 1), TextScaled = true, Text = ("Larry #%d\n%d days"):format(u.n or k, u.days or 0),
					TextColor3 = Color3.fromRGB(220, 220, 230) })
			end
		end
	end
	state:GetAttributeChangedSignal("Urns"):Connect(refreshUrns)
	refreshUrns()
end

---------------------------------------------------------------- starving, exploding, adopting
local stepStarve, explodeFx, deathPanel, deathInfo, deathText, stepDeath
do
	local edges: { Frame } = {}
	for i, spec in { { UDim2.new(1, 0, 0.22, 0), UDim2.new(), 90 }, { UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0.78), -90 },
		{ UDim2.new(0.18, 0, 1, 0), UDim2.new(), 0 }, { UDim2.new(0.18, 0, 1, 0), UDim2.fromScale(0.82, 0), 180 } } do
		local f = new("Frame", { Size = spec[1], Position = spec[2], BackgroundColor3 = Color3.fromRGB(220, 0, 0), BorderSizePixel = 0,
			BackgroundTransparency = 1, Visible = false }, gui)
		new("UIGradient", { Rotation = spec[3], Transparency = NumberSequence.new(0, 1) }, f)
		edges[i] = f
	end
	local starveLbl = label(gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromOffset(440, 54),
		Text = "", TextScaled = true, TextColor3 = Color3.fromRGB(255, 80, 80), TextStrokeTransparency = 0, Visible = false, ZIndex = 30 })
	local nextBeat = 0
	function stepStarve()
		local se = state:GetAttribute("StarveEnd") or 0
		local on = se > 0 and not state:GetAttribute("Dead")
		starveLbl.Visible = on
		for _, e in edges do
			e.Visible = on
		end
		if not on then
			return
		end
		local left = math.max(0, se - now())
		local k = 1 - math.clamp(left / Data.STARVE.seconds, 0, 1)
		local rate = 0.9 - 0.6 * k
		local pulse = (os.clock() % rate) / rate
		for _, e in edges do
			e.BackgroundTransparency = 0.35 + 0.5 * pulse * (1 - k * 0.5)
		end
		starveLbl.Text = ("⚠️ FEED LARRY! %d:%02d ⚠️"):format(math.ceil(left) // 60, math.ceil(left) % 60)
		starveLbl.Rotation = math.sin(os.clock() * 20) * (1 + k * 3)
		if os.clock() > nextBeat then
			nextBeat = os.clock() + rate
			playSound("Thud", 0.35 + 0.4 * k, 0.6 + 0.3 * k)
		end
	end

	local shakeUntil, shakeAmt = 0, 0
	RunService:BindToRenderStep("LarryShake", Enum.RenderPriority.Camera.Value + 1, function()
		local t = os.clock()
		if t < shakeUntil then
			local k = (shakeUntil - t) * shakeAmt
			camera.CFrame *= CFrame.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * k * 0.06)
		end
	end)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 50 }, gui)
	local fluffFolder = new("Folder", { Name = "Fluff" }, workspace)
	function explodeFx(at: Vector3)
		local c = at + Vector3.new(0, 2, 0)
		burst(c, Color3.fromRGB(20, 20, 24), 80, 40)
		burst(c, Color3.fromRGB(70, 70, 78), 50, 26)
		burst(c, Color3.fromRGB(255, 200, 80), 30, 34)
		floatText(c + Vector3.new(0, 3, 0), "💥 POP!", Color3.fromRGB(255, 220, 80), 3)
		playSound("Thud", 1, 0.45, at)
		playSound("Splat", 1, 0.6, at)
		playSound("Hiss", 0.5, 0.5, at)
		playSound("Sting", 0.6, 0.7)
		flash.BackgroundTransparency = 0.1
		TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		shakeUntil, shakeAmt = os.clock() + 1.1, 1.6
		-- chunks of black fluff fly everywhere (client-only physics)
		for _ = 1, 18 do
			local p = new("Part", { Name = "Fluff", Shape = Enum.PartType.Ball, Size = Vector3.one * (0.4 + math.random() * 0.5),
				Color = Color3.fromRGB(18 + math.random(0, 20), 18, 22), Material = Enum.Material.Fabric, CanCollide = true, CanQuery = false,
				CanTouch = false, CFrame = CFrame.new(c + Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5)) }, fluffFolder)
			p.AssemblyLinearVelocity = Vector3.new(math.random(-30, 30), math.random(20, 45), math.random(-30, 30))
			Debris:AddItem(p, 10)
		end
	end

	deathPanel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.new(0.86, 0, 0.8, 0),
		BackgroundColor3 = Color3.fromRGB(32, 24, 34), Visible = false, ZIndex = 45 }, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(440, 320) }, deathPanel)
	corner(deathPanel, 18)
	stroke(deathPanel, Color3.fromRGB(220, 60, 60), 4)
	label(deathPanel, { Position = UDim2.fromOffset(12, 10), Size = UDim2.new(1, -24, 0.2, 0), Text = "💥 LARRY EXPLODED 💥", TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 90, 90), ZIndex = 46 })
	deathInfo = label(deathPanel, { Position = UDim2.new(0, 16, 0.24, 0), Size = UDim2.new(1, -32, 0.46, 0), Text = "", TextScaled = true,
		TextWrapped = true, TextColor3 = Color3.fromRGB(230, 220, 230), Font = Enum.Font.GothamMedium, ZIndex = 46 })
	local adoptBtn = button(deathPanel, "🐈‍⬛ Adopt Larry again", Color3.fromRGB(90, 70, 130), UDim2.new(0.8, 0, 0.2, 0))
	adoptBtn.AnchorPoint = Vector2.new(0.5, 1)
	adoptBtn.Position = UDim2.new(0.5, 0, 1, -14)
	adoptBtn.ZIndex = 47
	adoptBtn.Activated:Connect(function()
		R.Act:FireServer("adopt")
		pop(adoptBtn)
	end)
	deathText = "You forgot to feed him. He swelled up... and popped.\n\nHis urn is on the memorial shelf."
	function stepDeath()
		local dead = state:GetAttribute("Dead") == true
		if dead and not deathPanel.Visible then
			deathInfo.Text = deathText
			deathPanel.Visible = true
			pop(deathPanel, 1.3)
		elseif not dead and deathPanel.Visible then
			deathPanel.Visible = false
		end
	end
end

---------------------------------------------------------------- effects from the server
local cc = Lighting:FindFirstChild("Mood") :: ColorCorrectionEffect?
local creepy = false
local flickerUntil = 0
local outageUntil = 0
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
	elseif kind == "take" then
		playSound("Tap", 0.6, 1.2, a)
	elseif kind == "grab" then
		playSound("Boop", 0.4, 1.3, a)
	elseif kind == "handover" then
		if c == player.UserId then
			floatText(a + Vector3.new(0, 5, 0), "🎩 +" .. Data.money(b), Color3.fromRGB(120, 255, 140), 1.1)
			playSound("Cash", 0.5)
		end
	elseif kind == "explode" then
		explodeFx(a)
	elseif kind == "adopt" then
		burst(a + Vector3.new(0, 2, 0), Color3.fromRGB(190, 130, 255), 40, 12)
		playSound("Mrrp", 0.8, 1.3, a)
		banner("🐈‍⬛ LARRY IS BACK", Color3.fromRGB(190, 130, 255))
		deathPanel.Visible = false
	elseif kind == "birthday" then
		banner("🎂 HAPPY BIRTHDAY LARRY! 🎂", PINK)
		confetti(a + Vector3.new(0, 5, 0), 90)
		playSound("Combo", 0.9, 0.8)
		task.delay(0.4, function()
			playSound("Combo", 0.9, 1.0)
		end)
	elseif kind == "cake" then
		confetti(a + Vector3.new(0, 4, 0), 80)
		floatText(a + Vector3.new(0, 6, 0), "🎂 NOM NOM", PINK, 1.6)
		playSound("Crunch", 0.8, nil, a)
		playSound("Combo", 0.8)
	elseif kind == "gift" then
		confetti(a + Vector3.new(0, 2, 0), 45)
		playSound("Cash", 0.7, 1.1, a)
	elseif kind == "newmonth" then
		local theme = Data.MONTHS[a]
		if theme then
			banner(("%s %s!"):format(theme.icon, string.upper(Data.CALENDAR.months[a])), GOLD)
		end
		playSound("Combo", 0.7, 0.9)
	elseif kind == "newday" then
		local m, dom = Data.dateOf(a)
		toast(("☀️ Good morning! It's %s %d."):format(Data.CALENDAR.months[m], dom), Color3.fromRGB(230, 150, 60))
		playSound("Mrrp", 0.6, 1.1)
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
	elseif kind == "saved" then
		showSaved()
	elseif kind == "dead" and type(a) == "table" then
		deathText = ("You forgot to feed him. He swelled up... and popped.\n\nHe lived %d day%s and reached level %d.\nThis was Larry #%d. His urn is on the memorial shelf.")
			:format(a.days or 0, if a.days == 1 then "" else "s", a.level or 1, a.n or 1)
		deathInfo.Text = deathText
	elseif kind == "quest" then
		banner("✅ QUEST DONE!", GREEN)
		toast(("✅ %s  (+%s)"):format(tostring(a), Data.money(b or 0)), Color3.fromRGB(60, 160, 90))
		playSound("Combo", 0.8, 1.1)
		local hrp = myHrp()
		if hrp then
			confetti(hrp.Position + Vector3.new(0, 3, 0), 40)
		end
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
local nextCal = 0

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
	stepPrompts()
	if waterPrompt then
		local wet = (state:GetAttribute("PlantWater") or 0) > now()
		if not plantLbl then
			plantLbl = new("BillboardGui", { Size = UDim2.fromOffset(110, 30), StudsOffset = Vector3.new(0, 6.5, 0), AlwaysOnTop = true,
				MaxDistance = 70 }, waterPrompt.Parent)
			label(plantLbl :: any, { Size = UDim2.fromScale(1, 1), Text = "💧 thirsty", TextScaled = true })
		end
		(plantLbl :: BillboardGui).Enabled = not wet
	end
	stepDeath()
	buildMonthDecor(state:GetAttribute("Month") or 1)
	if t > nextCal then
		nextCal = t + 0.5
		refreshCalendar()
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

local warned: { [string]: boolean } = {}
local function run(where: string, f: (number) -> (), dt: number)
	local ok, err = pcall(f, dt)
	if not ok then
		local msg = where .. ": " .. tostring(err)
		if not warned[msg] then
			warned[msg] = true
			warn("[Larry] " .. msg)
		end
	end
end
RunService.RenderStepped:Connect(function(dt)
	run("larry", function(d)
		stepCat(larry, d)
	end, dt)
	if gerald.rig.model.Parent then
		run("gerald", function(d)
			stepCat(gerald, d)
		end, dt)
	end
	run("bills", stepBills, dt)
	run("helpers", stepHelpers, dt)
	run("held", stepHeld, dt)
	run("party", stepParty, dt)
	run("guide", stepGuide, dt)
	run("starve", stepStarve, dt)
	run("hud", stepHud, dt)
end)
RunService.Heartbeat:Connect(function(dt)
	run("room", stepRoom, dt)
end)

task.delay(2, function()
	toast("This is Larry. Tap him and he drops cash! 💵 Walk over it to grab it.", Color3.fromRGB(60, 160, 90))
	task.wait(4.5)
	toast("Not sure what to do? Check the QUEST (top right) and follow the glowing dots ✨", Color3.fromRGB(70, 60, 110))
	task.wait(4.5)
	toast("Keep Larry FED. If he starves for too long... he explodes. 💥", Color3.fromRGB(160, 50, 60))
end)
