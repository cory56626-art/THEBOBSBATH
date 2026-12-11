-- Level 0's light and noise. There are hundreds of fluorescent troffers; real lights go in the 16 nearest you,
-- moved as you walk. A few flicker, a few are dead, and in the dark patches most of them are (the air goes dark
-- there too). When the Pacer is near, the tubes round it stutter and go out: its bulb pulls the power.
-- Blackouts (the server's Blackout attribute): every tube dies for a few seconds, then they stutter back on.
-- Over it all, the hum.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Sfx = require(RS:WaitForChild("Sfx"))
local C = require(RS:WaitForChild("PacerConfig"))
local Level = require(RS:WaitForChild("Level"))
local State = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer
local level = workspace:WaitForChild("Level")
local lightsFolder = level:WaitForChild("Lights")
task.wait(0.5) -- let the panels arrive

local PANEL_ON = Color3.fromRGB(255, 249, 230) -- as WorldBuild makes them
local PANEL_OFF = Color3.fromRGB(150, 146, 128)
local POOL = 16
-- the same layout the server built (same seed): which regions are the dark patches
local data = Level.generate(C.SEED, C)
local function darkAt(p: Vector3): boolean
	local n = C.ROOMS
	local i = math.clamp(math.floor(p.X / C.CELL) // data.pitch, 0, n - 1)
	local j = math.clamp(math.floor(p.Z / C.CELL) // data.pitch, 0, n - 1)
	local r = data.rooms[j * n + i + 1]
	return r ~= nil and r.dark
end

type Panel = { part: BasePart, pos: Vector3, state: string, off: boolean, nextFlick: number, corridor: boolean }
local panels: { Panel } = {}
local function addPanel(p: Instance)
	if p:IsA("BasePart") then
		local st = p:GetAttribute("State") or "on"
		table.insert(panels, { part = p, pos = p.Position, state = st, off = st == "dead", nextFlick = 0,
			corridor = p:GetAttribute("Dark") == true })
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
	l.Angle = 160
	l.Range = 22
	l.Brightness = 1.8
	l.Color = Color3.fromRGB(255, 243, 214)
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
		Lighting.Ambient = Color3.fromRGB(6, 6, 5)
		Sfx.play("World", "Flicker", nil, { volume = 1.4, pitch = 0.55 })
	else
		for _, pn in panels do
			backAt[pn] = now + 0.3 + math.random() * 2.2
		end
		Sfx.play("World", "Flicker", nil, { volume = 0.9, pitch = 0.8 })
	end
end
RS:GetAttributeChangedSignal("Blackout"):Connect(onBlackout)
onBlackout()

-- the air: bright and flat in the lit rooms, dark in the dead patches, black in a blackout
local DARK_AMBIENT = Color3.fromRGB(16, 14, 10)
local ambient = AMBIENT
local inDark = false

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

	inDark = darkAt(me)
	local wantAmb = if blackout then Color3.fromRGB(6, 6, 5) elseif inDark then DARK_AMBIENT else AMBIENT
	ambient = ambient:Lerp(wantAmb, if blackout then 1 else 0.04)
	Lighting.Ambient = ambient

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
			-- the last few tubes in a dead patch are tired
			slot.light.Brightness = if pn.corridor then 1.1 else 1.8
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
	return ("atmos: %d tubes, %d lit near, blackout %s, dark %s"):format(#panels, lit, tostring(blackout), tostring(inDark))
end
