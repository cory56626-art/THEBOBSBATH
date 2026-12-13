--!strict
-- The game's look, and little helpers for building the interface in code.
-- Deep navy glass panels with a thick ink outline and a soft rim of light, chunky buttons that have a darker lip
-- along the bottom and press down into it, Fredoka for titles and numbers, Builder Sans for reading, sentence case
-- (not ALL CAPS) everywhere. Sized for a phone held sideways, bigger on tablets and computers.
--   local f = Ui.new("Frame", { Size = ..., BackgroundColor3 = Ui.PANEL }, parent)
--   Ui.panel(parent, { Size = ... })          -- a framed panel
--   Ui.button(parent, "Buy", { ... }, fn)     -- a chunky button (set BackgroundColor3 / TextColor3 freely)
--   Ui.shine(button)                          -- a glint that sweeps across it now and then
--   Ui.pop(guiObject)                         -- a quick bounce
--   Ui.icon(weaponId, parent)                 -- a 3D picture of a weapon (a ViewportFrame)
--   Ui.screen("Hud", order)                   -- a ScreenGui that keeps clear of the notch and Roblox's own buttons
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local WeaponModels = require(RS:WaitForChild("WeaponModels"))

local Ui = {}

Ui.INK = Color3.fromRGB(14, 16, 26) -- outlines and text shadows
Ui.BLACK = Ui.INK
Ui.DARK = Color3.fromRGB(26, 31, 50) -- panels
Ui.PANEL = Color3.fromRGB(40, 48, 76) -- cards inside a panel
Ui.PANEL2 = Color3.fromRGB(58, 68, 104) -- slots, quiet buttons
Ui.WHITE = Color3.fromRGB(250, 250, 255)
Ui.GREY = Color3.fromRGB(152, 162, 194)
Ui.YELLOW = Color3.fromRGB(255, 204, 46)
Ui.ORANGE = Color3.fromRGB(255, 138, 38)
Ui.RED = Color3.fromRGB(238, 62, 62)
Ui.BLOOD = Color3.fromRGB(176, 18, 26)
Ui.GREEN = Color3.fromRGB(84, 214, 92)
Ui.BLUE = Color3.fromRGB(62, 156, 255)
Ui.PURPLE = Color3.fromRGB(152, 98, 255)
Ui.PINK = Color3.fromRGB(255, 88, 160)
Ui.CYAN = Color3.fromRGB(56, 214, 230)

Ui.TITLE = Font.fromEnum(Enum.Font.FredokaOne)
Ui.HEAVY = Ui.TITLE
Ui.FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
Ui.BODY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)

function Ui.new(class: string, props: { [string]: any }?, parent: Instance?): any
	local o = Instance.new(class) :: any
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	if props then
		for k, v in props do
			o[k] = v
		end
	end
	if parent then
		o.Parent = parent
	end
	return o
end

function Ui.tween(o: Instance, secs: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(o, TweenInfo.new(secs, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

function Ui.corner(parent: Instance, r: number?): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, parent)
end

function Ui.round(parent: Instance): UICorner
	local c = parent:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(1, 0)
		return c
	end
	return Ui.new("UICorner", { CornerRadius = UDim.new(1, 0) }, parent)
end

-- an outline; calling it again on the same thing changes the outline it already has
function Ui.stroke(parent: Instance, thickness: number?, color: Color3?, transparency: number?): UIStroke
	local mode = if parent:IsA("TextLabel") or parent:IsA("TextButton")
		then Enum.ApplyStrokeMode.Border
		else Enum.ApplyStrokeMode.Contextual
	local s: UIStroke? = nil
	for _, c in parent:GetChildren() do
		if c:IsA("UIStroke") and c.ApplyStrokeMode == mode then
			s = c
			break
		end
	end
	local st = s or Ui.new("UIStroke", { ApplyStrokeMode = mode, LineJoinMode = Enum.LineJoinMode.Round }, parent)
	st.Thickness = thickness or 2
	st.Color = color or Ui.INK
	st.Transparency = transparency or 0
	return st
end

function Ui.gradient(parent: Instance, top: Color3, bottom: Color3, rotation: number?): UIGradient
	return Ui.new("UIGradient", { Color = ColorSequence.new(top, bottom), Rotation = rotation or 90 }, parent)
end

local function grey(v: number): Color3
	return Color3.new(v, v, v)
end
Ui.grey = grey

function Ui.lighten(c: Color3, by: number): Color3
	return c:Lerp(Color3.new(1, 1, 1), by)
end

function Ui.darken(c: Color3, by: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), by)
end

function Ui.hex(c: Color3): string
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

function Ui.pad(parent: Instance, px: number)
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
	}, parent)
end

