-- Level 1's light and noise. There are hundreds of fluorescent tubes; real lights go in the 16 nearest you,
-- moved as you walk. Some flicker, some are dead. When the Pacer is near, the tubes round it stutter and go out:
-- its own warm light doesn't match the cold fluorescents, and that's how you know.
-- Blackouts (the server's Blackout attribute): every tube dies for a few seconds, then they stutter back on.
-- Low fog drifts along the floor round you.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Sfx = require(RS:WaitForChild("Sfx"))
local State = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local level = workspace:WaitForChild("Level1")
local lightsFolder = level:WaitForChild("Lights")
task.wait(0.5) -- let the panels arrive

local PANEL_ON = Color3.fromRGB(236, 244, 255) -- as WorldBuild makes them
local PANEL_OFF = Color3.fromRGB(120, 122, 120)
local CORRIDORS = 3
local POOL = 16

type Panel = { part: BasePart, pos: Vector3, state: string, off: boolean, nextFlick: number, corridor: boolean }
local panels: { Panel } = {}
local function addPanel(p: Instance)
	if p:IsA("BasePart") then
		local st = p:GetAttribute("State") or "on"
		table.insert(panels, { part = p, pos = p.Position, state = st, off = st == "dead", nextFlick = 0,
			corridor = p:GetAttribute("Zone") == CORRIDORS })
	end
end
for _, p in lightsFolder:GetChildren() do
	addPanel(p)
end
lightsFolder.ChildAdded:Connect(addPanel)

local holder = Instance.new("Folder")
holder.Name = "PanelLights"
holder.Parent = workspace.CurrentCamera
local pool = {}
for k = 1, POOL do
	local a = Instance.new("Part")
	a.Name = "L" .. k
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.CanTouch = false
	a.Transparency = 1
	a.Size = Vector3.new(0.2, 0.2, 0.2)
	a.Parent = holder
	local l = Instance.new("SurfaceLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle = 150
	l.Range = 20
	l.Brightness = 1.6
	l.Color = Color3.fromRGB(226, 238, 255)
	l.Shadows = true
	l.Parent = a
	pool[k] = { part = a, light = l, panel = nil :: Panel? }
end

local function setOff(pn: Panel, off: boolean)
	if pn.off ~= off then
		pn.off = off
		pn.part.Material = if off then Enum.Material.SmoothPlastic else Enum.Material.Neon
		pn.part.Color = if off then PANEL_OFF else PANEL_ON
	end
end

local hum = Sfx.loop("World", "Hum", nil, { volume = 0.22 })
local pickAt = 0
local nearest: { Panel } = {}

-- blackouts
local AMBIENT = Lighting.Ambient
local blackout = false
local backAt: { [Panel]: number } = {} -- when each tube comes back after a blackout
local function onBlackout()
	local on = RS:GetAttribute("Blackout") == true
	if on == blackout then
		return
	end
	blackout = on
	local now = os.clock()
	if on then
		for _, pn in panels do
			setOff(pn, true)
		end
		Lighting.Ambient = Color3.fromRGB(7, 8, 9)
		Sfx.play("World", "Flicker", nil, { volume = 1.4, pitch = 0.55 })
	else
		for _, pn in panels do
			backAt[pn] = now + 0.3 + math.random() * 2.2
		end
		Lighting.Ambient = AMBIENT
		Sfx.play("World", "Flicker", nil, { volume = 0.9, pitch = 0.8 })
	end
end
RS:GetAttributeChangedSignal("Blackout"):Connect(onBlackout)
onBlackout()

-- low fog along the floor: big, faint puffs that drift, in a box that follows you
local fogPart = Instance.new("Part")
fogPart.Name = "FloorFog"
fogPart.Anchored = true
fogPart.CanCollide = false
fogPart.CanQuery = false
fogPart.CanTouch = false
fogPart.Transparency = 1
fogPart.Size = Vector3.new(90, 1.2, 90)
fogPart.Parent = holder
local fog = Instance.new("ParticleEmitter")
fog.Texture = "rbxasset://textures/particles/smoke_main.dds"
fog.Shape = Enum.ParticleEmitterShape.Box
fog.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
fog.Color = ColorSequence.new(Color3.fromRGB(150, 156, 158))
fog.LightInfluence = 1
fog.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(1, 12) })
fog.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9),
	NumberSequenceKeypoint.new(0.7, 0.92), NumberSequenceKeypoint.new(1, 1) })
