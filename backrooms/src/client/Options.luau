--!strict
-- The settings: a small button at the top, and a panel with switches, sliders and your keys.  The game doesn't stop while it is open, there are others in it.
-- What you pick is kept for the next time you come (server Kept).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Wishes = require(Shared:WaitForChild("Wishes"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Options = { open = false, wishes = Wishes.fresh(), changed = function() end }
local WARM, DARK, WHITE = Color3.fromRGB(255, 222, 107), Color3.fromRGB(19, 18, 15), Color3.new(1, 1, 1)
local PLAIN, BOLD = Enum.Font.Gotham, Enum.Font.GothamMedium
local ROW = 50

local gui: ScreenGui, button: TextButton, panel: Frame, scroll: ScrollingFrame
local tell: (any) -> (), use: (any) -> () = function() end, function() end
local touched = false -- you have changed something yourself: then what comes from the server is too late
local paint: { () -> () } = {} -- every row, drawn as things are now
local picking: string? = nil -- the one you are picking a key for
local due: number? = nil
local hasTest = false

local function make(class: string, parent: Instance, with: { [string]: any }): any
	local i = Instance.new(class :: any) :: any
	for k, v in with do i[k] = v end
	if i:IsA("GuiObject") then i.BorderSizePixel = 0 end
	i.Parent = parent
	return i
end
local function round(of: Instance, r: number?) make("UICorner", of, { CornerRadius = r and UDim.new(0, r) or UDim.new(1, 0) }) end
local function words(parent: Instance, text: string, big: number, with: { [string]: any }): TextLabel
	local t = make("TextLabel", parent, { BackgroundTransparency = 1, Font = PLAIN, TextSize = big, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left, Text = text, Size = UDim2.fromScale(1, 1) })
	for k, v in with do t[k] = v end
	return t
end
local function draw() for _, p in paint do p() end end
local function changed()
	touched = true
	use(Options.wishes)
	draw()
	due = os.clock() + 0.5
end

local order = 0
local function row(name: string, high: number?): Frame
	order += 1
	return make("Frame", scroll, { Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, high or ROW), LayoutOrder = order })
end
local function heading(text: string): Frame
	local r = row("Head", 34)
	words(r, text, 13, { Font = BOLD, TextColor3 = WARM, TextTransparency = 0.1, TextYAlignment = Enum.TextYAlignment.Bottom, Size = UDim2.new(1, 0, 1, -6) })
	return r
end
-- a switch.  The whole row is the button, so you can't miss it
local function switch(key: string, text: string)
	local r = row(key)
	local b = make("TextButton", r, { Name = "Press", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), AutoButtonColor = false })
	words(r, text, 17, {})
	local pill = make("Frame", r, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(52, 30) })
	round(pill)
	local knob = make("Frame", pill, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = WHITE })
	round(knob)
	local w = Options.wishes :: any
	table.insert(paint, function()
		w = Options.wishes
		local on = w[key]
		pill.BackgroundColor3 = on and WARM or Color3.fromRGB(70, 68, 62)
		knob.Position = UDim2.new(on and 1 or 0, on and -15 or 15, 0.5, 0)
	end)
	b.Activated:Connect(function()
		(Options.wishes :: any)[key] = not (Options.wishes :: any)[key]
		changed()
	end)
	return r
