-- The title screen, when you join: go in alone, or with helper bots (one to four). Level 0 is behind it, blurred;
-- you're held where you stand (and the Pacer doesn't know you're here) until you choose.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local JoinEv = RS:WaitForChild("PacerNet"):WaitForChild("Join")
local player = Players.LocalPlayer

local FONT = Enum.Font.SpecialElite
local TITLE = Enum.Font.GothamBlack
local INK = Color3.fromRGB(240, 226, 178)
local YELLOW = Color3.fromRGB(214, 190, 104)
local DARK = Color3.fromRGB(22, 19, 11)

local gui = Instance.new("ScreenGui")
gui.Name = "TitleScreen"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.Parent = player:WaitForChild("PlayerGui")

local blur = Instance.new("BlurEffect")
blur.Size = 16
blur.Parent = Lighting

local function make(cls: string, props: any): any
	local o = Instance.new(cls)
	for k, v in props do
		if k ~= "Parent" then
			(o :: any)[k] = v
		end
	end
	o.Parent = props.Parent
	return o
end

local shade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = DARK, BackgroundTransparency = 0.35,
	BorderSizePixel = 0, Parent = gui })
local box = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, Parent = shade })
make("UISizeConstraint", { MaxSize = Vector2.new(720, 560), Parent = box })
make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0.018, 0), SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = box })

local function text(order: number, t: string, font: Enum.Font, h: number, color: Color3, transp: number?): TextLabel
	return make("TextLabel", { LayoutOrder = order, Size = UDim2.new(1, 0, h, 0), BackgroundTransparency = 1, Text = t,
		Font = font, TextScaled = true, TextColor3 = color, TextTransparency = transp or 0, Parent = box })
end
text(1, "THE PACER", TITLE, 0.16, YELLOW)
text(2, "LEVEL 0  ·  THE LOBBY", FONT, 0.06, INK, 0.1)
local quote = text(3, "\"If you hear a click and the footsteps stop, it's already looking for you.\"", FONT, 0.07, INK, 0.3)
quote.TextWrapped = true

local function button(order: number, label: string, primary: boolean): TextButton
	local b = make("TextButton", { LayoutOrder = order, Size = UDim2.new(0.62, 0, 0.11, 0), AutoButtonColor = true,
		BackgroundColor3 = if primary then YELLOW else Color3.fromRGB(44, 38, 22), Text = label, Font = TITLE,
		TextScaled = true, TextColor3 = if primary then DARK else INK, Parent = box })
	make("UICorner", { CornerRadius = UDim.new(0.18, 0), Parent = b })
	make("UIPadding", { PaddingTop = UDim.new(0.22, 0), PaddingBottom = UDim.new(0.22, 0), Parent = b })
	make("UIStroke", { Color = YELLOW, Thickness = 2, Transparency = if primary then 1 else 0.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
	return b
end

local count = 2
local withBots = button(4, "PLAY WITH BOTS", true)
-- how many: - n +
local row = make("Frame", { LayoutOrder = 5, Size = UDim2.new(0.62, 0, 0.08, 0), BackgroundTransparency = 1, Parent = box })
local minus = make("TextButton", { Size = UDim2.fromScale(0.2, 1), BackgroundColor3 = Color3.fromRGB(44, 38, 22),
	Text = "−", Font = TITLE, TextScaled = true, TextColor3 = INK, Parent = row })
local plus = make("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
	Size = UDim2.fromScale(0.2, 1), BackgroundColor3 = Color3.fromRGB(44, 38, 22), Text = "+", Font = TITLE,
	TextScaled = true, TextColor3 = INK, Parent = row })
for _, b in { minus, plus } do
	make("UICorner", { CornerRadius = UDim.new(0.25, 0), Parent = b })
end
local n = make("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromScale(0.56, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = INK,
	Parent = row })
local function showCount()
	n.Text = `{count} bot{if count == 1 then "" else "s"}`
end
showCount()
minus.Activated:Connect(function()
	count = math.max(1, count - 1)
	showCount()
end)
plus.Activated:Connect(function()
	count = math.min(4, count + 1)
	showCount()
end)
local alone = button(6, "PLAY ALONE", false)

local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local help = text(7, if touch
	then "RUN to sprint  ·  LIGHT for your flashlight  ·  tap HIDE at a closet\nBots listen in chat: follow, wait, hide, look around"
	else "Shift to sprint  ·  F for your flashlight  ·  E to hide in a closet\nBots listen in chat: follow, wait, hide, look around",
	FONT, 0.09, INK, 0.35)
help.TextWrapped = true
text(8, "It learns how you play. It remembers next time.", FONT, 0.045, INK, 0.5)

local chosen = false
local function go(bots: number)
	if chosen then
		return
	end
	chosen = true
	JoinEv:FireServer(bots)
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad)
	TweenService:Create(blur, info, { Size = 0 }):Play()
	TweenService:Create(shade, info, { BackgroundTransparency = 1 }):Play()
	for _, d in box:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			TweenService:Create(d, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, info, { Transparency = 1 }):Play()
		end
	end
	task.delay(0.9, function()
		gui:Destroy()
		blur:Destroy()
	end)
end
withBots.Activated:Connect(function()
	go(count)
end)
alone.Activated:Connect(function()
	go(0)
end)
