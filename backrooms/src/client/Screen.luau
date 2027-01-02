--!strict
-- What the camcorder writes over the picture: the clock, the buttons for your thumb, your breath, how far the lens is in; and black, and NO SIGNAL.  How it all looks is in Look.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Look = require(script.Parent:WaitForChild("Look"))
local Screen = {}
local make = Look.make
local gui: ScreenGui, black: Frame, blue: Frame, clock: TextLabel, tape: TextLabel, wait_: TextLabel, dot: Frame, lasted: TextLabel
-- your buttons, as Legs, Torch, Zoom and Lean want them
Screen.button = nil :: GuiButton?
Screen.light = nil :: GuiButton? -- your flashlight
Screen.low = nil :: GuiButton? -- on your knees
Screen.zoom = nil :: GuiButton? -- the lens
Screen.lean = nil :: GuiButton? -- round the corner
local rounds: { [string]: Look.Round } = {}
local banner: Frame? = nil -- somebody you know has come in (Screen.joined)
local pad: Frame, foot: Frame, big: UIScale -- all your buttons, and how big they are
local wind: Frame, air: (number, Color3?) -> () -- your breath, a line of little blocks at the bottom
local lens: Frame, far: (number, Color3?) -> (), times: TextLabel -- how far the lens is in

local function cover(name: string, color: Color3, layer: number): Frame
	return make("Frame", gui, { Name = name, Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, ZIndex = layer, Visible = false })
end
-- one word in the middle of it
local function middle(of: Frame, words: string, big_: number, down: number, layer: number): TextLabel
	local hold = make("Frame", of, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 200), ZIndex = layer })
	Look.grow(hold)
	return Look.text(hold, words, big_, { TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, down), ZIndex = layer })
end

-- how big your buttons are.  They grow less than the rest (your thumb is as big on an iPad as on a phone), and the top one always stays on the screen
local much = 1
function Screen.size(k: number)
	much = k
	local _, high = Look.screen()
	big.Scale = math.min(math.min(Look.base, 1) * Look.ui * k, (high * Look.k - 64) / 275)
end
function Screen.load(touch: boolean)
	gui = Look.gui("Tape", 5)
	local corner = make("Frame", gui, { Name = "Corner", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(240, 70) })
	Look.grow(corner)
	dot = make("Frame", corner, { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -108, 0, 22), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Look.RED })
	clock = Look.over(corner, "0:00:00", 24, { Name = "Clock", Position = UDim2.new(1, -94, 0, 8), Size = UDim2.fromOffset(94, 28) })
	tape = Look.over(corner, "Tape 1", 20, { Name = "Number", Position = UDim2.new(1, -94, 0, 34), Size = UDim2.fromOffset(94, 24) })
	Look.see(tape, "TextTransparency", 0.7)
	-- they all hang on the lower right corner, so that is where they grow from.  Everything lies round the one you need most
	pad = make("Frame", gui, { Name = "Pad", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), Size = UDim2.fromOffset(300, 330) })
	big = Instance.new("UIScale")
	big.Parent = pad
	Screen.size(1)
	table.insert(Look.changed, function() Screen.size(much) end)
	if touch then
		local function at(name: string, words: string, size: number, sign: number, x: number, y: number): GuiButton
			local r = Look.round(pad, name, size, sign, words, size > 80 and 19 or 16)
			r.press.Position = UDim2.new(1, -x, 1, -y)
			rounds[name] = r
			return r.press
		end
		Screen.button = at("Run", "Run", 88, Assets.sign_run, 70, 70)
		Screen.low = at("Crouch", "Crouch", 68, Assets.sign_crouch, 162, 58)
		Screen.lean = at("Lean", "Lean", 68, Assets.sign_lean, 146, 138)
		Screen.light = at("Light", "Light", 68, Assets.sign_light, 70, 160)
		Screen.zoom = at("Zoom", "Zoom", 68, Assets.sign_zoom, 70, 238)
	end
	foot = make("Frame", gui, { Name = "Foot", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(200, 80) })
	Look.grow(foot)
	wind, air = Look.bar(foot, 16, { Name = "Breath", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(128, 6), Visible = false }, true)
	lens = make("Frame", foot, { Name = "Lens", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -34), Size = UDim2.fromOffset(200, 26), Visible = false })
	local line
	line, far = Look.bar(lens, 12, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 24, 0.5, 0), Size = UDim2.fromOffset(104, 6) }, true)
	line.Name = "Line"
	Look.over(lens, "W", 20, { Position = UDim2.fromOffset(4, 0) })
	Look.over(lens, "T", 20, { Position = UDim2.fromOffset(130, 0) })
	times = Look.over(lens, "", 20, { Name = "Times", Position = UDim2.fromOffset(152, 0) })
	black = cover("Black", Color3.new(0, 0, 0), 20)
	blue = cover("Blue", Color3.fromRGB(12, 22, 190), 30)
	middle(blue, "NO SIGNAL", 78, 0, 31)
	lasted = middle(blue, "", 26, 76, 31)
	wait_ = middle(black, "Loading", 26, 0, 21)
	wait_.TextTransparency = 0.3
	black.Visible = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- out of the way while there is a list open: on a small phone they lay right on top of it, and got the finger that was meant for something in it
