--!strict
-- The flashlight: in your right hand while it is on, and in everybody else's while theirs is.  It throws real shadows, it has no battery, and he sees it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Keys = require(script.Parent:WaitForChild("Keys"))
local Mix = require(script.Parent:WaitForChild("Mix"))
local SoundService = game:GetService("SoundService")
local GRIP = CFrame.new(0, -1.1, -0.2) * CFrame.Angles(math.rad(-90), 0, 0) -- in the hand, at the end of the arm
local WARM = Color3.fromRGB(255, 244, 214)
-- the switch: the heel of a shoe on concrete (Feet), played so fast that it is only a dry click.  Recording, how fast
local CLICKS = { on = { 9118247951, 3 }, off = { 9118248653, 2.5 } }

type Lamp = { body: BasePart, glass: BasePart, beam: BasePart, core: SpotLight, spill: SpotLight? }
local Torch = { on = false, held = 0 } -- held: 0 your arm hangs, 1 it is up
local mine: Lamp? = nil
local clicks: { [string]: Sound } = {}
local tell: (boolean, number, number, boolean, number) -> () = function() end
local shown: (boolean) -> () = function() end
local aim: CFrame? = nil
local sentOn, sentPitch, sentTired, sentAt = false, 0, 0, 0
local sentLow, sentLean = false, 0
local nearest, nearestWas = math.huge, math.huge -- of all the others', only the nearest throws shadows

local function light(range: number, angle: number, bright: number, shadows: boolean, parent: Instance): SpotLight
	local l = Instance.new("SpotLight")
	l.Face, l.Color = Enum.NormalId.Front, WARM
	l.Range, l.Angle, l.Brightness, l.Shadows = range, angle, bright, shadows
	l.Parent = parent
	return l