function Ui.list(parent: Instance, dir: Enum.FillDirection?, gap: number?, align: Enum.HorizontalAlignment?): UIListLayout
	return Ui.new("UIListLayout", {
		FillDirection = dir or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap or 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
	}, parent)
end

-- text with a dark outline, readable over the sky, the yard and blood alike
function Ui.label(parent: Instance?, text: string, props: { [string]: any }?): TextLabel
	local l = Ui.new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = Ui.FONT,
		Text = text,
		TextColor3 = Ui.WHITE,
		TextSize = 16,
		TextStrokeTransparency = 0.45,
		TextStrokeColor3 = Ui.INK,
		Size = UDim2.fromScale(1, 1),
	}, parent)
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	return l
end

-- a big title: Fredoka with a solid ink outline
function Ui.title(parent: Instance?, text: string, props: { [string]: any }?): TextLabel
	local l = Ui.label(parent, text, { FontFace = Ui.TITLE, TextStrokeTransparency = 1, TextSize = 22 })
	local s = Ui.new("UIStroke", { Thickness = 2, Color = Ui.INK, LineJoinMode = Enum.LineJoinMode.Round }, l)
	if props then
		for k, v in props do
			if k == "StrokeThickness" then
				s.Thickness = v
			else
				(l :: any)[k] = v
			end
		end
	end
	return l
end

-- an emoji or symbol (no outline: it would smudge the colours)
function Ui.glyph(parent: Instance?, text: string, props: { [string]: any }?): TextLabel
	local l = Ui.label(parent, text, { TextStrokeTransparency = 1, FontFace = Ui.FONT, TextSize = 24 })
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	return l
end

-- the shading a button gets: lit at the top, a darker lip along the bottom that it presses down into
local LIP = 0.15
local BUTTON_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, grey(1)),
	ColorSequenceKeypoint.new(1 - LIP - 0.02, grey(0.84)),
	ColorSequenceKeypoint.new(1 - LIP, grey(0.56)),
	ColorSequenceKeypoint.new(1, grey(0.5)),
})

local function luma(c: Color3): number
	return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
end

-- a chunky button that presses down when touched
function Ui.button(parent: Instance?, text: string, props: { [string]: any }?, onClick: (() -> ())?): TextButton
	local b = Ui.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = Ui.GREEN,
		FontFace = Ui.TITLE,
		Text = text,
		TextColor3 = Ui.WHITE,
		TextSize = 18,
		TextStrokeColor3 = Ui.INK,
		Size = UDim2.fromOffset(120, 44),
	}, parent)
	Ui.corner(b, 12)
	Ui.stroke(b, 2.5, Ui.INK)
	local g = Ui.new("UIGradient", { Color = BUTTON_SHADE, Rotation = 90 }, b)
	-- keep the text centred on the face, above the lip
	Ui.new("UIPadding", { PaddingBottom = UDim.new(LIP, 0) }, b)
	local function textStroke()
		b.TextStrokeTransparency = if luma(b.TextColor3) > 0.55 then 0.4 else 1
	end
	b:GetPropertyChangedSignal("TextColor3"):Connect(textStroke)
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	textStroke()
	local scale = Ui.new("UIScale", { Scale = 1 }, b)
	b.MouseButton1Down:Connect(function()
		Ui.tween(scale, 0.07, { Scale = 0.94 })
		Ui.tween(g, 0.07, { Offset = Vector2.new(0, LIP) })
	end)
	local function up()
		Ui.tween(scale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
		Ui.tween(g, 0.12, { Offset = Vector2.zero })
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

-- a glint that sweeps across a button every few seconds (for the things worth pressing)
function Ui.shine(b: GuiObject, every: number?): Frame
	local padded = b:FindFirstChildOfClass("UIPadding") ~= nil
	local f = Ui.new("Frame", {
		Name = "Shine",
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromScale(1, if padded then 1 / (1 - LIP) else 1),
		ZIndex = b.ZIndex + 1,
		Active = false,
	}, b)
	local c = b:FindFirstChildOfClass("UICorner")
	if c then
		c:Clone().Parent = f
	end
	local g = Ui.new("UIGradient", {
		Rotation = 20,
		Offset = Vector2.new(-1.2, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.4, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, f)
	task.spawn(function()
		task.wait(math.random() * 1.5)
		while f.Parent do
			g.Offset = Vector2.new(-1.2, 0)
			Ui.tween(g, 0.75, { Offset = Vector2.new(1.2, 0) }, Enum.EasingStyle.Sine)
			task.wait(every or 2.8)
		end
	end)
	return f
end

-- a quick bounce
function Ui.pop(o: GuiObject, amount: number?)
	local s = o:FindFirstChild("Pop") :: UIScale?
	if not s then
		s = Ui.new("UIScale", { Name = "Pop" }, o)
	end
	local sc = s :: UIScale
	sc.Scale = 1 + (amount or 0.15)
	Ui.tween(sc, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- a framed panel: navy glass, an ink outline and a thin rim of light just inside it
function Ui.panel(parent: Instance?, props: { [string]: any }?, radius: number?): Frame
	local r = radius or 16
	local f = Ui.new("Frame", { BackgroundColor3 = Ui.DARK, BackgroundTransparency = 0.04 }, parent)
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	Ui.corner(f, r)
	Ui.new("UIGradient", { Color = ColorSequence.new(grey(1), grey(0.78)), Rotation = 90 }, f)
	Ui.stroke(f, 3, Ui.INK)
	local rim = Ui.new("Frame", {
		Name = "Rim",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		ZIndex = f.ZIndex,
		Active = false,
	}, f)
	Ui.corner(rim, math.max(r - 2, 2))
	Ui.stroke(rim, 1.5, Color3.new(1, 1, 1), 0.86)
	return f
end

-- a card inside a panel
function Ui.card(parent: Instance?, props: { [string]: any }?, radius: number?): Frame
	local f = Ui.new("Frame", { BackgroundColor3 = Ui.PANEL }, parent)
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	Ui.corner(f, radius or 12)
	Ui.new("UIGradient", { Color = ColorSequence.new(grey(1), grey(0.82)), Rotation = 90 }, f)
	Ui.stroke(f, 2, Ui.INK, 0.25)
	return f
end

-- a little rounded tag: "Owned", "Lv 5", "Crawling"
function Ui.chip(parent: Instance?, text: string, color: Color3, props: { [string]: any }?): (Frame, TextLabel)
	local f = Ui.new("Frame", {
		BackgroundColor3 = color,
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
	}, parent)
	Ui.round(f)
	Ui.stroke(f, 2, Ui.INK)
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, f)
	local l = Ui.title(f, text, {
		TextSize = 13,
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		StrokeThickness = 1.5,
	})
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	return f, l
end

-- a bar that fills left to right
function Ui.bar(parent: Instance, color: Color3, props: { [string]: any }?): (Frame, Frame)
	local back = Ui.new("Frame", { BackgroundColor3 = Ui.INK, BackgroundTransparency = 0.3 }, parent)
	if props then
		for k, v in props do
			(back :: any)[k] = v
		end
	end
	Ui.round(back)
	local fill = Ui.new("Frame", { BackgroundColor3 = color, Size = UDim2.fromScale(0.5, 1) }, back)
	Ui.round(fill)
	Ui.new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, grey(1)),
			ColorSequenceKeypoint.new(0.45, grey(0.95)),
			ColorSequenceKeypoint.new(0.55, grey(0.8)),
			ColorSequenceKeypoint.new(1, grey(0.74)),
		}),
	}, fill)
	return back, fill
