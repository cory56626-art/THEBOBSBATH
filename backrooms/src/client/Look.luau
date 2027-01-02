--!strict
-- How everything flat on your screen looks: all of it is the camcorder's own display.  One kind of letters, made of dots, in off-white; a yellow bar under whatever is picked; square,
-- nothing round but the buttons for your thumb, and those are made of dots too.
-- And how big it is: every size is meant for a screen of 900 by 580, and grows and shrinks with yours (Look.k).
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Look = { k = 1, base = 1, ui = 1, clear = 1, busy = false, changed = {} :: { () -> () } } -- changed: your screen is another size now.  base: what your screen makes of it, and ui: what you want on top of that (Options).  busy: a finger is on a slider, don't draw anything new under it
Look.INK, Look.WARM, Look.DARK, Look.RED = Color3.fromRGB(236, 238, 226), Color3.fromRGB(255, 222, 107), Color3.fromRGB(13, 13, 11), Color3.fromRGB(226, 48, 36)
Look.DIM = Color3.fromRGB(52, 51, 46) -- a plate nothing has picked
local id = 115505072169205 -- DotGothic16, one of Roblox's own fonts
Look.font = Font.new("rbxassetid://" .. id)
Look.need = { "rbxassetid://" .. id } :: { any } -- to be there before you see any of it: the letters, and every sign that is made while the game starts
local LEAST, MOST = 0.8, 1.15
local TALL = 1.16 -- these letters are small for their line

-- so many dots of yours are n of ours
function Look.px(n: number): number return math.round(n * Look.k) end
-- as wide and high as your screen is, in ours
function Look.screen(): (number, number)
	local c = workspace.CurrentCamera
	local v = c and c.ViewportSize or Vector2.new(1180, 820)
	return v.X / Look.k, v.Y / Look.k
end
local function measure()
	local c = workspace.CurrentCamera
	local v = c and c.ViewportSize or Vector2.new(1180, 820)
	Look.base = math.clamp(math.min(v.X / 900, v.Y / 580), LEAST, MOST)
	-- (never so big that the menu has no room for its own words)
	Look.k = math.min(Look.base * Look.ui, math.max(LEAST, math.min(v.X / 560, v.Y / 380)))
end
local scales: { [UIScale]: number } = {}
-- this grows with the screen, with everything in it.  more: and so much more
function Look.grow(of: GuiObject, more: number?): UIScale
	local s = Instance.new("UIScale")
	s.Scale = Look.k * (more or 1)
	s.Parent = of
	scales[s] = more or 1
	return s
end
local turn = 0
local function again()
	-- (a window that is being pulled bigger says so sixty times a second)
	turn += 1
	local mine = turn
	task.delay(0.2, function()
		while Look.busy do task.wait(0.1) end
		if turn ~= mine then return end
		measure()
		for s, more in scales do s.Scale = Look.k * more end
		for _, f in Look.changed do f() end
	end)
end
-- as big as you want it
function Look.resize(ui: number)
	if math.abs(ui - Look.ui) < 1e-6 then return end
	Look.ui = ui
	again()
end

-- HOW MUCH YOU SEE OF IT.  What lies right on the picture is never more than it has to be: this much of it is there, and the rest is what is behind it
local seen: { [Instance]: { [string]: number } } = {}
function Look.see(i: Instance, what: string, much: number)
	local one = seen[i]
	if not one then
		one = {}
		seen[i] = one
		i.Destroying:Connect(function() seen[i] = nil end)
	end
	one[what] = much;
	(i :: any)[what] = 1 - much * Look.clear
end
function Look.fade(clear: number)
	if math.abs(clear - Look.clear) < 1e-6 then return end
	Look.clear = clear
	for i, one in seen do for what, much in one do (i :: any)[what] = 1 - much * clear end end
end

function Look.load()
	measure()
	local c = workspace.CurrentCamera
	if c then c:GetPropertyChangedSignal("ViewportSize"):Connect(again) end
end

function Look.make(class: string, parent: Instance?, with: { [string]: any }): any
	local i = Instance.new(class :: any) :: any
	-- what lies in something lies on top of it, always.  (Made by a script, Roblox goes by ZIndex alone: the dark behind the menu was over the menu, and took every tap)
	if i:IsA("LayerCollector") then i.ZIndexBehavior = Enum.ZIndexBehavior.Sibling end
	if i:IsA("GuiObject") then i.BorderSizePixel = 0 end
	for k, v in with do i[k] = v end
	i.Parent = parent
	return i
end
local make = Look.make
function Look.gui(name: string, layer: number): ScreenGui
	return make("ScreenGui", nil, { Name = name, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = layer, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets })
end
-- letters.  big: how high a line of them is
function Look.text(parent: Instance, words: string, big: number, with: { [string]: any }?): TextLabel
	local t = make("TextLabel", parent, { BackgroundTransparency = 1, FontFace = Look.font, TextSize = math.round(big * TALL), TextColor3 = Look.INK, TextXAlignment = Enum.TextXAlignment.Left, Text = words, Size = UDim2.fromScale(1, 1) })
	if with then for k, v in with do (t :: any)[k] = v end end
	return t
