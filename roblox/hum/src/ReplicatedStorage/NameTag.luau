-- The overhead name everyone gets, players and bots alike (players' default Humanoid names are turned off so
-- nobody can tell the two apart). Shown up close only: names float in the dark otherwise.

local NameTag = {}

function NameTag.attach(model: Instance, head: BasePart, text: string): BillboardGui
	local old = head:FindFirstChild("NameTag")
	if old then
		old:Destroy()
	end
	local g = Instance.new("BillboardGui")
	g.Name = "NameTag"
	g.Size = UDim2.fromOffset(200, 22)
	g.StudsOffset = Vector3.new(0, 1.9, 0)
	g.MaxDistance = 32
	g.LightInfluence = 0
	g.ResetOnSpawn = false
	g.Adornee = head
	local l = Instance.new("TextLabel")
	l.Name = "Label"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.BuilderSansBold
	l.TextSize = 18
	l.TextColor3 = Color3.fromRGB(245, 245, 245)
	l.TextStrokeTransparency = 0.45
	l.TextTransparency = 0.1
	l.Text = text
	l.Parent = g
	g.Parent = head
	return g
end

-- a chat bubble over someone's head for a few seconds
function NameTag.bubble(head: BasePart, text: string)
	local old = head:FindFirstChild("Bubble")
	if old then
		old:Destroy()
	end
	local g = Instance.new("BillboardGui")
	g.Name = "Bubble"
	g.Size = UDim2.fromOffset(220, 44)
	g.StudsOffset = Vector3.new(0, 3.3, 0)
	g.MaxDistance = 60
	g.LightInfluence = 0
	g.Adornee = head
	local f = Instance.new("TextLabel")
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.fromScale(0.5, 1)
	f.Size = UDim2.fromScale(1, 1)
	f.AutomaticSize = Enum.AutomaticSize.None
	f.BackgroundColor3 = Color3.fromRGB(250, 250, 250)
	f.BackgroundTransparency = 0.05
	f.Font = Enum.Font.BuilderSans
	f.TextSize = 17
	f.TextWrapped = true
	f.TextColor3 = Color3.fromRGB(25, 25, 25)
	f.Text = text
	f.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = f
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = f
	g.Parent = head
	task.delay(4 + #text * 0.05, function()
		if g.Parent then
			g:Destroy()
		end
	end)
end

return NameTag
