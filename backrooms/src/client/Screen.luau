--!strict
-- Everything flat on your screen: the little tape clock, the run button, black, and NO SIGNAL.
local Players = game:GetService("Players")
local Screen = {}
local gui: ScreenGui, black: Frame, blue: Frame, clock: TextLabel, tape: TextLabel, wait_: TextLabel, dot: Frame, lasted: TextLabel
Screen.button = nil :: TextButton?
Screen.light = nil :: TextButton? -- your flashlight
Screen.low = nil :: TextButton? -- on your knees
Screen.zoom = nil :: TextButton? -- the lens
Screen.leans = {} :: { [number]: TextButton } -- round the corner: -1 to the left, 1 to the right
local banner: Frame? = nil -- somebody you know has come in (Screen.joined)
local pad: Frame, big: UIScale -- all your buttons, and how big they are
local wind: Frame, left: Frame -- your breath, a thin line at the bottom

local function text(parent: Instance, size: number, at: UDim2, words: string): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.RobotoMono
	t.TextSize = size
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Position = at
	t.Size = UDim2.fromOffset(260, size + 6)
	t.Text = words
	t.Parent = parent
	return t
end
local function cover(name: string, color: Color3, layer: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.ZIndex = layer
	f.Visible = false
	f.Parent = gui
	return f
end

local function round_(name: string, words: string, size: number, at: UDim2, letters: number): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = at
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BackgroundTransparency = 0.62
	b.Font = Enum.Font.GothamMedium
	b.TextSize = letters
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextTransparency = 0.1
	b.Text = words
	b.AutoButtonColor = false
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = b
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.new(1, 1, 1)
	s.Transparency = 0.55
	s.Thickness = 2
	s.Parent = b
	b.Parent = pad
	return b
end

function Screen.load(touch: boolean)
	gui = Instance.new("ScreenGui")
	gui.Name = "Tape"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(9, 9)
	dot.Position = UDim2.new(1, -150, 0, 22)
	dot.BackgroundColor3 = Color3.fromRGB(220, 40, 30)
	dot.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = dot
	dot.Parent = gui
	clock = text(gui, 17, UDim2.new(1, -134, 0, 14), "0:00:00")
	clock.TextTransparency = 0.15
	tape = text(gui, 15, UDim2.new(1, -134, 0, 35), "Tape 1")
	tape.TextTransparency = 0.45
	-- they all hang on the lower right corner, so that is where they grow from
	pad = Instance.new("Frame")
	pad.Name = "Pad"
	pad.BackgroundTransparency = 1
	pad.AnchorPoint, pad.Position, pad.Size = Vector2.new(1, 1), UDim2.fromScale(1, 1), UDim2.fromOffset(300, 300)
	big = Instance.new("UIScale")
	big.Parent = pad
	pad.Parent = gui
	if touch then
		Screen.button = round_("Run", "Run", 92, UDim2.new(1, -34, 1, -34), 19)
		Screen.light = round_("Light", "Light", 72, UDim2.new(1, -44, 1, -146), 16)
		Screen.low = round_("Crouch", "Crouch", 72, UDim2.new(1, -142, 1, -38), 15)
		Screen.zoom = round_("Zoom", "Zoom", 62, UDim2.new(1, -49, 1, -230), 15)
		Screen.leans[1] = round_("LeanRight", "Lean\nright", 62, UDim2.new(1, -130, 1, -126), 14)
		Screen.leans[-1] = round_("LeanLeft", "Lean\nleft", 62, UDim2.new(1, -202, 1, -126), 14)
	end
	wind = Instance.new("Frame")
	wind.Name = "Breath"
	wind.AnchorPoint = Vector2.new(0.5, 1)
	wind.Position = UDim2.new(0.5, 0, 1, -30)
	wind.Size = UDim2.fromOffset(220, 4)
	wind.BackgroundColor3, wind.BackgroundTransparency, wind.BorderSizePixel = Color3.new(0, 0, 0), 1, 0
	left = Instance.new("Frame")
	left.AnchorPoint, left.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
	left.Size = UDim2.fromScale(1, 1)
	left.BackgroundColor3, left.BackgroundTransparency, left.BorderSizePixel = Color3.new(1, 1, 1), 1, 0
	left.Parent = wind
	wind.Parent = gui
	black = cover("Black", Color3.new(0, 0, 0), 20)
	blue = cover("Blue", Color3.fromRGB(12, 22, 190), 30)
	local n = text(blue, 46, UDim2.fromScale(0.5, 0.5), "NO SIGNAL")
	n.AnchorPoint = Vector2.new(0.5, 0.5)
	n.Size = UDim2.fromOffset(500, 60)
	n.TextXAlignment = Enum.TextXAlignment.Center
	n.ZIndex = 31
	lasted = text(blue, 19, UDim2.new(0.5, 0, 0.5, 62), "")
	lasted.AnchorPoint = Vector2.new(0.5, 0.5)
	lasted.Size = UDim2.fromOffset(500, 60)
	lasted.TextXAlignment = Enum.TextXAlignment.Center
	lasted.TextTransparency = 0.25
	lasted.ZIndex = 31
	wait_ = text(black, 17, UDim2.new(0.5, 0, 0.5, 0), "Loading")
	wait_.AnchorPoint = Vector2.new(0.5, 0.5)
	wait_.TextXAlignment = Enum.TextXAlignment.Center
	wait_.TextTransparency = 0.4
	wait_.ZIndex = 21
	black.Visible = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function Screen.size(k: number) big.Scale = k end
-- out of the way while there is a list open: on a small phone they lay right on top of it, and got the finger that was meant for something in it
function Screen.aside(on: boolean) pad.Visible = not on end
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
function Screen.play(on: boolean)
	dot.Visible, clock.Visible, tape.Visible = on, on, on
	if Screen.button then Screen.button.Visible = on end
	for _, b in { Screen.light, Screen.low, Screen.zoom, Screen.leans[-1], Screen.leans[1] } do (b :: TextButton).Visible = on end
	wind.Visible = on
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
local function lit(b: TextButton?, on: boolean)
	if b then
		b.BackgroundColor3 = on and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
		b.TextColor3 = on and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		b.BackgroundTransparency = on and 0.35 or 0.62
	end
end
function Screen.running(on: boolean) lit(Screen.button, on) end
function Screen.lighting(on: boolean) lit(Screen.light, on) end
function Screen.kneeling(on: boolean) lit(Screen.low, on) end
function Screen.zooming(on: boolean) lit(Screen.zoom, on) end
function Screen.leaning(side: number) for s, b in Screen.leans do lit(b, s == side) end end
-- how much breath you have left, 0 to 1.  The line is only there while some of it is gone
local shows = 0
function Screen.breath(dt: number, much: number, dry: boolean)
	shows = math.clamp(shows + (much < 0.995 and dt * 5 or -dt * 1.5), 0, 1)
	wind.BackgroundTransparency, left.BackgroundTransparency = 1 - 0.45 * shows, 1 - 0.8 * shows
	left.Size = UDim2.fromScale(much, 1)
	left.BackgroundColor3 = dry and Color3.fromRGB(205, 70, 55) or Color3.new(1, 1, 1)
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
function Screen.clock(seconds: number)
	local s = math.floor(seconds)
	if s ~= shown then
		shown = s
		clock.Text = long(s)
		dot.BackgroundTransparency = s % 2 == 0 and 0 or 0.75
	end
end
return Screen