end

function Ui.number(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return out
end

function Ui.money(n: number): string
	return "$" .. Ui.number(n)
end

function Ui.clock(secs: number): string
	secs = math.max(0, math.floor(secs))
	local h = secs // 3600
	local m = (secs % 3600) // 60
	local s = secs % 60
	if h > 0 then
		return string.format("%dh %02dm", h, m)
	end
	return string.format("%d:%02d", m, s)
end

-- a 3D picture of a weapon, turned to show it off
function Ui.icon(id: string, parent: Instance?, props: { [string]: any }?): ViewportFrame
	local vp = Ui.new("ViewportFrame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(175, 178, 190),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.6, -1, -0.8),
	}, parent)
	if props then
		for k, v in props do
			(vp :: any)[k] = v
		end
	end
	local ok, model = pcall(WeaponModels.model, id)
	if not ok or not model then
		return vp
	end
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Ui.new("Camera", { FieldOfView = 30 }, vp)
	vp.CurrentCamera = cam
	local radius = size.Magnitude / 2
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * 1.08
	local dir = Vector3.new(1, 0.55, 1.2).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * dist, cf.Position)
	return vp
end

-- A ScreenGui scaled for the screen it's on: designed for a phone held sideways (about 850 x 390), larger on
-- tablets and computers. It stays clear of the notch and of Roblox's own buttons at the top.
function Ui.screen(name: string, order: number?): (ScreenGui, UIScale)
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	local sg = Ui.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order or 0,
	}, pg)
	local scale = Ui.new("UIScale", {}, sg)
	local function fit()
		local cam = workspace.CurrentCamera
		local v = if cam then cam.ViewportSize else Vector2.new(850, 390)
		scale.Scale = math.clamp(math.min(v.X / 850, v.Y / 390), 0.8, 1.55)
	end
	fit()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	return sg, scale
end

-- the size of the screen in the units Ui.screen's children use
function Ui.room(scale: UIScale): Vector2
	local cam = workspace.CurrentCamera
	local v = if cam then cam.ViewportSize else Vector2.new(850, 390)
	return v / scale.Scale
end

return Ui
