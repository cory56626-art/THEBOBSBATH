--!strict
-- Everything flat on your screen: the little tape clock, the run button, black, and NO SIGNAL.
local Players = game:GetService("Players")
local Screen = {}
local gui: ScreenGui, black: Frame, blue: Frame, clock: TextLabel, tape: TextLabel, wait_: TextLabel, dot: Frame
Screen.button = nil :: TextButton?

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
	if touch then
		local b = Instance.new("TextButton")
		b.Name = "Run"
		b.AnchorPoint = Vector2.new(1, 1)
		b.Position = UDim2.new(1, -34, 1, -34)
		b.Size = UDim2.fromOffset(92, 92)
		b.BackgroundColor3 = Color3.new(0, 0, 0)
		b.BackgroundTransparency = 0.62
		b.Font = Enum.Font.GothamMedium
		b.TextSize = 19
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextTransparency = 0.1
		b.Text = "Run"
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
		b.Parent = gui
		Screen.button = b
	end
	black = cover("Black", Color3.new(0, 0, 0), 20)
	blue = cover("Blue", Color3.fromRGB(12, 22, 190), 30)
	local n = text(blue, 46, UDim2.fromScale(0.5, 0.5), "NO SIGNAL")
	n.AnchorPoint = Vector2.new(0.5, 0.5)
	n.Size = UDim2.fromOffset(500, 60)
	n.TextXAlignment = Enum.TextXAlignment.Center
	n.ZIndex = 31
	wait_ = text(black, 17, UDim2.new(0.5, 0, 0.5, 0), "Loading")
	wait_.AnchorPoint = Vector2.new(0.5, 0.5)
	wait_.TextXAlignment = Enum.TextXAlignment.Center
	wait_.TextTransparency = 0.4
	wait_.ZIndex = 21
	black.Visible = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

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
function Screen.blue(on: boolean) blue.Visible = on end
function Screen.play(on: boolean)
	dot.Visible, clock.Visible, tape.Visible = on, on, on
	if Screen.button then Screen.button.Visible = on end
end
function Screen.tape(n: number) tape.Text = "Tape " .. n end
function Screen.running(on: boolean)
	local b = Screen.button
	if b then
		b.BackgroundColor3 = on and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
		b.TextColor3 = on and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		b.BackgroundTransparency = on and 0.35 or 0.62
	end
end
local shown = -1
function Screen.clock(seconds: number)
	local s = math.floor(seconds)
	if s ~= shown then
		shown = s
		clock.Text = string.format("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
		dot.BackgroundTransparency = s % 2 == 0 and 0 or 0.75
	end
end
return Screen
