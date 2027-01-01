--!strict
-- The owner's test menu: a small button at the top, and a list of places to go straight to.  Nobody else ever has it: it is only made when
-- the server hands over the list (Spots.names), and the server asks again who you are every time you pick something.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Keys = require(script.Parent:WaitForChild("Keys"))
local Menu = {}
local gui: ScreenGui?, button: TextButton, list: Frame
local WIDE, HIGH, GAP = 188, 46, 6
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero,
	Enum.KeyCode.Minus, Enum.KeyCode.Equals, Enum.KeyCode.LeftBracket, Enum.KeyCode.RightBracket, Enum.KeyCode.Semicolon, Enum.KeyCode.Quote }
local SIGNS = { [10] = "0", [11] = "-", [12] = "=", [13] = "[", [14] = "]", [15] = ";", [16] = "'" }
Menu.open = false
Menu.changed = function() end

local function press(name: string, words: string, size: UDim2, at: UDim2, parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size, b.Position = size, at
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BackgroundTransparency = 0.4
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 16
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextTransparency = 0.1
	b.Text = words
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	b.Parent = parent
	return b
end

function Menu.show(on: boolean)
	if not gui then return end
	Menu.open = on
	list.Visible = on
	button.Text = on and "Close" or "Test"
	button.Modal = on -- gives you the pointer back, if you have one
	Menu.changed()
end

-- names: the places.  go: you picked this one.  light: the lamps, darker or brighter
function Menu.load(names: { string }, go: (number) -> (), light: (string) -> ())
	if gui then return end
	local g = Instance.new("ScreenGui")
	g.Name = "Menu"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 4 -- under the black
	g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	button = press("Test", "Test", UDim2.fromOffset(84, 40), UDim2.new(0.5, 0, 0, 10), g)
	button.AnchorPoint = Vector2.new(0.5, 0)
	list = Instance.new("Frame")
	list.Name = "Places"
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.new(0.5, 0, 0, 58)
	-- two next to each other, or more if the screen is too low for that
	local screen = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1180, 820)
	local across = 2
	while across < 4 and 58 + math.ceil(#names / across) * (HIGH + GAP) + 10 + HIGH > screen.Y and (across + 1) * (WIDE + GAP) < screen.X do across += 1 end
	local down = math.ceil(#names / across) * (HIGH + GAP)
	list.Size = UDim2.fromOffset(across * (WIDE + GAP) - GAP, down - GAP)
	list.BackgroundTransparency = 1
	list.Visible = false
	list.Parent = g
	local keys = UserInputService.KeyboardEnabled
	local function pick(i: number)
		Menu.show(false)
		go(i)
	end
	for i, name in names do
		local b = press(name, keys and (SIGNS[i] or i) .. "  " .. name or name, UDim2.fromOffset(WIDE, HIGH), UDim2.fromOffset((i - 1) % across * (WIDE + GAP), (i - 1) // across * (HIGH + GAP)), list)
		b.Activated:Connect(function() pick(i) end)
	end
	-- three small ones under the places
	for i, name in { "Darker", "Normal", "Brighter" } do
		local third = (across * (WIDE + GAP) - GAP - 2 * GAP) / 3
		local b = press(name, name, UDim2.fromOffset(third, HIGH), UDim2.fromOffset((i - 1) * (third + GAP), down + 10), list)
		b.Activated:Connect(function() light(name) end)
	end
	button.Activated:Connect(function() Menu.show(not Menu.open) end)
	-- with a keyboard: T, and then the number
	UserInputService.InputBegan:Connect(function(input, used)
		if used or not g.Enabled then return end
		if Keys.is(input, "test") then Menu.show(not Menu.open) end
		local i = Menu.open and not Keys.busy and table.find(KEYS, input.KeyCode)
		if i and names[i] then pick(i) end
	end)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
end

-- away while he has you
function Menu.play(on: boolean)
	if not gui then return end
	gui.Enabled = on
	if not on then Menu.show(false) end
end
return Menu