end
local function part(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size = name, size
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end
local function make(own: boolean): Lamp
	local body = (ReplicatedStorage:WaitForChild("Bodies"):WaitForChild("Things"):WaitForChild("Torch") :: BasePart):Clone()
	body.Name, body.CastShadow = "Torch", false
	local glass = part("Glass", Vector3.new(0.05, 0.47, 0.47))
	glass.Shape, glass.Material, glass.Color = Enum.PartType.Cylinder, Enum.Material.Neon, Color3.fromRGB(255, 250, 236)
	glass.Parent = body
	local beam = part("Beam", Vector3.new(0.1, 0.1, 0.1))
	beam.Transparency = 1
	beam.Parent = body
	-- a hard bright middle, and a wide faint edge, like a real one
	local l: Lamp = { body = body, glass = glass, beam = beam, core = light(60, own and 30 or 42, own and 4.5 or 3.2, own, beam), spill = own and light(34, 78, 0.9, false, beam) or nil }
	body.Parent = workspace
	return l
end
local function place(l: Lamp, hand: CFrame)
	local at = hand * GRIP
	l.body:PivotTo(at)
	l.glass.CFrame = at * CFrame.new(0, 0, -0.93) * CFrame.Angles(0, math.rad(90), 0)
end

function Torch.set(on: boolean)
	if on == Torch.on then return end
	Torch.on = on
	shown(on)
	local s = clicks[on and "on" or "off"]
	if s then s:Play() end
end
-- send: tells the server.  pressed: is this finger a real press (Legs)
function Torch.load(button: GuiButton?, show: (boolean) -> (), pressed: (InputObject) -> boolean, send: (boolean, number, number, boolean, number) -> ()): { Instance }
	shown, tell = show, send
	if button then
		button.InputBegan:Connect(function(i) if pressed(i) then Torch.set(not Torch.on) end end)
	end
	UserInputService.InputBegan:Connect(function(i, used)
		if not used and Keys.is(i, "light") then Torch.set(not Torch.on) end
	end)
	local need: { Instance } = {}
	for name, t in CLICKS do
		local id = t[1]
		local s = Instance.new("Sound")
		s.Name, s.SoundId, s.Volume, s.PlaybackSpeed = "Click", "rbxassetid://" .. id, 0.3, t[2]
		s.PlaybackRegionsEnabled, s.PlaybackRegion = true, NumberRange.new(0, 0.2)
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain, eq.MidGain, eq.HighGain = -30, 4, 4
		eq.Parent = s
		s.SoundGroup = Mix.all
		s.Parent = SoundService
		clicks[name] = s
		table.insert(need, s)
	end
	return need
end

-- where your arm is while you hold it, seen from your eyes: it comes after your head a little late
local HAND, SHOULDER = Vector3.new(1.28, -1.36, -2.15), Vector3.new(1.68, -1.62, -0.15)
function Torch.arm(eye: CFrame, rock: Vector3): CFrame
	local a = (aim or eye).Rotation + eye.Position
	local hand, shoulder = a * (HAND + rock), a * SHOULDER
	local up = (shoulder - hand).Unit
	return CFrame.fromMatrix(hand + up, (a.RightVector - up * a.RightVector:Dot(up)).Unit, up)
end
-- once a frame.  hand: your right arm.  tired: 0 to 1.  nil when you have no hands to hold it with
function Torch.step(now: number, dt: number, eye: CFrame, hand: CFrame?, tired: number, character: Model?, low: boolean, lean: number)
	aim = aim and (aim :: CFrame).Rotation:Lerp(eye.Rotation, 1 - math.exp(-dt * 17)) or eye.Rotation
	Torch.held = math.clamp(Torch.held + (Torch.on and dt / 0.22 or -dt / 0.3), 0, 1)
	local l = mine
	if hand and (Torch.on or Torch.held > 0) then
		if not l then
			l = make(true)
			mine = l
		end
		local m = l :: Lamp
		place(m, hand)
		-- the light itself starts at your eyes, or your own hand would be in front of it
		m.beam.CFrame = ((aim :: CFrame) + eye.Position) * CFrame.new(0.5, -0.35, -0.4)
		m.core.Enabled = Torch.on
		if m.spill then m.spill.Enabled = Torch.on end
		m.glass.Transparency = Torch.on and 0 or 1
	elseif l then
		l.body:Destroy()
		mine = nil
	end
	-- the others only need to know now and then
	local pitch = math.round(math.asin(math.clamp(eye.LookVector.Y, -1, 1)) / 0.08) * 0.08
	tired = math.round(tired * 4) / 4
	lean = math.round(lean * 2) / 2
	local quick = Torch.on ~= sentOn or low ~= sentLow
	if (quick or math.abs(pitch - sentPitch) > 0.05 or tired ~= sentTired or lean ~= sentLean) and now - sentAt > (quick and 0.05 or 0.17) then
		sentOn, sentPitch, sentTired, sentAt, sentLow, sentLean = Torch.on, pitch, tired, now, low, lean
		tell(sentOn, sentPitch, sentTired, low, lean)
	end
	nearestWas, nearest = nearest, math.huge
end
-- Your real body, which you never see, throws a shadow like everybody else's.  But the light of your own flashlight starts at your eyes: walking and turning, your arm
-- went in and out of it, and its shadow flashed up on the wall at the other end of the room.  So as long as the light is up, nothing of you throws one on your own screen
local dark: { [BasePart]: boolean } = {} -- what has none now, and whether it had one before
local darkOf: Model? = nil
local darkAt = 0
function Torch.shade(character: Model?, lit: boolean)
	if not lit or character ~= darkOf then
		for p, was in dark do if was then p.CastShadow = true end end
		if next(dark) then table.clear(dark) end
		darkOf, darkAt = nil, 0
	end
	if not lit or not character or os.clock() < darkAt then return end
	-- (a hat can come in later than you do)
	darkOf, darkAt = character, os.clock() + 1
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") and dark[d] == nil then
			dark[d] = d.CastShadow
			d.CastShadow = false
		end
	end
end
-- a new body doesn't know any of it yet
function Torch.again()
	sentPitch, sentAt = 9, 0
end

-- the switch of somebody else's
function Torch.heard(at: BasePart, on: boolean)
	local from = clicks[on and "on" or "off"]
	if not from then return end
	local s = from:Clone()
	s.Volume, s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = 0.26, Enum.RollOffMode.InverseTapered, 5, 36
	s.Parent = at
	s:Play()
	task.delay(1, s.Destroy, s)
end
-- somebody else's.  of: whoever it is (Others).  d: how far off
function Torch.other(of: any, on: boolean, arm: CFrame, d: number)
	local l = of.lamp :: Lamp?
	if not on then
		if l then Torch.drop(of) end
		return
	end
	if not l then
		l = make(false)
		of.lamp = l
	end
	local m = l :: Lamp
	place(m, arm)
	m.beam.CFrame = arm * GRIP * CFrame.new(0, 0, -1.1)
	nearest = math.min(nearest, d)
	m.core.Shadows = d <= nearestWas + 0.5 and d < 70
end
function Torch.drop(of: any)
	if of.lamp then
		of.lamp.body:Destroy()
		of.lamp = nil
	end
end
return Torch
