-- Your body: first person, walk or sprint (Shift, or the RUN button on a phone) on a stamina bar. Run it dry and
-- you're winded until it refills a little. In a cabinet: jump (or LEAVE) to get out.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local C = require(RS:WaitForChild("PacerConfig"))
local State = require(script.Parent:WaitForChild("ClientState"))
local LeaveEv = RS:WaitForChild("PacerNet"):WaitForChild("Leave")

local player = Players.LocalPlayer
player.CameraMode = Enum.CameraMode.LockFirstPerson
local wantSprint = false
local regenAt = 0

local function sprintAction(_, inputState: Enum.UserInputState, input: InputObject)
	if input.UserInputType == Enum.UserInputType.Touch then
		-- on a phone the button toggles (you're already holding the thumbstick)
		if inputState == Enum.UserInputState.Begin then
			wantSprint = not wantSprint
		end
	else
		wantSprint = inputState == Enum.UserInputState.Begin
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("PacerSprint", sprintAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift,
	Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("PacerSprint", "RUN")
ContextActionService:SetPosition("PacerSprint", UDim2.new(1, -170, 1, -150))

UserInputService.JumpRequest:Connect(function()
	if State.hidden then
		LeaveEv:FireServer()
	end
end)

local function onCharacter(char: Model)
	State.dead = false
	State.stamina = C.STAMINA
	State.winded = false
	wantSprint = false
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum.Died:Connect(function()
		State.dead = true
	end)
	char:GetAttributeChangedSignal("Hidden"):Connect(function()
		State.hidden = char:GetAttribute("Hidden") ~= nil
	end)
	State.hidden = false
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

local baseFov = 72
RunService.RenderStepped:Connect(function(dt: number)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or State.dead then
		return
	end
	local moving = hum.MoveDirection.Magnitude > 0.1
	local now = os.clock()
	local sprinting = wantSprint and moving and not State.winded and not State.hidden and State.stamina > 0
	if sprinting then
		State.stamina = math.max(0, State.stamina - C.STAMINA_DRAIN * dt)
		regenAt = now + C.REGEN_DELAY
		if State.stamina <= 0 then
			State.winded = true
			wantSprint = false
		end
	elseif now >= regenAt then
		State.stamina = math.min(C.STAMINA, State.stamina + C.STAMINA_REGEN * dt * (if moving then 0.6 else 1))
		if State.winded and State.stamina >= C.RECOVER_AT then
			State.winded = false
		end
	end
	State.sprinting = sprinting
	hum.WalkSpeed = if sprinting then C.SPRINT elseif State.winded then C.WALK * 0.75 else C.WALK
	local cam = workspace.CurrentCamera
	local fov = baseFov + (if sprinting then 8 else 0)
	cam.FieldOfView += (fov - cam.FieldOfView) * math.min(1, dt * 6)
end)

_G.ControlsStatus = function(): string
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return ("controls: stamina %d winded %s hidden %s speed %s touch %s"):format(State.stamina or -1, tostring(State.winded),
		tostring(State.hidden), if hum then tostring(hum.WalkSpeed) else "-", tostring(UserInputService.TouchEnabled))
end
