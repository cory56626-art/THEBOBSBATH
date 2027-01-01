--!strict
-- The picture the way an old tape has it: grain that smears along the lines, lines, dark corners, a dirty bottom edge, and now and then a band that rolls up through it.
-- It lies over the building and under the buttons, so those stay as sharp as they were.  Off in the settings (Options) means all of it is gone.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Vhs = { on = true }
local RATE = 1 / 20 -- seconds one picture of the grain stays.  Any faster and it is only a grey veil
local GRAIN, NIGHT = 0.9, 0.84 -- how much of the grain you see through, in the light and where there is none: a small camera turns itself up in the dark
local BAND = 54 -- how high the band is that rolls through
local gui: ScreenGui, grain: ImageLabel, band: ImageLabel, edge: ImageLabel
local specks: { Frame } = {}
local soft: BlurEffect, grade: ColorCorrectionEffect
local due, from, nextBand = 0, -99, 0
local wild = 0 -- how badly the tape is off just now: it has only just started, or it is over
local SWEEP = 2.7 -- seconds the band takes from the bottom to the top

local function picture(name: string, id: number, tile: UDim2?, clear: number, layer: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = name
	i.Image = "rbxassetid://" .. id
	i.BackgroundTransparency, i.BorderSizePixel = 1, 0
	i.ImageTransparency, i.ZIndex = clear, layer
	i.Active = false
	if tile then i.ScaleType, i.TileSize = Enum.ScaleType.Tile, tile else i.ScaleType = Enum.ScaleType.Stretch end
	i.Parent = gui
	return i
end
function Vhs.load(): { Instance }
	gui = Instance.new("ScreenGui")
	gui.Name = "Vhs"
	gui.ResetOnSpawn, gui.IgnoreGuiInset = false, true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = 1
	local corner = picture("Corner", Assets.corner, nil, 0.45, 1)
	corner.Size = UDim2.fromScale(1, 1)
	grain = picture("Grain", Assets.grain, UDim2.fromOffset(256, 256), GRAIN, 2)
	grain.Size = UDim2.new(1, 256, 1, 256)
	local lines = picture("Lines", Assets.scan, UDim2.fromOffset(4, 4), 0.86, 3)
	lines.Size = UDim2.fromScale(1, 1)
	band = picture("Band", Assets.roll, UDim2.fromOffset(512, BAND), 0.5, 4)
	band.Size = UDim2.new(1, 512, 0, BAND)
	band.Visible = false
	edge = picture("Edge", Assets.roll, UDim2.fromOffset(512, 24), 0.55, 4)
	edge.AnchorPoint, edge.Size = Vector2.new(0, 1), UDim2.new(1, 512, 0, 12)
	for i = 1, 2 do
		local f = Instance.new("Frame")
		f.Name = "Speck"
		f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = Color3.fromRGB(236, 238, 240), 0.45, 0
		f.ZIndex, f.Visible = 4, false
		f.Parent = gui
		specks[i] = f
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- a little less colour, a little warmer, and never quite sharp
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "Tape"
	grade.Saturation, grade.Contrast, grade.TintColor = -0.14, 0.03, Color3.new(1, 0.992, 0.965)
	grade.Parent = Lighting
	soft = Instance.new("BlurEffect")
	soft.Name, soft.Size = "Soft", 2
	soft.Parent = Lighting
	return { corner, grain, lines, band }
end
function Vhs.set(on: boolean)
	Vhs.on = on
	gui.Enabled, grade.Enabled, soft.Enabled = on, on, on
end
-- the tape starts or stops: everything is noise for a moment
function Vhs.jolt()
	wild = 1
	nextBand = 0
end
-- once a frame.  lit: how light it is where you are, 0 to 1.  over: NO SIGNAL is on, and the tape lies over that as well.  tired: this device can't keep up
function Vhs.step(now: number, dt: number, lit: number, over: boolean, tired: boolean)
	if not Vhs.on then return end
	wild = math.max(0, wild - dt / 0.7)
	local layer = over and 6 or 1
	if gui.DisplayOrder ~= layer then gui.DisplayOrder = layer end
	if soft.Enabled == tired then soft.Enabled = not tired end
	if now > nextBand then
		from = now
		nextBand = now + 16 + math.random() * 30
	end
	local u = (now - from) / SWEEP
	local rolls = u >= 0 and u < 1
	if band.Visible ~= rolls then band.Visible = rolls end
	if now < due then return end
	due = now + RATE
	grain.Position = UDim2.fromOffset(-math.random(0, 255), -math.random(0, 255))
	local clear = NIGHT + (GRAIN - NIGHT) * math.clamp(lit, 0, 1)
	grain.ImageTransparency = clear - 0.5 * wild * wild
	edge.Position = UDim2.new(0, -math.random(0, 511), 1, 0)
	edge.ImageTransparency = 0.5 + math.random() * 0.25
	if rolls then
		band.Position = UDim2.new(0, -math.random(0, 511), 1 - u * 1.12, math.random(-3, 3))
		band.ImageTransparency = 0.45 + math.random() * 0.25 - 0.3 * wild
	end
	-- a bit of the coating has come off the tape: one short white line, gone again at once
	for _, f in specks do
		local on = math.random() < 0.035 + 0.5 * wild
		if on then
			f.Position = UDim2.fromScale(math.random(), math.random())
			f.Size = UDim2.fromOffset(math.random(14, 120), math.random(1, 2))
		end
		if f.Visible ~= on then f.Visible = on end
	end
end
Vhs.state = function() return { gui = gui, grain = grain, band = band, soft = soft, grade = grade } end
return Vhs
