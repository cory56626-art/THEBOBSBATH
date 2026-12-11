-- Your flashlight: F (or the LIGHT button on a phone). The server switches the beam in your head on for everyone
-- else to see; for you, a beam follows your camera (so it points where you look, up and down too). The battery
-- runs down while it's on and creeps back while it's off. Near the Pacer, it stutters.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")

local State = require(script.Parent:WaitForChild("ClientState"))
local LightEv = RS:WaitForChild("PacerNet"):WaitForChild("Light")
local player = Players.LocalPlayer

local function toggle(_, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		LightEv:FireServer()
	end
	return Enum.ContextActionResult.Sink
end
ContextActionService:BindAction("PacerLight", toggle, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("PacerLight", "LIGHT")
ContextActionService:SetPosition("PacerLight", UDim2.new(1, -170, 1, -230))

-- your own beam, on the camera
local holder = Instance.new("Part")
holder.Name = "MyFlashlight"
holder.Anchored = true
holder.CanCollide = false
holder.CanQuery = false
holder.CanTouch = false
holder.Transparency = 1
holder.Size = Vector3.new(0.2, 0.2, 0.2)
holder.Parent = workspace.CurrentCamera
local beam = Instance.new("SpotLight")
beam.Face = Enum.NormalId.Front
beam.Angle = 52
beam.Range = 60
beam.Brightness = 3.2
beam.Color = Color3.fromRGB(255, 238, 205)
beam.Shadows = true
beam.Enabled = false
beam.Parent = holder

-- the battery
local gui = Instance.new("ScreenGui")
gui.Name = "Battery"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")
local back = Instance.new("Frame")
back.AnchorPoint = Vector2.new(0, 1)
back.Position = UDim2.new(0, 22, 1, -22)
back.Size = UDim2.new(0, 120, 0, 7)
back.BackgroundColor3 = Color3.fromRGB(20, 18, 12)
back.BackgroundTransparency = 0.4
back.BorderSizePixel = 0
back.Parent = gui
local bar = Instance.new("Frame")
bar.Size = UDim2.fromScale(1, 1)
bar.BackgroundColor3 = Color3.fromRGB(240, 226, 178)
bar.BorderSizePixel = 0
bar.Parent = back
local cap = Instance.new("TextLabel")
cap.AnchorPoint = Vector2.new(0, 1)
cap.Position = UDim2.new(0, 0, 0, -3)
cap.Size = UDim2.new(1, 0, 0, 16)
cap.BackgroundTransparency = 1
cap.Font = Enum.Font.SpecialElite
cap.TextSize = 14
cap.TextXAlignment = Enum.TextXAlignment.Left
cap.TextColor3 = Color3.fromRGB(240, 226, 178)
cap.Text = "LIGHT"
cap.Parent = back

local flickOff = false
local flickAt = 0
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local on = char ~= nil and char:GetAttribute("Light") == true and not State.dead
	local bat = if char then char:GetAttribute("Battery") or 100 else 100
	-- keep your own head beam off on your screen (the camera one replaces it)
	local head = char and char:FindFirstChild("Head")
	local headBeam = head and head:FindFirstChild("Flashlight") :: SpotLight?
	if headBeam and headBeam.Enabled then
		headBeam.Enabled = false
	end
	local now = os.clock()
	if now >= flickAt then
		-- it stutters near the Pacer, and when the battery's nearly gone
		local near = State.pacerDist < 26
		local low = bat < 12
		if (near or low) and math.random() < (if near then 0.45 else 0.15) then
			flickOff = not flickOff
			flickAt = now + 0.03 + math.random() * 0.12
		else
			flickOff = false
			flickAt = now + 0.1 + math.random() * 0.4
		end
	end
	local cam = workspace.CurrentCamera
	holder.CFrame = cam.CFrame * CFrame.new(0.6, -0.5, -0.4)
	beam.Enabled = on and not flickOff
	beam.Brightness = 3.2 * math.clamp(bat / 25, 0.35, 1)
	bar.Size = UDim2.fromScale(math.clamp(bat / 100, 0, 1), 1)
	bar.BackgroundColor3 = if bat < 15 then Color3.fromRGB(200, 90, 60) else Color3.fromRGB(240, 226, 178)
	back.Visible = on or bat < 99.5
	cap.Text = if on then "LIGHT ON" else "LIGHT"
end)

_G.FlashlightStatus = function(): string
	local char = player.Character
	return ("light: %s battery %s"):format(tostring(char and char:GetAttribute("Light")),
		tostring(char and char:GetAttribute("Battery")))
end