end
-- a slider.  shown: how its number is written
local function slide(key: string, text: string, shown: (number) -> string)
	local r = row(key)
	local s = (Wishes.slides :: any)[key]
	words(r, text, 17, { Size = UDim2.new(0.46, 0, 1, 0) })
	local value = words(r, "", 15, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 52, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 0.25 })
	local track = make("TextButton", r, { Name = "Track", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -62, 0.5, 0), Size = UDim2.new(0.54, -62, 1, 0) })
	local line = make("Frame", track, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Color3.fromRGB(70, 68, 62) })
	round(line)
	local full = make("Frame", line, { BackgroundColor3 = WARM })
	round(full)
	local knob = make("Frame", line, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(24, 24), BackgroundColor3 = WHITE })
	round(knob)
	table.insert(paint, function()
		local v = (Options.wishes :: any)[key]
		local u = (v - s[1]) / (s[2] - s[1])
		full.Size, knob.Position = UDim2.fromScale(u, 1), UDim2.fromScale(u, 0.5)
		value.Text = shown(v)
	end)
	local finger: InputObject? = nil
	local function to(x: number)
		local u = math.clamp((x - line.AbsolutePosition.X) / math.max(1, line.AbsoluteSize.X), 0, 1)
		local v = math.round((s[1] + u * (s[2] - s[1])) / s[3]) * s[3]
		if math.abs(v - (Options.wishes :: any)[key]) > 1e-6 then
			(Options.wishes :: any)[key] = v
			changed()
		end
	end
	track.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		finger = i
		scroll.ScrollingEnabled = false
		to(i.Position.X)
	end)
	UserInputService.InputChanged:Connect(function(i)
		if finger and (i == finger or finger.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then to(i.Position.X) end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i == finger or finger and finger.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseButton1 then
			finger = nil
			scroll.ScrollingEnabled = true
		end
	end)
	return r
end
local function plate(parent: Instance, name: string, wide: number, with: { [string]: any }): TextButton
	local b = make("TextButton", parent, { Name = name, BackgroundColor3 = Color3.fromRGB(48, 46, 41), AutoButtonColor = true, Font = BOLD, TextSize = 15, TextColor3 = WHITE, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(wide, 38) })
	for k, v in with do b[k] = v end
	round(b, 9)
	return b
end
-- a key: press the plate, and then the key you want
local function key(what: string, text: string): Frame
	local r = row("Key " .. what, 46)
	words(r, text, 17, {})
	local b = plate(r, "Pick", 122, {})
	table.insert(paint, function()
		local mine = picking == what
		b.Text = mine and "Press a key" or Wishes.allowed[Options.wishes.keys[what]]
		b.TextColor3 = mine and WARM or WHITE
	end)
	b.Activated:Connect(function()
		picking = picking ~= what and what or nil
		Keys.busy = picking ~= nil
		draw()
	end)
	return r
end
local function stop()
	if not picking then return end
	picking = nil
	draw()
	-- the same press must not do anything else
	task.spawn(function()
		task.wait()
		if not picking then Keys.busy = false end
	end)
end

function Options.show(on: boolean)
	if on == Options.open then return end
	Options.open = on
	panel.Visible = on
	button.Text = on and "Close" or "Settings"
	stop()
	if on then draw() elseif due then due = 0 end
	Options.changed()
end
-- away while he has you
function Options.play(on: boolean)
	gui.Enabled = on
	if not on then Options.show(false) end
end
-- the owner and the testers have one key more
function Options.testers()
	hasTest = true
	draw()
end
-- what the server has kept for you
function Options.take(w: any)
	if touched or w == nil then return end
	Options.wishes = Wishes.read(w)
	use(Options.wishes)
	draw()
end
-- once a frame: what you changed goes to the server when you have stopped changing it
function Options.step(now: number)
	if due and now > due then
		due = nil
		tell(Options.wishes)
	end
end

-- apply: this is how it is now.  send: and this is for the next time
function Options.load(apply: (any) -> (), send: (any) -> ())
	use, tell = apply, send
	gui = Instance.new("ScreenGui")
	gui.Name = "Options"
	gui.ResetOnSpawn, gui.IgnoreGuiInset = false, true
	gui.DisplayOrder = 7
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	button = make("TextButton", gui, { Name = "Settings", BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, AutoButtonColor = false, Font = BOLD, TextSize = 15, TextColor3 = WHITE, TextTransparency = 0.1, Text = "Settings",
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -164, 0, 10), Size = UDim2.fromOffset(88, 40) })
	round(button, 10)
	button.Activated:Connect(function() Options.show(not Options.open) end)

	panel = make("Frame", gui, { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 22), Size = UDim2.new(1, -40, 1, -76), BackgroundColor3 = DARK, BackgroundTransparency = 0.06, Active = true, Visible = false })
	make("UISizeConstraint", panel, { MaxSize = Vector2.new(500, 660) })
	round(panel, 14)
	make("UIStroke", panel, { Color = WARM, Transparency = 0.8, Thickness = 1 })
	words(panel, "Settings", 21, { Font = BOLD, Position = UDim2.fromOffset(22, 12), Size = UDim2.new(1, -120, 0, 36) })
	-- (Modal: as long as it is there you have your pointer back)
	local shut = plate(panel, "Close", 76, { Text = "Done", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), BackgroundColor3 = WARM, TextColor3 = DARK, Modal = true })
	shut.Activated:Connect(function() Options.show(false) end)
	scroll = make("ScrollingFrame", panel, { Name = "List", BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 56), Size = UDim2.new(1, -36, 1, -68), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = WARM, ScrollingDirection = Enum.ScrollingDirection.Y })
	make("UIListLayout", scroll, { SortOrder = Enum.SortOrder.LayoutOrder })

	local percent = function(v: number): string return math.round(v * 100) .. "%" end
	heading("Picture")
	switch("vhs", "VHS filter")
	slide("sway", "Camera shake", percent)
	heading("Volume")
	slide("loud", "Everything", percent)
	slide("buzz", "Camcorder buzz", percent)
	slide("him", "Monsters", percent)
	slide("steps", "Footsteps", percent)
	heading("Controls")
	slide("turn", "Look speed", percent)
	local touchy = slide("size", "Button size", percent)
	local board = { switch("hold", "Hold the key to run"), switch("kneel", "Hold the key to crouch"), heading("Keys") }
	local test: Frame
	for _, k in Wishes.keys do
		local r = key(k[1], k[2])
		table.insert(board, r)
		if k[1] == "test" then test = r end
	end
	local again = row("Again", 60)
	local b = plate(again, "Reset", 210, { Text = "Put everything back", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55) })
	b.Activated:Connect(function()
		Options.wishes = Wishes.fresh()
		stop()
		changed()
	end)
	table.insert(paint, function()
		local keys = UserInputService.KeyboardEnabled
		for _, r in board do r.Visible = keys and (r ~= test or hasTest) end
		touchy.Visible = UserInputService.TouchEnabled
	end)
	UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(draw)

	UserInputService.InputBegan:Connect(function(i, used)
		local what = picking
		if what then
			if i.UserInputType == Enum.UserInputType.Keyboard then
				if Wishes.allowed[i.KeyCode.Name] then
					Options.wishes.keys = Wishes.bind(Options.wishes.keys, what, i.KeyCode.Name)
					stop()
					changed()
				elseif i.KeyCode == Enum.KeyCode.Escape then
					stop()
				end
			end
			return
		end
		if not used and gui.Enabled and Keys.is(i, "options") then Options.show(not Options.open) end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	use(Options.wishes)
	draw()
end
return Options