end
-- letters that lie right on the picture, with nothing behind them
function Look.over(parent: Instance, words: string, big: number, with: { [string]: any }?): TextLabel
	local t = Look.text(parent, words, big, with)
	t.TextStrokeColor3 = Color3.new(0, 0, 0)
	Look.see(t, "TextTransparency", 0.95)
	Look.see(t, "TextStrokeTransparency", 0.4)
	return t
end
-- a plate to press
function Look.plate(parent: Instance, name: string, words: string, big: number, with: { [string]: any }?): TextButton
	local b = make("TextButton", parent, { Name = name, BackgroundColor3 = Look.DIM, AutoButtonColor = true, FontFace = Look.font, TextSize = math.round(big * TALL), TextColor3 = Look.INK, Text = words })
	if with then for k, v in with do (b :: any)[k] = v end end
	return b
end
function Look.pick(b: TextButton, on: boolean) b.BackgroundColor3, b.TextColor3 = on and Look.WARM or Look.DIM, on and Look.DARK or Look.INK end
function Look.picture(parent: Instance, id: number, with: { [string]: any }): ImageLabel
	local i = make("ImageLabel", parent, { BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Image = "rbxassetid://" .. id })
	for k, v in with do i[k] = v end
	if #Look.need < 40 then table.insert(Look.need, i) end
	return i
end
-- a line of little blocks, like the ones a video recorder shows when you turn the volume up.  Says what fills it: 0 to 1.  over: it lies right on the picture
function Look.bar(parent: Instance, blocks: number, with: { [string]: any }, over: boolean?): (Frame, (number, Color3?) -> ())
	local f = make("Frame", parent, { Name = "Bar", BackgroundTransparency = 1 })
	for k, v in with do (f :: any)[k] = v end
	local all: { Frame } = {}
	for i = 1, blocks do all[i] = make("Frame", f, { Name = "Block", BackgroundColor3 = Look.INK, Position = UDim2.fromScale((i - 1) / blocks, 0), Size = UDim2.fromScale(0.72 / blocks, 1) }) end
	return f, function(u: number, color: Color3?)
		local n = math.round(math.clamp(u, 0, 1) * blocks)
		for i, b in all do
			b.BackgroundColor3 = color or Look.INK
			if over then Look.see(b, "BackgroundTransparency", i <= n and 0.9 or 0.16) else b.BackgroundTransparency = i <= n and 0 or 0.8 end
		end
	end
end

-- A ROUND BUTTON for your thumb.  sign: the little picture on it, or none
export type Round = { press: ImageButton, ring: ImageLabel, sign: ImageLabel?, word: TextLabel }
function Look.round(parent: Instance, name: string, size: number, sign: number?, words: string, big: number): Round
	local b = make("ImageButton", parent, { Name = name, BackgroundTransparency = 1, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size) })
	Look.see(Look.picture(b, Assets.disc, { Name = "Disc", Size = UDim2.fromScale(1, 1), ImageColor3 = Color3.new(0, 0, 0), ZIndex = 1 }), "ImageTransparency", sign and 0.3 or 0.6)
	local ring = Look.picture(b, Assets.ring, { Name = "Ring", Size = UDim2.fromScale(1, 1), ImageColor3 = Look.INK, ZIndex = 2 })
	Look.see(ring, "ImageTransparency", 0.45)
	local s: ImageLabel? = nil
	if sign then
		s = Look.picture(b, sign, { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.385), Size = UDim2.fromScale(0.5, 0.5), ImageColor3 = Look.INK, ZIndex = 3 })
		Look.see(s :: ImageLabel, "ImageTransparency", 0.85)
	end
	local w = Look.text(b, words, big, { Name = "Word", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, sign and 0.74 or 0.5), Size = UDim2.new(1, 0, 0, sign and big * 1.4 or size), ZIndex = 3 })
	Look.see(w, "TextTransparency", 0.9)
	return { press = b, ring = ring, sign = s, word = w }
end
-- it is on: its edge and its sign turn yellow, and that is all
function Look.lit(r: Round?, on: boolean)
	if not r then return end
	local c = on and Look.WARM or Look.INK
	r.ring.ImageColor3, r.word.TextColor3 = c, c
	Look.see(r.ring, "ImageTransparency", on and 1 or 0.45)
	if r.sign then
		r.sign.ImageColor3 = c
		Look.see(r.sign, "ImageTransparency", on and 1 or 0.85)
	end
end
-- its word goes away, and the sign takes its place: u from 0 (still there) to 1
function Look.bare(r: Round, u: number)
	Look.see(r.word, "TextTransparency", 0.9 * (1 - u))
	if r.sign then r.sign.Position = UDim2.fromScale(0.5, 0.385 + 0.115 * u) end
end
return Look
