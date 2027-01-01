--!strict
-- The test menu: a small button at the top, and a list to scroll through with everybody who is here, places to go straight to, and whatever else there is to try.
-- Only the owner and whoever the owner has let in ever have it: it is only made when the server hands over the list (Spots.names), and the server asks again who you are
-- every time you pick something.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Keys = require(script.Parent:WaitForChild("Keys"))
local Menu = {}
local gui: ScreenGui?, button: TextButton, list: ScrollingFrame
local HIGH, GAP, EDGE, TOP = 46, 6, 10, 58 -- of a button; between two; round the list; where it begins
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero,
	Enum.KeyCode.Minus, Enum.KeyCode.Equals, Enum.KeyCode.LeftBracket, Enum.KeyCode.RightBracket, Enum.KeyCode.Semicolon, Enum.KeyCode.Quote }
local SIGNS = { [10] = "0", [11] = "-", [12] = "=", [13] = "[", [14] = "]", [15] = ";", [16] = "'" }
Menu.open = false
Menu.changed = function() end
local lay: () -> () = function() end

local function press(name: string, words: string, parent: Instance): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BackgroundTransparency = 0.4
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 16
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextTransparency = 0.1
	b.TextTruncate = Enum.TextTruncate.AtEnd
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
	if on then lay() end
	list.Visible = on
	button.Text = on and "Close" or "Test"
	button.Modal = on -- gives you the pointer back, if you have one
	Menu.changed()
end

-- how wide everything is and how high, on a screen of this size.  Two next to each other on a phone, three where there is room
function Menu.sizes(wide: number, high: number): (number, number, number, number)
	local across = wide >= 700 and 3 or 2
	local w = math.min(188 * across + GAP * (across - 1) + 2 * EDGE + 8, wide - 16)
	return across, (w - 2 * EDGE - 8 - GAP * (across - 1)) / across, w, math.max(120, high - TOP - 12)
end

-- the middle of the button: the middle of the screen, or further left if the settings button (Options) is there
function Menu.middle(wide: number): number return math.min(wide / 2, wide - 164 - 88 - 8 - 42) end

-- names: the places, and kinds: the heading each of them is under.  go: you picked this one, or this player.  light: the lamps, darker or brighter
function Menu.load(names: { string }, kinds: { string }, go: (number | Player) -> (), light: (string) -> ())
	if gui then return end
	local g = Instance.new("ScreenGui")
	g.Name = "Menu"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 4 -- under the black
	g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	button = press("Test", "Test", g)
	button.Size, button.Position = UDim2.fromOffset(84, 40), UDim2.fromOffset(590, 10)
	button.AnchorPoint = Vector2.new(0.5, 0)
	list = Instance.new("ScrollingFrame")
	list.Name = "Places"
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.new(0.5, 0, 0, TOP)
	list.BackgroundColor3, list.BackgroundTransparency, list.BorderSizePixel = Color3.fromRGB(19, 18, 15), 0.2, 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness, list.ScrollBarImageColor3 = 6, Color3.fromRGB(255, 222, 107)
	list.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = list
	list.Parent = g
	local keys = UserInputService.KeyboardEnabled
	local function pick(i: number | Player)
		Menu.show(false)
		go(i)
	end
	local heads: { [string]: TextLabel } = {}
	local rows: { [string]: { GuiObject } } = {} -- what is under each heading
	local order: { string } = { "Go to a player" }
	local function head(words: string)
		local t = Instance.new("TextLabel")
		t.Name = "Head"
		t.BackgroundTransparency, t.Font, t.TextSize, t.TextColor3 = 1, Enum.Font.GothamMedium, 13, Color3.fromRGB(255, 222, 107)
		t.TextXAlignment, t.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Bottom
		t.Text = words
		t.Parent = list
		heads[words], rows[words] = t, {}
	end
	head(order[1])
	for i, name in names do
		local kind = kinds[i] or "Places"
		if not heads[kind] then
			head(kind)
			table.insert(order, kind)
		end
		local b = press(name, keys and i <= #KEYS and (SIGNS[i] or i) .. "  " .. name or name, list)
		b.Activated:Connect(function() pick(i) end)
		table.insert(rows[kind], b)
	end
	head("Lamps")
	table.insert(order, "Lamps")
	for _, name in { "Darker", "Normal", "Brighter" } do
		local b = press(name, name, list)
		b.Activated:Connect(function() light(name) end)
		table.insert(rows.Lamps, b)
	end
	local alone = Instance.new("TextLabel")
	alone.Name = "Alone"
	alone.BackgroundTransparency, alone.Font, alone.TextSize, alone.TextColor3, alone.TextTransparency = 1, Enum.Font.Gotham, 15, Color3.new(1, 1, 1), 0.45
	alone.TextXAlignment, alone.Text = Enum.TextXAlignment.Left, "Nobody else is here"
	alone.Parent = list
	local who: { [Player]: TextButton } = {}
	lay = function()
		-- everybody else who is here now
		for p, b in who do
			if p.Parent ~= Players then
				b:Destroy()
				who[p] = nil
			end
		end
		local people: { GuiObject } = {}
		for _, p in Players:GetPlayers() do
			if p == Players.LocalPlayer then continue end
			if not who[p] then
				local b = press("Player", p.DisplayName, list)
				b.Activated:Connect(function() pick(p) end)
				who[p] = b
			end
			table.insert(people, who[p])
		end
		alone.Visible = #people == 0
		rows[order[1]] = #people > 0 and people or { alone }
		local camera = workspace.CurrentCamera
		local screen = camera and camera.ViewportSize or Vector2.new(1180, 820)
		local across, one, wide, high = Menu.sizes(screen.X, screen.Y)
		local y = 2
		for _, kind in order do
			heads[kind].Position, heads[kind].Size = UDim2.fromOffset(EDGE + 2, y), UDim2.fromOffset(wide - 2 * EDGE, 24)
			y += 30
			for i, b in rows[kind] do
				b.Position = UDim2.fromOffset(EDGE + (i - 1) % across * (one + GAP), y + (i - 1) // across * (HIGH + GAP))
				b.Size = UDim2.fromOffset(one, HIGH)
			end
			y += math.ceil(#rows[kind] / across) * (HIGH + GAP)
		end
		y += EDGE - GAP
		list.Size, list.CanvasSize = UDim2.fromOffset(wide, math.min(y, high)), UDim2.fromOffset(0, y)
	end
	button.Activated:Connect(function() Menu.show(not Menu.open) end)
	local function again()
		local c = workspace.CurrentCamera
		button.Position = UDim2.fromOffset(Menu.middle(c and c.ViewportSize.X or 1180), 10)
		if Menu.open then lay() end
	end
	again()
	Players.PlayerAdded:Connect(again)
	Players.PlayerRemoving:Connect(function() task.defer(again) end)
	local camera = workspace.CurrentCamera
	if camera then camera:GetPropertyChangedSignal("ViewportSize"):Connect(again) end
	-- with a keyboard: T, and then the number
	UserInputService.InputBegan:Connect(function(input, used)
		if used or not g.Enabled then return end
		if Keys.is(input, "test") then Menu.show(not Menu.open) end
		local i = Menu.open and not Keys.busy and table.find(KEYS, input.KeyCode)
		if i and names[i] then pick(i) end
	end)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = g
	lay()
end

-- away while he has you
function Menu.play(on: boolean)
	if not gui then return end
	gui.Enabled = on
	if not on then Menu.show(false) end
end
return Menu
