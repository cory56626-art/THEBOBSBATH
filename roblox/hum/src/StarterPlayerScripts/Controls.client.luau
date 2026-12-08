-- How you move and what your camera does.
--   explorer  first person; sprint (Shift / RUN) uses stamina, run dry and you're winded; crouch (C / CROUCH) is slow
--             and nearly silent; the flashlight (F / LIGHT) drains a battery that recharges while it's off
--   entity    each one has its own camera and buttons (abilities run on the server: see Sim.useAbility)
--               The Pose      over the shoulder; frozen while anyone looks at it; Q blink, E lights out
--               The Listener  first person and nearly blind; it sees sounds (Atmos draws them); Q click, E hush, R lunge
--               The Pacer     a low chase camera that widens as it runs; hold Shift to sprint, E second wind
-- Also reports where the camera looks a few times a second (the server needs it for the Pose).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local C = require(ReplicatedStorage:WaitForChild("HumConfig"))
local Sfx = require(ReplicatedStorage:WaitForChild("Sfx"))
local State = require(script.Parent:WaitForChild("ClientState"))
local Net = ReplicatedStorage:WaitForChild("Net")
local Action = Net:WaitForChild("Action") :: RemoteEvent
local Event = Net:WaitForChild("Event") :: RemoteEvent
local CamReport = Net:WaitForChild("Cam") :: UnreliableRemoteEvent

-- our own roster replaces the player list (bots belong on it too)
task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
		end) then
			break
		end
		task.wait(0.5)
	end
end)

local CROUCH_EYE = -1.4 -- studs the view drops when crouching
local BATTERY_DRAIN, BATTERY_RECHARGE = 0.45, 0.35

local sprintHeld, sprintToggled = false, false
local sinceSprint = 99
local crouching = false
local panting: Sound? = nil
local sentState = ""

-------------------------------------------------------------------------------- flashlight beam (local, from the camera)
local beamPart = Instance.new("Part")
beamPart.Name = "FlashlightBeam"
beamPart.Anchored = true
beamPart.CanCollide = false
beamPart.CanQuery = false
beamPart.CanTouch = false
beamPart.Transparency = 1
beamPart.Size = Vector3.new(0.2, 0.2, 0.2)
local beam = Instance.new("SpotLight")
beam.Face = Enum.NormalId.Front
beam.Angle = 52
beam.Range = 60
beam.Brightness = 2.8
beam.Color = Color3.fromRGB(255, 244, 220)
beam.Shadows = true
beam.Enabled = false
beam.Parent = beamPart

local function sendState()
	local s = ("%s%s%s"):format(tostring(crouching), tostring(State.sprinting), tostring(State.lightOn))
	if s ~= sentState then
		sentState = s
		Action:FireServer("state", crouching, State.sprinting, State.lightOn)
	end
end

local function setLight(on: boolean)
	if on and (State.battery <= 0 or State.role ~= "survivor") then
		on = false
	end
	if State.lightOn == on then
		return
	end
	State.set("lightOn", on)
	beam.Enabled = on
	Sfx.play("Ui", "FlashClick", nil, { volume = 0.5 })
	sendState()
end

local function setCrouch(on: boolean)
	if crouching == on then
		return
	end
	crouching = on
	if on then
		sprintToggled = false
	end
	sendState()
end

-------------------------------------------------------------------------------- explorer input
local function onSprint(_, inputState: Enum.UserInputState, input: InputObject)
	if State.role ~= "survivor" then
		return Enum.ContextActionResult.Pass
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		if inputState == Enum.UserInputState.Begin then
			sprintToggled = not sprintToggled
		end
	else
		sprintHeld = inputState == Enum.UserInputState.Begin
	end
	if sprintHeld or sprintToggled then
		setCrouch(false)
	end
	return Enum.ContextActionResult.Sink
end
local function onCrouch(_, inputState: Enum.UserInputState)
	if inputState == Enum.UserInputState.Begin then
		setCrouch(not crouching)
	end
	return Enum.ContextActionResult.Sink
end
local function onLight(_, inputState: Enum.UserInputState)
	if inputState == Enum.UserInputState.Begin then
		setLight(not State.lightOn)
	end
	return Enum.ContextActionResult.Sink
end