fog.Lifetime = NumberRange.new(9, 14)
fog.Rate = 14
fog.Speed = NumberRange.new(0.3, 1)
fog.SpreadAngle = Vector2.new(180, 10)
fog.Rotation = NumberRange.new(0, 360)
fog.RotSpeed = NumberRange.new(-6, 6)
fog.Parent = fogPart
local fogAt = 0

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local me = cam.CFrame.Position
	local pacer = State.pacerPos
	local hunting = State.pacerState == "chase" or State.pacerState == "hunt"

	if now >= pickAt then
		pickAt = now + 0.25
		local scored = {}
		for _, pn in panels do
			if pn.state ~= "dead" then
				local d = (pn.pos - me).Magnitude
				if d < 70 then
					table.insert(scored, { pn, d })
				end
			end
		end
		table.sort(scored, function(a, b)
			return a[2] < b[2]
		end)
		nearest = {}
		for k = 1, math.min(POOL, #scored) do
			nearest[k] = scored[k][1]
		end
		for k, slot in pool do
			local pn = nearest[k]
			slot.panel = pn
			if pn then
				slot.part.Position = pn.pos - Vector3.new(0, 0.2, 0)
			end
		end
	end

	if now >= fogAt then
		fogAt = now + 0.5
		fogPart.Position = Vector3.new(me.X, 0.8, me.Z)
	end

	-- after a blackout the tubes come back one by one (the near ones stutter first)
	for pn, back in backAt do
		if now >= back then
			backAt[pn] = nil
			setOff(pn, pn.state == "dead")
		end
	end
	-- flicker: the flickery ones now and then, all of them round the Pacer
	for _, pn in nearest do
		if blackout then
			break
		end
		if backAt[pn] then
			if now >= pn.nextFlick then
				setOff(pn, math.random() < 0.7)
				pn.nextFlick = now + 0.05 + math.random() * 0.2
			end
			continue
		end
		if now >= pn.nextFlick then
			local nearPacer = pacer and (Vector3.new(pn.pos.X, 0, pn.pos.Z) - pacer).Magnitude < (if hunting then 22 else 15)
			if nearPacer then
				local off = not pn.off and math.random() < 0.7
				setOff(pn, off)
				pn.nextFlick = now + (if off then 0.04 + math.random() * 0.18 else 0.05 + math.random() * 0.3)
				if off and math.random() < 0.2 then
					Sfx.at("World", "Flicker", pn.pos, { volume = 0.5, range = 40, pitch = 0.9 + math.random() * 0.2 })
				end
			elseif pn.state == "flicker" then
				local off = not pn.off and math.random() < 0.35
				setOff(pn, off)
				pn.nextFlick = now + (if off then 0.05 + math.random() * 0.15 else 0.4 + math.random() * 3)
				if off and math.random() < 0.3 then
					Sfx.at("World", "Flicker", pn.pos, { volume = 0.35, range = 30 })
				end
			else
				setOff(pn, false)
				pn.nextFlick = now + 0.5
			end
		end
	end
	for _, slot in pool do
		local pn = slot.panel
		slot.light.Enabled = pn ~= nil and not pn.off and not blackout
		if pn then
			-- the Corridors are dimmer
			slot.light.Brightness = if pn.corridor then 0.9 else 1.6
		end
	end
	if hum then
		-- the hum dips when its light gets close, like the power is being pulled
		local d = State.pacerDist
		local want = if blackout then 0 else 0.22 * (if d < 30 then 0.5 + d / 60 else 1)
		hum.Volume += (want - hum.Volume) * 0.05
	end
	if player.Character == nil then
		return
	end
end)

_G.AtmosStatus = function(): string
	local lit = 0
	for _, slot in pool do
		if slot.light.Enabled then
			lit += 1
		end
	end
	return ("atmos: %d tubes, %d lit near, blackout %s"):format(#panels, lit, tostring(blackout))
end