function Screen.aside(on: boolean) pad.Visible, foot.Visible = not on, not on end
function Screen.black(on: boolean, words: string?)
	black.BackgroundTransparency = 0
	black.Visible = on
	wait_.Text = words or ""
end
function Screen.dim(a: number) -- 0 clear, 1 black
	wait_.Text = ""
	black.Visible = a > 0.002
	black.BackgroundTransparency = 1 - a
end
function Screen.blue(on: boolean)
	blue.Visible = on
	if not on then lasted.Text = "" end
end
local playing = false
local words_ = 0 -- how far the words on the buttons are gone
function Screen.play(on: boolean)
	playing = on
	dot.Visible, clock.Visible, tape.Visible = on, on, on
	for _, r in rounds do r.press.Visible = on end
	if not on then wind.Visible, lens.Visible = false, false end
end
local told = 0
-- what Roblox shows when a friend of yours comes in: a dark banner that drops in at the top, with their face in a green ring.  The same size, colours and place, measured
-- on the pictures in Roblox's own announcement.  name: what they are called.  id: whose face
function Screen.joined(name: string, id: number)
	told += 1
	local mine = told
	if banner then banner:Destroy() end
	local image = ""
	pcall(function() image = Players:GetUserThumbnailAsync(math.max(1, id), Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100) end)
	if told ~= mine then return end
	local wide = math.min(400, gui.AbsoluteSize.X - 72)
	local m = Instance.new("Frame")
	m.Name = "Joined"
	m.AnchorPoint, m.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, -90)
	m.Size = UDim2.fromOffset(wide, 64)
	m.BackgroundColor3, m.BorderSizePixel, m.ZIndex = Color3.fromRGB(57, 59, 61), 0, 60
	local function corner(of: Instance, r: UDim)
		local c = Instance.new("UICorner")
		c.CornerRadius = r
		c.Parent = of
	end
	corner(m, UDim.new(0, 8))
	local face = Instance.new("ImageLabel")
	face.AnchorPoint, face.Position, face.Size = Vector2.new(0, 0.5), UDim2.new(0, 14, 0.5, 0), UDim2.fromOffset(34, 34)
	face.BackgroundColor3, face.BorderSizePixel, face.ZIndex = Color3.fromRGB(78, 81, 84), 0, 61
	face.Image = image
	corner(face, UDim.new(0.5, 0))
	local ring = Instance.new("UIStroke")
	ring.Color, ring.Thickness = Color3.fromRGB(0, 176, 111), 2
	ring.Parent = face
	face.Parent = m
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency, t.ZIndex = 1, 61
	t.Position, t.Size = UDim2.fromOffset(62, 0), UDim2.new(1, -74, 1, 0)
	t.Font, t.TextSize, t.TextColor3 = Enum.Font.BuilderSansMedium, 20, Color3.new(1, 1, 1)
	t.TextXAlignment, t.TextYAlignment, t.TextWrapped = Enum.TextXAlignment.Left, Enum.TextYAlignment.Center, true
	t.Text = name .. " has joined the experience"
	t.Parent = m
	m.Parent = gui
	banner = m
	-- a long name takes two lines
	if t.TextBounds.X > wide - 74 or t.TextBounds.Y > 24 then m.Size = UDim2.fromOffset(wide, 78) end
	task.spawn(function()
		-- in: a little too far and back.  Out: the way it came
		for _, leg in { { 0.38, -90, 12, 1.1 }, { 0.3, 12, -90, 0 } } do
			local t0 = os.clock()
			while banner == m do
				local u = math.clamp((os.clock() - t0) / leg[1], 0, 1)
				local v = u - 1
				local k = leg[4] > 0 and 1 + (leg[4] + 1) * v ^ 3 + leg[4] * v ^ 2 or u * u
				m.Position = UDim2.new(0.5, 0, 0, leg[2] + (leg[3] - leg[2]) * k)
				if u >= 1 then break end
				task.wait()
			end
			if leg[3] > 0 then task.wait(5) end
		end
		if banner == m then banner = nil end
		m:Destroy()
	end)
