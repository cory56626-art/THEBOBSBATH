--!strict
-- The settings, a page of the menu (Deck): switches, sliders and your keys.  What you pick is kept for the next time you come (server Kept).
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Wishes = require(Shared:WaitForChild("Wishes"))
local Films = require(Shared:WaitForChild("Films"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Look = require(script.Parent:WaitForChild("Look"))
local Deck = require(script.Parent:WaitForChild("Deck"))
local Options = { wishes = Wishes.fresh() }
local make, px, words = Look.make, Look.px, Look.text
local ROW, BLOCKS = 46, 20

local scroll: ScrollingFrame
local tell: (any) -> (), use: (any) -> () = function() end, function() end
local touched = false -- you have changed something yourself: then what comes from the server is too late
local paint: { () -> () } = {} -- every row, drawn as things are now
local picking: string? = nil -- the one you are picking a key for
local due: number? = nil
local hasTest = false
local finger: InputObject? = nil -- on a slider, and what to do with where it is
local moves: (number) -> () = function() end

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
	local r = make("Frame", scroll, { Name = name, BackgroundTransparency = 1, Size = UDim2.new(1, -px(12), 0, px(high or ROW)), LayoutOrder = order })
	if not high then make("Frame", r, { Name = "Under", BackgroundColor3 = Look.INK, BackgroundTransparency = 0.9, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1) }) end
	return r
end
local function heading(text: string): Frame
	local r = row("Head", order == 0 and 30 or 46)
	words(r, text, px(20), { TextColor3 = Look.WARM, TextYAlignment = Enum.TextYAlignment.Bottom, Size = UDim2.new(1, 0, 1, -px(5)) })
	return r
end
-- a switch: On and Off next to each other, and a bar on the one that is true.  The whole row is the button, so you can't miss it
local function switch(key: string, text: string): Frame
	local r = row(key)
	words(r, text, px(22))
	local two: { [boolean]: TextLabel } = {}
	for i, name in { "On", "Off" } do
		two[i == 1] = words(r, name, px(20), { Name = name, BackgroundTransparency = 0, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, i == 1 and -px(54) or 0, 0.5, 0), Size = UDim2.fromOffset(px(52), px(32)) })
	end
	local b = make("TextButton", r, { Name = "Press", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), AutoButtonColor = false, ZIndex = 3 })
	table.insert(paint, function()
		local now = (Options.wishes :: any)[key]
		for is, t in two do t.BackgroundColor3, t.TextColor3, t.TextTransparency = is == now and Look.WARM or Look.DIM, is == now and Look.DARK or Look.INK, is == now and 0 or 0.4 end
	end)
	b.Activated:Connect(function()
		(Options.wishes :: any)[key] = not (Options.wishes :: any)[key]
		changed()
	end)
	return r
end
-- a slider.  shown: how its number is written
local function slide(key: string, text: string, shown: (number) -> string): Frame
	local r = row(key)
	local s = (Wishes.slides :: any)[key]
	words(r, text, px(22), { Size = UDim2.fromScale(0.44, 1), TextTruncate = Enum.TextTruncate.AtEnd })
	local value = words(r, "", px(20), { Name = "Value", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, px(56), 1, 0), TextXAlignment = Enum.TextXAlignment.Right })
	local track = make("TextButton", r, { Name = "Track", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -px(64), 0.5, 0), Size = UDim2.new(0.56, -px(64), 1, 0) })
	local bar, fill = Look.bar(track, BLOCKS, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, px(18)) })
	table.insert(paint, function()
		local v = (Options.wishes :: any)[key]
		fill((v - s[1]) / (s[2] - s[1]), Look.WARM)
		value.Text = shown(v)
	end)
	local function to(x: number)
		local u = math.clamp((x - bar.AbsolutePosition.X) / math.max(1, bar.AbsoluteSize.X), 0, 1)
		local v = math.round((s[1] + u * (s[2] - s[1])) / s[3]) * s[3]
		if math.abs(v - (Options.wishes :: any)[key]) > 1e-6 then
			(Options.wishes :: any)[key] = v
			changed()
		end
	end
	track.InputBegan:Connect(function(i: InputObject)
		if i.UserInputType ~= Enum.UserInputType.Touch and i.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		finger, moves, Look.busy = i, to, true
		scroll.ScrollingEnabled = false
		to(i.Position.X)
	end)
	return r
end
-- a key: press the plate, and then the key you want
local function key(what: string, text: string): Frame
	local r = row("Key " .. what)
	words(r, text, px(22))
	local b = Look.plate(r, "Pick", "", px(20), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(px(132), px(34)) })
	table.insert(paint, function()
		local mine = picking == what
		b.Text = mine and "Press a key" or Wishes.allowed[Options.wishes.keys[what]]
		Look.pick(b, mine)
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

local function build(page: ScrollingFrame)
	scroll, order = page, 0
	table.clear(paint)
	make("UIListLayout", page, { SortOrder = Enum.SortOrder.LayoutOrder })
	local percent = function(v: number): string return math.round(v * 100) .. "%" end
	heading("Picture")
	switch("vhs", "VHS filter")
	slide("sway", "Camera shake", percent)
	heading("On your screen")
	slide("ui", "UI size", percent)
	slide("see", "UI brightness", percent)
	local touchy = slide("size", "Button size", percent)
	heading("Volume")
	slide("loud", "Everything", percent)
	slide("buzz", "Camcorder buzz", percent)
	slide("him", "Monsters", percent)
	slide("steps", "Footsteps", percent)
	heading("Controls")
	slide("turn", "Look speed", percent)
	local board = { switch("hold", "Hold the key to run"), switch("kneel", "Hold the key to crouch"), heading("Keys") }
	local test: Frame, tapes: Frame
	for _, k in Wishes.keys do
		local r = key(k[1], k[2])
		table.insert(board, r)
		if k[1] == "test" then test = r end
		if k[1] == "tapes" then tapes = r end
	end
	local again = row("Again", 66)
	local b = Look.plate(again, "Reset", "Put everything back", px(20), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.55), Size = UDim2.fromOffset(px(216), px(38)) })
	b.Activated:Connect(function()
		Options.wishes = Wishes.fresh()
		stop()
		changed()
	end)
	table.insert(paint, function()
		local keys = UserInputService.KeyboardEnabled
		for _, r in board do r.Visible = keys and (r ~= test or hasTest) and (r ~= tapes or Films.ready) end
		touchy.Visible = UserInputService.TouchEnabled
	end)
	draw()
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
	Deck.add("settings", "Settings", 3, build)
	table.insert(Deck.shut, function()
		stop()
		finger, Look.busy = nil, false
		if due then due = 0 end
	end)
	UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(draw)
	UserInputService.InputChanged:Connect(function(i)
		if finger and (i == finger or finger.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement) then moves(i.Position.X) end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i == finger or finger and finger.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseButton1 then
			finger, Look.busy = nil, false
			scroll.ScrollingEnabled = true
		end
	end)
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
		if not used and Deck.can() and Keys.is(i, "options") then Deck.turn("settings") end
	end)
	use(Options.wishes)
end
return Options