local function bindExplorer()
	ContextActionService:BindAction("Sprint", onSprint, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("Sprint", "RUN")
	ContextActionService:SetPosition("Sprint", UDim2.new(1, -95, 1, -175))
	ContextActionService:BindAction("Crouch", onCrouch, true, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle("Crouch", "CROUCH")
	ContextActionService:SetPosition("Crouch", UDim2.new(1, -170, 1, -120))
	ContextActionService:BindAction("Flashlight", onLight, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("Flashlight", "LIGHT")
	ContextActionService:SetPosition("Flashlight", UDim2.new(1, -170, 1, -190))
end
local function unbindExplorer()
	for _, a in { "Sprint", "Crouch", "Flashlight" } do
		ContextActionService:UnbindAction(a)
	end
	sprintHeld, sprintToggled = false, false
	setCrouch(false)
	setLight(false)
end

-------------------------------------------------------------------------------- entity input
local KEYS: { [string]: { Enum.KeyCode } } = {
	Q = { Enum.KeyCode.Q, Enum.KeyCode.ButtonX }, E = { Enum.KeyCode.E, Enum.KeyCode.ButtonY },
	R = { Enum.KeyCode.R, Enum.KeyCode.ButtonB }, Shift = { Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3 },
}
local bound: { string } = {}
local BUTTONS = { UDim2.new(1, -95, 1, -175), UDim2.new(1, -170, 1, -120), UDim2.new(1, -170, 1, -190) }
local hushOn = false

local function bindEntity(kind: string)
	local def = C.ENTITIES[kind]
	for i, a in def.abilities do
		local name = "Ability" .. a.id
		ContextActionService:BindAction(name, function(_, inputState: Enum.UserInputState, input: InputObject)
			if a.id == "Sprint" then
				local touch = input.UserInputType == Enum.UserInputType.Touch
				if touch then
					if inputState == Enum.UserInputState.Begin then
						State.set("sprinting", not State.sprinting)
						Action:FireServer("ability", "Sprint", State.sprinting)
					end
				elseif inputState == Enum.UserInputState.Begin or inputState == Enum.UserInputState.End then
					State.set("sprinting", inputState == Enum.UserInputState.Begin)
					Action:FireServer("ability", "Sprint", State.sprinting)
				end
			elseif inputState == Enum.UserInputState.Begin then
				if a.id == "Hush" then
					hushOn = not hushOn
					Action:FireServer("ability", "Hush", hushOn)
				else
					Action:FireServer("ability", a.id)
				end
			end
			return Enum.ContextActionResult.Sink
		end, true, table.unpack(KEYS[a.key]))
		ContextActionService:SetTitle(name, a.label)
		ContextActionService:SetPosition(name, BUTTONS[i] or BUTTONS[1])
		table.insert(bound, name)
	end
end
local function unbindEntity()
	for _, n in bound do
		ContextActionService:UnbindAction(n)
	end
	table.clear(bound)
	hushOn = false
	State.set("sprinting", false)
end

-------------------------------------------------------------------------------- roles and cameras
local function applyCamera()
	local cam = workspace.CurrentCamera
	if State.role == "survivor" then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	elseif State.entity == "Listener" then
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = 0.5
	else
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = if State.entity == "Pose" then 9 else 7
		player.CameraMaxZoomDistance = if State.entity == "Pose" then 15 else 12
	end
	if cam then
		cam.FieldOfView = 70
	end
end

Event.OnClientEvent:Connect(function(what: string, a: any, b: any, c: any)
	if what == "role" then
		local was = State.role .. tostring(State.entity)
		State.set("entity", b)
		State.set("returnAt", os.clock() + (c or 0))
		State.set("role", a)
		if was ~= a .. tostring(b) then
			unbindEntity()
			unbindExplorer()
			if a == "survivor" then
				bindExplorer()
			else
				bindEntity(b)
			end
			applyCamera()
		end
	elseif what == "cooldown" then
		local cd = State.cooldowns
		cd[a] = os.clock() + (b or 0)
		State.set("cooldowns", cd)
	end
end)
bindExplorer()
applyCamera()

-------------------------------------------------------------------------------- per frame
local camSentAt = 0
local fovKick = 0
local bobT = 0

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	local moving = hum ~= nil and hum.MoveDirection.Magnitude > 0.1

	if State.role == "survivor" then
		-- stamina
		local wantSprint = (sprintHeld or sprintToggled) and moving and not State.winded and not State.aiming
		if wantSprint then
			State.stamina = math.max(0, State.stamina - C.STAMINA_DRAIN * dt)
			sinceSprint = 0
			if State.stamina <= 0 then
				State.set("winded", true)
				sprintToggled = false
			end
		else
			sinceSprint += dt
			if sinceSprint > C.REGEN_DELAY then
				State.stamina = math.min(C.STAMINA, State.stamina + C.STAMINA_REGEN * dt * (if moving then 0.6 else 1))
			end
			if State.winded and State.stamina >= C.RECOVER_AT then
				State.set("winded", false)
			end
		end
		if State.sprinting ~= wantSprint then
			State.sprinting = wantSprint
			sendState()
		end
		if hum and hum.Health > 0 then
			hum.AutoRotate = true
			hum.WalkSpeed = if wantSprint then C.SPRINT
				elseif crouching then C.CROUCH
				elseif State.aiming then C.CROUCH + 1
				elseif State.winded then C.WINDED
				else C.WALK
			-- crouching lowers the view (an R6 body has no hip height to lower; Poser bends the body for everyone else)
			local off = hum.CameraOffset
			local wantY = if crouching then CROUCH_EYE else 0
			if math.abs(off.Y - wantY) > 0.01 or off.X ~= 0 then
				hum.CameraOffset = Vector3.new(0, off.Y + (wantY - off.Y) * math.min(1, dt * 10), 0)
			end
		end
		if State.winded and not panting then
			panting = Sfx.loop("Ui", "Panting", nil, { volume = 0.4 })
		elseif not State.winded and panting then
			panting:Destroy()
			panting = nil
		end
		-- battery
		if State.lightOn then
			State.battery = math.max(0, State.battery - BATTERY_DRAIN * dt)
			if State.battery <= 0 then
				setLight(false)
			end
		else
			State.battery = math.min(100, State.battery + BATTERY_RECHARGE * dt)
		end
		local flicker = State.battery < 12 and math.random() < 0.06
		beam.Brightness = if flicker then 0.3 else 2.8
		if cam then
			beamPart.Parent = cam
			beamPart.CFrame = cam.CFrame * CFrame.new(0.5, -0.45, 0)
			cam.FieldOfView = cam.FieldOfView + ((if State.aiming then 52 else 70) - cam.FieldOfView) * math.min(1, dt * 8)
		end
		-- the server's copy of my flashlight is for everyone else
		local head = char and char:FindFirstChild("Head")
		local headLight = head and head:FindFirstChild("Flashlight")
		if headLight and headLight:IsA("SpotLight") then
			headLight.Enabled = false
		end
	else
		-- an entity: the server sets how fast it may go
		if panting then
			panting:Destroy()
			panting = nil
		end
		if hum and char then
			local max = char:GetAttribute("MaxSpeed")
			hum.WalkSpeed = if type(max) == "number" then max else C.ENTITIES[State.entity or "Pose"].speed
			hum.AutoRotate = char:GetAttribute("Frozen") ~= true -- a watched Pose can't even turn
		end
		local bob = 0
		if cam and char then
			local target = 70
			if State.entity == "Pacer" then
				local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local v = if root then Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude else 0
				target = 70 + math.clamp((v - 13) / 18, 0, 1) * 22
				-- winded: the view heaves
				bobT += dt
				bob = if char:GetAttribute("Exhausted") == true then math.sin(bobT * 7) * 0.18 else 0
			elseif State.entity == "Listener" then
				target = 78
			end
			fovKick += (target - fovKick) * math.min(1, dt * 5)
			cam.FieldOfView = fovKick
		end
		-- the eye sits where the entity's head is (the server works it out: EyeY). This client owns CameraOffset
		-- in both roles, so a value the server set can't be lost to a local write.
		if hum and char then
			local eye = char:GetAttribute("EyeY")
			local want = Vector3.new(bob, if type(eye) == "number" then eye else 0, 0)
			if (hum.CameraOffset - want).Magnitude > 1e-3 then
				hum.CameraOffset = want
			end
		end
		beamPart.Parent = nil
	end

	-- where my camera looks (for the Pose)
	if cam and os.clock() - camSentAt > 0.16 then
		camSentAt = os.clock()
		local p, l = cam.CFrame.Position, cam.CFrame.LookVector
		CamReport:FireServer(p.X, p.Y, p.Z, l.X, l.Y, l.Z)
	end
end)

player.CharacterAdded:Connect(function(char)
	-- my own name tag would float over my view
	task.spawn(function()
		local head = char:WaitForChild("Head", 10)
		local tag = head and head:WaitForChild("NameTag", 10)
		if tag and tag:IsA("BillboardGui") then
			tag.Enabled = false
			tag:GetPropertyChangedSignal("Enabled"):Connect(function()
				if tag.Enabled then
					tag.Enabled = false
				end
			end)
		end
	end)
	State.set("lightOn", false)
	beam.Enabled = false
	State.stamina = C.STAMINA
	State.set("winded", false)
	sprintToggled = false
	crouching = false
	sentState = ""
	sendState()
	applyCamera()
end)

-- for the diagnostics reporter
_G.ControlsStatus = function(): string
	return ("role=%s entity=%s stamina=%d battery=%d light=%s"):format(State.role, tostring(State.entity),
		State.stamina, State.battery, tostring(State.lightOn))
end