end
function Screen.tape(n: number) tape.Text = "Tape " .. n end
function Screen.running(on: boolean) Look.lit(rounds.Run, on) end
function Screen.lighting(on: boolean) Look.lit(rounds.Light, on) end
function Screen.kneeling(on: boolean) Look.lit(rounds.Crouch, on) end
function Screen.zooming(on: boolean) Look.lit(rounds.Zoom, on) end
function Screen.leaning(on: boolean) Look.lit(rounds.Lean, on) end
-- how much breath you have left, 0 to 1.  The line is only there while some of it is gone
local shows, had = 0, -1
function Screen.breath(dt: number, much: number, dry: boolean)
	shows = math.clamp(shows + (much < 0.995 and dt * 5 or -dt * 1.5), 0, 1)
	local on = playing and shows > 0.05
	if wind.Visible ~= on then wind.Visible = on end
	local now = math.round(much * 16) * (dry and -1 or 1) -- (only when a block goes on or off)
	if on and now ~= had then
		had = now
		air(much, dry and Look.RED or Look.INK)
	end
end
-- how far the lens is in, 0 to 1, and how many times bigger everything is.  Only there while it is in
local zoomed = -1
function Screen.lens(now: number, much: number)
	local on = playing and now > 0.01
	if lens.Visible ~= on then lens.Visible = on end
	local t = math.round(much * 10)
	if on and t ~= zoomed then
		zoomed = t
		far(now)
		times.Text = string.format("%.1fx", t / 10)
	end
end
local function long(seconds: number): string
	local s = math.floor(seconds)
	return string.format("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
end
-- under NO SIGNAL: how long this one was, and your longest
function Screen.last(n: number, seconds: number, best: number)
	lasted.Text = "Tape " .. n .. ": " .. long(seconds) .. (if math.floor(seconds) >= math.floor(best) then "\nYour longest yet" else "\nYour longest: " .. long(best))
end
local shown = -1
local WORDS = 25 -- seconds
function Screen.clock(seconds: number)
	local s = math.floor(seconds)
	if s ~= shown then
		shown = s
		clock.Text = long(s)
		Look.see(dot, "BackgroundTransparency", s % 2 == 0 and 1 or 0.25)
	end
	-- the words on your buttons are only there until you have had the time to read them
	if words_ < 1 and seconds > WORDS then
		words_ = math.min(1, (seconds - WORDS) / 1.5)
		for _, r in rounds do Look.bare(r, words_) end
	end
end
return Screen
