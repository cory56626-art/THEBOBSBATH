--!strict
-- The small round button that hangs at whatever you can open, shut or throw: a word to tap, or the key to press.  Roblox decides which one you are close to (ProximityPrompt),
-- and we whether there is a wall in between: a button on the wrong side of a wall looked like a breaker nobody can see.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Ask = { shown = 0, changed = function() end } -- how many there are on the screen: while there is one, E belongs to it (Lean)
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local function show(prompt: ProximityPrompt, how: Enum.ProximityPromptInputType): () -> ()
	local touch = how == Enum.ProximityPromptInputType.Touch
	local long = prompt.HoldDuration > 0
	local gui = Instance.new("BillboardGui")
	gui.Name, gui.AlwaysOnTop, gui.Active, gui.ResetOnSpawn = "Ask", true, true, false
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(150, 110)
	gui.Adornee = prompt.Parent
	local b = Instance.new("TextButton")
	b.AnchorPoint, b.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.42)
	b.Size = touch and UDim2.fromOffset(68, 68) or UDim2.fromOffset(34, 34)
	b.BackgroundColor3, b.BackgroundTransparency = BLACK, 0.5
	b.Font, b.TextColor3, b.TextTransparency = Enum.Font.GothamMedium, WHITE, 0.1
	b.TextSize, b.TextWrapped = touch and 15 or 17, true
	b.Text = touch and prompt.ActionText or how == Enum.ProximityPromptInputType.Gamepad and "X" or Keys.word("use")
	b.AutoButtonColor = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode, s.Color, s.Transparency, s.Thickness = Enum.ApplyStrokeMode.Border, WHITE, 0.45, 2
	s.Parent = b
	b.Parent = gui
	local word: TextLabel? = nil
	if not touch then
		local w = Instance.new("TextLabel")
		w.BackgroundTransparency, w.Font, w.TextSize, w.TextColor3 = 1, Enum.Font.GothamMedium, 14, WHITE
		w.TextStrokeTransparency = 0.6
		w.AnchorPoint, w.Position, w.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.42, 22), UDim2.fromOffset(150, 18)
		w.Text = prompt.ActionText
		w.Parent = gui
		word = w
	end
	-- held down: a line that fills up
	local line = Instance.new("Frame")
	line.AnchorPoint, line.Position, line.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.98), UDim2.fromOffset(90, 5)
	line.BackgroundColor3, line.BackgroundTransparency, line.BorderSizePixel = BLACK, 0.5, 0
	line.Visible = false
	local full = Instance.new("Frame")
	full.BackgroundColor3, full.BorderSizePixel, full.Size = WHITE, 0, UDim2.fromScale(0, 1)
	full.Parent = line
	line.Parent = gui
	local links: { RBXScriptConnection } = {}
	local function on(signal: RBXScriptSignal, what: (...any) -> ()) table.insert(links, signal:Connect(what)) end
	on(b.InputBegan, function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then prompt:InputHoldBegin() end
	end)
	on(b.InputEnded, function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then prompt:InputHoldEnd() end
	end)
	on(prompt:GetPropertyChangedSignal("ActionText"), function()
		if word then word.Text = prompt.ActionText else b.Text = prompt.ActionText end
	end)
	if long then
		on(prompt.PromptButtonHoldBegan, function()
			line.Visible, full.Size = true, UDim2.fromScale(0, 1)
			full:TweenSize(UDim2.fromScale(1, 1), Enum.EasingDirection.In, Enum.EasingStyle.Linear, prompt.HoldDuration, true)
		end)
		on(prompt.PromptButtonHoldEnded, function() line.Visible = false end)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return function()
		for _, l in links do l:Disconnect() end
		gui:Destroy()
	end
end

type One = { at: Attachment | BasePart, far: number, spot: (number, number) -> (number, number), open: boolean }
local all: { [ProximityPrompt]: One } = {}
table.insert(Keys.changed, function() for p in all do p.KeyboardKeyCode = Keys.of("use") end end)
local function where(at: Attachment | BasePart): Vector3 return at:IsA("Attachment") and at.WorldPosition or (at :: BasePart).Position end
-- spot: the point that has to be in plain sight, for somebody whose eyes are at x, z
function Ask.add(prompt: ProximityPrompt, spot: (number, number) -> (number, number))
	local one: One = { at = prompt.Parent :: any, far = prompt.MaxActivationDistance, spot = spot, open = false }
	all[prompt] = one
	prompt.MaxActivationDistance = 0 -- until you have been seen to see it (step)
	prompt.KeyboardKeyCode = Keys.of("use")
	prompt.Style = Enum.ProximityPromptStyle.Custom
	local hide: (() -> ())? = nil
	local function away()
		if hide then
			hide()
			hide = nil
			Ask.shown -= 1
			Ask.changed()
		end
	end
	prompt.PromptShown:Connect(function(how: Enum.ProximityPromptInputType)
		away()
		Ask.shown += 1
		Ask.changed()
		hide = show(prompt, how)
	end)
	prompt.PromptHidden:Connect(away)
	prompt.Destroying:Connect(function()
		all[prompt] = nil
		away()
	end)
end
-- a few times a second.  eye: your eyes
local again = 0
function Ask.step(now: number, eye: Vector3)
	if now < again then return end
	again = now + 0.1
	for prompt, one in all do
		local p = where(one.at)
		local d = (p.X - eye.X) ^ 2 + (p.Z - eye.Z) ^ 2
		local open = false
		if d < (one.far + 6) ^ 2 then
			local x, z = one.spot(eye.X, eye.Z)
			open = Place.clear(eye.X, eye.Z, x, z)
		end
		if open ~= one.open then
			one.open = open
			prompt.MaxActivationDistance = open and one.far or 0
		end
	end
end
Ask.state = function() return all end
return Ask
