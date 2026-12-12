--!strict
-- Little helpers for building the interface in code, and the game's look: test-site yellow and black, white text
-- with a dark outline so it reads over anything, big touch targets.
--   local f = Ui.new("Frame", { Size = ..., BackgroundColor3 = Ui.PANEL }, parent)
--   Ui.corner(f, 10); Ui.stroke(f, 2, Ui.BLACK)
--   Ui.label(parent, "text", { TextSize = 18 })
--   Ui.button(parent, "BUY", { ... }, function() end)
--   Ui.icon(weaponId, parent)        -- a 3D picture of a weapon (a ViewportFrame)
--   Ui.screen("Hud", order)          -- a ScreenGui that keeps clear of the notch and Roblox's own buttons
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local WeaponModels = require(RS:WaitForChild("WeaponModels"))

local Ui = {}

Ui.YELLOW = Color3.fromRGB(255, 198, 26)
Ui.ORANGE = Color3.fromRGB(240, 120, 30)
Ui.BLACK = Color3.fromRGB(14, 14, 16)
Ui.DARK = Color3.fromRGB(24, 25, 29)
Ui.PANEL = Color3.fromRGB(36, 38, 44)
Ui.PANEL2 = Color3.fromRGB(50, 53, 61)
Ui.WHITE = Color3.fromRGB(245, 245, 240)
Ui.GREY = Color3.fromRGB(150, 152, 160)
Ui.RED = Color3.fromRGB(205, 34, 34)
Ui.BLOOD = Color3.fromRGB(150, 12, 14)
Ui.GREEN = Color3.fromRGB(76, 196, 96)
Ui.BLUE = Color3.fromRGB(70, 150, 235)

Ui.FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
Ui.HEAVY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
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

function Ui.corner(parent: Instance, r: number?): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, parent)
end

function Ui.round(parent: Instance): UICorner
	return Ui.new("UICorner", { CornerRadius = UDim.new(1, 0) }, parent)
end

function Ui.stroke(parent: Instance, thickness: number?, color: Color3?, transparency: number?): UIStroke
	return Ui.new("UIStroke", {
		Thickness = thickness or 2,
		Color = color or Ui.BLACK,
		Transparency = transparency or 0,
		ApplyStrokeMode = if parent:IsA("TextLabel") or parent:IsA("TextButton")
			then Enum.ApplyStrokeMode.Border
			else Enum.ApplyStrokeMode.Contextual,
	}, parent)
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

-- text with a dark outline (TextStroke), readable over the sky, the yard and blood alike
function Ui.label(parent: Instance?, text: string, props: { [string]: any }?): TextLabel
	local l = Ui.new("TextLabel", {
		BackgroundTransparency = 1,
		FontFace = Ui.FONT,
		Text = text,
		TextColor3 = Ui.WHITE,
		TextSize = 16,
		TextStrokeTransparency = 0.35,
		TextStrokeColor3 = Ui.BLACK,
		Size = UDim2.fromScale(1, 1),
	}, parent)
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	return l
end

-- a button that squashes a little when pressed
function Ui.button(parent: Instance?, text: string, props: { [string]: any }?, onClick: (() -> ())?): TextButton
	local b = Ui.new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = Ui.YELLOW,
		FontFace = Ui.HEAVY,
		Text = text,
		TextColor3 = Ui.BLACK,
		TextSize = 18,
		Size = UDim2.fromOffset(120, 44),
	}, parent)
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	Ui.corner(b, 10)
	local scale = Ui.new("UIScale", { Scale = 1 }, b)
	local info = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, info, { Scale = 0.92 }):Play()
	end)
	local function up()
		TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

-- a bar that fills left to right
function Ui.bar(parent: Instance, color: Color3, props: { [string]: any }?): (Frame, Frame)
	local back = Ui.new("Frame", { BackgroundColor3 = Ui.BLACK, BackgroundTransparency = 0.25 }, parent)
	if props then
		for k, v in props do
			(back :: any)[k] = v
		end
	end
	Ui.round(back)
	local fill = Ui.new("Frame", { BackgroundColor3 = color, Size = UDim2.fromScale(0.5, 1) }, back)
	Ui.round(fill)
	return back, fill
end

function Ui.money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return "$" .. out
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
		Ambient = Color3.fromRGB(170, 170, 170),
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
