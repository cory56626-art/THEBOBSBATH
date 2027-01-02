--!strict
-- The small round button that hangs at whatever you can open, shut or throw: a word to tap, or the key to press.  Roblox decides which one you are close to (ProximityPrompt),
-- and we whether there is a wall in between: a button on the wrong side of a wall looked like a breaker nobody can see.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Look = require(script.Parent:WaitForChild("Look"))
local Ask = { shown = 0, changed = function() end } -- how many there are on the screen: while there is one, E belongs to it (Lean)

local function show(prompt: ProximityPrompt, how: Enum.ProximityPromptInputType): () -> ()
	local touch = how == Enum.ProximityPromptInputType.Touch
	local long = prompt.HoldDuration > 0
	local px = Look.px
	local gui = Instance.new("BillboardGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name, gui.AlwaysOnTop, gui.Active, gui.ResetOnSpawn = "Ask", true, true, false
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(px(200), px(120))
	gui.Adornee = prompt.Parent
	local b: GuiButton, word: TextLabel
	if touch then
		-- a round button with the word on it
		local r = Look.round(gui, "Press", px(78), nil, prompt.ActionText, px(19))
		b, word = r.press, r.word
		b.Position = UDim2.fromScale(0.5, 0.42)
	else
		-- the key, and the word under it
		b = Look.plate(gui, "Press", how == Enum.ProximityPromptInputType.Gamepad and "X" or Keys.word("use"), px(22), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(px(36), px(36)),
			AutomaticSize = Enum.AutomaticSize.X, AutoButtonColor = false, BackgroundColor3 = Look.DARK, BackgroundTransparency = 0.35 })
		Look.make("UIPadding", b, { PaddingLeft = UDim.new(0, px(8)), PaddingRight = UDim.new(0, px(8)) })
		Look.make("UIStroke", b, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Look.INK, Transparency = 0.35, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter })
		word = Look.over(gui, prompt.ActionText, px(20), { Name = "Word", TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.42, px(24)), Size = UDim2.fromOffset(px(200), px(44)) })
	end
	-- held down: a line that fills up
	local line, fill = Look.bar(gui, 12, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.98), Size = UDim2.fromOffset(px(110), px(9)), Visible = false })
	local links: { RBXScriptConnection } = {}
	local function on(signal: RBXScriptSignal, what: (...any) -> ()) table.insert(links, signal:Connect(what)) end
	on(b.InputBegan, function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then prompt:InputHoldBegin() end
	end)
	on(b.InputEnded, function(i: InputObject)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then prompt:InputHoldEnd() end
	end)
	on(prompt:GetPropertyChangedSignal("ActionText"), function() word.Text = prompt.ActionText end)
	local turn = 0
	if long then
		on(prompt.PromptButtonHoldBegan, function()
			turn += 1
			local mine, since = turn, os.clock()
			line.Visible = true
			while turn == mine and gui.Parent do
				fill((os.clock() - since) / prompt.HoldDuration, Look.WARM)
				task.wait()
			end
		end)
		on(prompt.PromptButtonHoldEnded, function()
			turn += 1
			line.Visible = false
		end)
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
