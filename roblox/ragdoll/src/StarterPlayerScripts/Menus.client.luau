--!strict
-- The menus behind the four buttons on the left: the Shop (weapons unlock by level, then you buy them), today's
-- three Quests, the Daily streak and the playtime Gifts. A red "!" on a button means something is waiting there.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Weapons = require(RS:WaitForChild("Weapons"))
local Progress = require(RS:WaitForChild("Progress"))
local Sfx = require(RS:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local State = require(script.Parent:WaitForChild("ClientState"))

local sg = Ui.screen("Menus", 5)

local MENUS = {
	{ name = "Shop", glyph = "🛒", color = Ui.ORANGE },
	{ name = "Quests", glyph = "📜", color = Ui.BLUE },
	{ name = "Daily", glyph = "📅", color = Ui.PURPLE },
	{ name = "Gifts", glyph = "🎁", color = Ui.PINK },
}
local COLOR: { [string]: Color3 } = {}
local GLYPH: { [string]: string } = {}
for _, m in MENUS do
	COLOR[m.name] = m.color
	GLYPH[m.name] = m.glyph
end

-------------------------------------------------------------------------------- the buttons (a 2 x 2 block on the left)
local TILE = 60
local bar = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, -16),
	Size = UDim2.fromOffset(TILE * 2 + 8, TILE * 2 + 8),
}, sg)
Ui.new("UIGridLayout", {
	CellSize = UDim2.fromOffset(TILE, TILE),
	CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)

-- The permanent pass has its own details screen. This button opens it without a purchase prompt.
Ui.button(sg, "Sandbox", {
	Name="SandboxEntry", Position=UDim2.new(0,8,0.5,56), Size=UDim2.fromOffset(128,36),
	BackgroundColor3=Ui.YELLOW,TextColor3=Ui.INK,TextSize=17,
})

local dots: { [string]: Frame } = {}
local tiles: { [string]: TextButton } = {}
local open: string? = nil
local openPanel: (name: string) -> ()

for i, m in MENUS do
	local b = Ui.button(bar, "", { BackgroundColor3 = m.color, LayoutOrder = i }, function()
		Sfx.play("Ui", "Click", nil, { volume = 0.4 })
		if open == m.name then
			openPanel("")
		else
			openPanel(m.name)
		end
	end)
	local c = b:FindFirstChildOfClass("UICorner")
	if c then
		c.CornerRadius = UDim.new(0, 14)
	end
	Ui.stroke(b, 3, Ui.INK)
	Ui.glyph(b, m.glyph, { TextSize = 28, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 2) })
	Ui.title(b, m.name, {
		TextSize = 13,
		Size = UDim2.new(1, 0, 0, 14),
		Position = UDim2.new(0, 0, 1, -15),
		StrokeThickness = 1.5,
	})
	local dot = Ui.new("Frame", {
		BackgroundColor3 = Ui.RED,
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.new(1, -13, 0, -7),
		Visible = false,
		ZIndex = 3,
	}, b)
	Ui.round(dot)
	Ui.stroke(dot, 2, Ui.INK)
	Ui.title(dot, "!", { TextSize = 14, ZIndex = 3, StrokeThickness = 1.5 })
	dots[m.name] = dot
	tiles[m.name] = b
end

-- buttons with something waiting give a little wiggle now and then
task.spawn(function()
	while true do
		task.wait(3)
		for name, dot in dots do
			local b = tiles[name]
			if dot.Visible and open ~= name then
				Ui.tween(b, 0.08, { Rotation = -7 })
				task.delay(0.08, function()
					Ui.tween(b, 0.1, { Rotation = 6 })
				end)
				task.delay(0.18, function()
					Ui.tween(b, 0.22, { Rotation = 0 }, Enum.EasingStyle.Back)
				end)
				Ui.pop(dot, 0.35)
			end
		end
	end
end)

-------------------------------------------------------------------------------- the panel
local shade = Ui.new("TextButton", {
	Text = "",
	AutoButtonColor = false,
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.5,
	Size = UDim2.new(1, 0, 1, 80),
	Position = UDim2.fromOffset(0, -40),
	Visible = false,
	ZIndex = 1,
}, sg)
local panel = Ui.panel(sg, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.53),
	Size = UDim2.fromOffset(620, 312),
	Visible = false,
	ZIndex = 2,
}, 18)
local panelScale = Ui.new("UIScale", {}, panel)

-- a coloured band across the top: the menu's emoji and name, and a note on the right
local head = Ui.new("Frame", { BackgroundColor3 = Ui.ORANGE, Size = UDim2.new(1, 0, 0, 48), ZIndex = 2 }, panel)
Ui.corner(head, 18)
local headFill = Ui.new("Frame", {
	BackgroundColor3 = Ui.ORANGE,
	Size = UDim2.new(1, 0, 0, 18),
	Position = UDim2.new(0, 0, 1, -18),
	ZIndex = 2,
}, head)
local HEAD_SHADE = ColorSequence.new(Ui.grey(1), Ui.grey(0.8))
Ui.new("UIGradient", { Color = HEAD_SHADE, Rotation = 0 }, head)
Ui.new("UIGradient", { Color = HEAD_SHADE, Rotation = 0 }, headFill)
-- a line of ink under the band
Ui.new("Frame", { BackgroundColor3 = Ui.INK, Size = UDim2.new(1, 0, 0, 3), Position = UDim2.new(0, 0, 1, -1), ZIndex = 3 }, head)
local headGlyph = Ui.glyph(head, "🛒", { TextSize = 26, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 4), ZIndex = 3 })
local title = Ui.title(head, "Shop", {
	TextSize = 26,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(52, 0),
	Size = UDim2.new(1, -200, 1, 0),
	ZIndex = 3,
	StrokeThickness = 2.5,
})
local subtitle = Ui.title(head, "", {
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Right,
	Size = UDim2.new(1, -66, 1, 0),
	ZIndex = 3,
})
Ui.button(head, "✕", {
	Size = UDim2.fromOffset(40, 40),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -6, 0, 6),
	BackgroundColor3 = Ui.RED,
	TextSize = 20,
	ZIndex = 5,
}, function()
	Sfx.play("Ui", "Click", nil, { volume = 0.35 })
	openPanel("")
end)
local body = Ui.new("ScrollingFrame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(12, 56),
	Size = UDim2.new(1, -20, 1, -64),
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = Ui.GREY,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 2,
}, panel)
-- room for the outlines at the edges of the cards
Ui.new("UIPadding", {
	PaddingTop = UDim.new(0, 4),
	PaddingLeft = UDim.new(0, 3),
	PaddingRight = UDim.new(0, 8),
	PaddingBottom = UDim.new(0, 6),
}, body)

shade.Activated:Connect(function()
	openPanel("")
end)

local function clear()
	for _, c in body:GetChildren() do
		if not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function denyText(why: string?, w: any): string
	if why == "level" then
		return "Reach level " .. w.level .. " first"
	elseif why == "cash" then
		return "Not enough cash yet"
	elseif why == "owned" then
		return "You already have it"
	end
	return "Try again"
end

-------------------------------------------------------------------------------- shop
-- how rare a weapon looks, by its price
local TIERS = {
	{ upTo = 0, name = "Starter", color = Color3.fromRGB(120, 134, 170) },
	{ upTo = 200, name = "Common", color = Color3.fromRGB(80, 190, 110) },
	{ upTo = 700, name = "Rare", color = Ui.BLUE },
	{ upTo = 1400, name = "Epic", color = Ui.PURPLE },
	{ upTo = math.huge, name = "Legendary", color = Ui.ORANGE },
}
local function tierOf(price: number): any
	for _, t in TIERS do
		if price <= t.upTo then
			return t
		end
	end
	return TIERS[#TIERS]
end

local function drawShop(d: any)
	subtitle.Text = "💵 " .. Ui.money(d.cash)
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(140, 184),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, body)
	for i, w in Weapons.LIST do
		local owned = d.owned[w.id] == true
		local locked = d.level < w.level
		local tier = tierOf(w.price)
		local c = Ui.card(body, { LayoutOrder = i, ZIndex = 2 })
		if owned then
			Ui.stroke(c, 2.5, Ui.GREEN)
		end
		local pic = Ui.new("Frame", {
			BackgroundColor3 = Color3.new(1, 1, 1),
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 0, 78),
			ZIndex = 2,
		}, c)
		Ui.corner(pic, 9)
		Ui.gradient(pic, Ui.lighten(tier.color, 0.25), Ui.darken(tier.color, 0.45))
		Ui.stroke(pic, 2, Ui.INK)
		local vp = Ui.icon(w.id, pic, { ZIndex = 3 })
		Ui.title(pic, tier.name, {
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromOffset(80, 12),
			Position = UDim2.fromOffset(6, 4),
			ZIndex = 4,
			StrokeThickness = 1.5,
		})
		if locked then
			vp.ImageColor3 = Color3.fromRGB(30, 32, 44)
			Ui.glyph(pic, "🔒", { TextSize = 26, ZIndex = 4, Size = UDim2.new(1, 0, 1, -8) })
		end
		Ui.title(c, w.name, {
			TextSize = 16,
			Size = UDim2.new(1, -14, 0, 18),
			Position = UDim2.fromOffset(7, 88),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
		})
		Ui.label(c, w.blurb, {
			FontFace = Ui.BODY,
			TextSize = 11,
			TextWrapped = true,
			TextColor3 = Ui.GREY,
			TextStrokeTransparency = 1,
			Size = UDim2.new(1, -14, 0, 36),
			Position = UDim2.fromOffset(7, 107),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 2,
		})
		local text, color, tcolor = "", Ui.GREEN, Ui.WHITE
		local ready = false
		if owned then
			text, color, tcolor = "Owned ✓", Ui.PANEL2, Ui.GREEN
		elseif locked then
			text, color, tcolor = "🔒 Level " .. w.level, Ui.PANEL2, Ui.GREY
		elseif d.cash < w.price then
			text, color, tcolor = Ui.money(w.price), Ui.PANEL2, Color3.fromRGB(255, 130, 120)
		else
			text = "Buy " .. Ui.money(w.price)
			ready = true
		end
		local b = Ui.button(c, text, {
			Size = UDim2.new(1, -12, 0, 32),
			Position = UDim2.new(0, 6, 1, -38),
			BackgroundColor3 = color,
			TextColor3 = tcolor,
			TextSize = 15,
			ZIndex = 3,
		}, function()
			if owned or locked then
				Sfx.play("Ui", "Deny", nil, { volume = 0.35 })
				return
			end
			local res = State.request("buy", w.id)
			if res.ok then
				Sfx.play("Ui", "Buy", nil, { volume = 0.6 })
				State.fire("toast", { text = "Bought the " .. w.name .. "! It's in your hotbar." })
			else
				Sfx.play("Ui", "Deny", nil, { volume = 0.5 })
				State.fire("toast", { text = denyText(res.why, w) })
			end
		end)
		if ready then
			Ui.shine(b)
		end
	end
end

-------------------------------------------------------------------------------- quests
local function questDef(id: string): any
	return Progress.QUEST_BY_ID[id]
end

local GREEN_HEX = Ui.hex(Ui.GREEN)
local YELLOW_HEX = Ui.hex(Ui.YELLOW)

local function drawQuests(d: any)
	local left = (d.resetIn or 0) - (os.clock() - State.receivedAt)
	subtitle.Text = "New in " .. Ui.clock(left)
	Ui.list(body, Enum.FillDirection.Vertical, 8)
	for i, q in d.quests do
		local def = questDef(q.id)
		if def then
			local done = q.progress >= def.need
			local row = Ui.card(body, { Size = UDim2.new(1, -4, 0, 74), LayoutOrder = i, ZIndex = 2 })
			if q.claimed then
				Ui.stroke(row, 2.5, Ui.GREEN)
			end
			local ic = Ui.new("Frame", {
				BackgroundColor3 = if q.claimed or done then Ui.GREEN else Ui.BLUE,
				Size = UDim2.fromOffset(50, 50),
				Position = UDim2.fromOffset(12, 12),
				ZIndex = 2,
			}, row)
			Ui.corner(ic, 12)
			Ui.gradient(ic, Color3.new(1, 1, 1), Ui.grey(0.75))
			Ui.stroke(ic, 2.5, Ui.INK)
			if q.claimed or done then
				Ui.title(ic, "✓", { TextSize = 28, ZIndex = 3 })
			else
				Ui.glyph(ic, "📜", { TextSize = 26, ZIndex = 3 })
			end
			Ui.title(row, def.text, {
				TextSize = 17,
				Size = UDim2.new(1, -200, 0, 20),
				Position = UDim2.fromOffset(74, 9),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 2,
			})
			Ui.title(row, string.format('<font color="%s">+%s</font>   <font color="%s">+%s XP</font>', GREEN_HEX, Ui.money(def.cash), YELLOW_HEX, Ui.number(def.xp)), {
				TextSize = 14,
				RichText = true,
				Size = UDim2.new(1, -200, 0, 16),
				Position = UDim2.fromOffset(74, 30),
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 2,
				StrokeThickness = 1.5,
			})
			local back, fill = Ui.bar(row, if done then Ui.GREEN else Ui.YELLOW, {
				Position = UDim2.fromOffset(74, 51),
				Size = UDim2.new(1, -200, 0, 13),
				ZIndex = 2,
			})
			Ui.stroke(back, 2, Ui.INK)
			fill.ZIndex = 2
			fill.Size = UDim2.fromScale(math.clamp(q.progress / def.need, 0.04, 1), 1)
			Ui.title(back, math.min(q.progress, def.need) .. " / " .. def.need, { TextSize = 11, ZIndex = 3, StrokeThickness = 1.5 })
			local text, color, tcolor = "Working on it", Ui.PANEL2, Ui.GREY
			if q.claimed then
				text, color, tcolor = "Done ✓", Ui.PANEL2, Ui.GREEN
			elseif done then
				text, color, tcolor = "Claim!", Ui.GREEN, Ui.WHITE
			end
			local b = Ui.button(row, text, {
				Size = UDim2.fromOffset(108, 44),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				BackgroundColor3 = color,
				TextColor3 = tcolor,
				TextSize = 16,
				ZIndex = 3,
			}, function()
				if not done or q.claimed then
					return
				end
				local res = State.request("quest", i)
				if res.ok then
					Sfx.play("Ui", "Coin", nil, { volume = 0.6 })
					State.fire("toast", { text = "+" .. Ui.money(res.cash) .. "  +" .. res.xp .. " XP" })
				end
			end)
			if done and not q.claimed then
				Ui.shine(b, 1.8)
			end
		end
	end
end

-------------------------------------------------------------------------------- daily
local function drawDaily(d: any)
	local next = d.dailyNext
	subtitle.Text = if next then "Ready to claim!" else "Back tomorrow"
	Ui.list(body, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Center)
	local row = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 124), LayoutOrder = 1, ZIndex = 2 }, body)
	local rl = Ui.list(row, Enum.FillDirection.Horizontal, 7, Enum.HorizontalAlignment.Center)
	rl.VerticalAlignment = Enum.VerticalAlignment.Center
	-- the streak you'd be on today
	local current = next or d.streak
	for i, g in Progress.DAILY do
		local got = (if next then i < next else i <= d.streak)
		local today = i == current and next ~= nil
		local last = i == #Progress.DAILY
		local t = Ui.card(row, {
			BackgroundColor3 = if today then Ui.YELLOW elseif last then Ui.PURPLE else Ui.PANEL,
			Size = UDim2.fromOffset(72, if today or last then 116 else 104),
			LayoutOrder = i,
			ZIndex = 2,
		})
		if got then
			Ui.stroke(t, 2.5, Ui.GREEN)
		elseif today then
			Ui.stroke(t, 3, Ui.INK)
		end
		Ui.title(t, "Day " .. i, {
			TextSize = 14,
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.fromOffset(0, 6),
			ZIndex = 2,
			StrokeThickness = 1.5,
		})
		Ui.glyph(t, if last then "💰" else "💵", { TextSize = if last then 34 else 28, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 26), ZIndex = 2 })
		Ui.title(t, Ui.money(g.cash), {
			TextSize = 15,
			TextColor3 = if today then Ui.WHITE else Ui.GREEN,
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.new(0, 0, 1, -26),
			ZIndex = 2,
		})
		if got then
			local tick = Ui.new("Frame", {
				BackgroundColor3 = Ui.GREEN,
				Size = UDim2.fromOffset(24, 24),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -6, 0, 6),
				ZIndex = 4,
			}, t)
			Ui.round(tick)
			Ui.stroke(tick, 2, Ui.INK)
			Ui.title(tick, "✓", { TextSize = 15, ZIndex = 4, StrokeThickness = 1.5 })
		end
		if today then
			Ui.shine(t, 2)
		end
	end
	local foot = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 86), LayoutOrder = 2, ZIndex = 2 }, body)
	Ui.label(foot, "Come back every day for bigger rewards. Miss a day and the streak starts again.", {
		FontFace = Ui.BODY,
		TextSize = 13,
		TextColor3 = Ui.GREY,
		TextStrokeTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.fromOffset(0, 0),
		ZIndex = 2,
	})
	local b = Ui.button(foot, if next then "Claim " .. Ui.money(Progress.DAILY[next].cash) else "Claimed today ✓", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 26),
		Size = UDim2.fromOffset(240, 50),
		BackgroundColor3 = if next then Ui.GREEN else Ui.PANEL2,
		TextColor3 = if next then Ui.WHITE else Ui.GREY,
		TextSize = 22,
		ZIndex = 3,
	}, function()
		if not next then
			return
		end
		local res = State.request("daily")
		if res.ok then
			Sfx.play("Ui", "Daily", nil, { volume = 0.7 })
			State.fire("toast", { text = "Day " .. res.streak .. " streak!  +" .. Ui.money(res.cash) })
		end
	end)
	if next then
		Ui.shine(b, 1.8)
	end
end

-------------------------------------------------------------------------------- gifts
local giftButtons: { { b: TextButton, i: number, icon: TextLabel } } = {}
local function drawGifts(d: any)
	subtitle.Text = "Played " .. math.floor(State.minutes()) .. " min"
	table.clear(giftButtons)
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(188, 106),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, body)
	for i, p in Progress.PLAYTIME do
		local t = Ui.card(body, { LayoutOrder = i, ZIndex = 2 })
		local box = Ui.new("Frame", {
			BackgroundColor3 = Ui.PINK,
			Size = UDim2.fromOffset(50, 50),
			Position = UDim2.fromOffset(8, 8),
			ZIndex = 2,
		}, t)
		Ui.corner(box, 12)
		Ui.gradient(box, Color3.new(1, 1, 1), Ui.grey(0.72))
		Ui.stroke(box, 2.5, Ui.INK)
		local icon = Ui.glyph(box, "🎁", { TextSize = 28, ZIndex = 3 })
		Ui.title(t, p.minutes .. " minutes", {
			TextSize = 16,
			Size = UDim2.new(1, -72, 0, 20),
			Position = UDim2.fromOffset(66, 11),
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 2,
		})
		Ui.title(t, string.format('<font color="%s">+%s</font>  <font color="%s">+%s XP</font>', GREEN_HEX, Ui.money(p.cash), YELLOW_HEX, Ui.number(p.xp)), {
			TextSize = 14,
			RichText = true,
			Size = UDim2.new(1, -72, 0, 16),
			Position = UDim2.fromOffset(66, 33),
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 2,
			StrokeThickness = 1.5,
		})
		local b = Ui.button(t, "", {
			Size = UDim2.new(1, -16, 0, 34),
			Position = UDim2.new(0, 8, 1, -40),
			TextSize = 16,
			ZIndex = 3,
		}, function()
			local data = State.data
			if not data or data.claimed[i] or State.minutes() < p.minutes then
				return
			end
			local res = State.request("playtime", i)
			if res.ok then
				Sfx.play("Ui", "Coin", nil, { volume = 0.6 })
				State.fire("toast", { text = "Gift opened!  +" .. Ui.money(res.cash) })
			end
		end)
		table.insert(giftButtons, { b = b, i = i, icon = icon })
	end
end

local function updateGifts()
	local d = State.data
	if not d then
		return
	end
	local mins = State.minutes()
	for _, g in giftButtons do
		local p = Progress.PLAYTIME[g.i]
		local shine = g.b:FindFirstChild("Shine")
		if d.claimed[g.i] then
			g.b.Text = "Opened ✓"
			g.b.BackgroundColor3 = Ui.PANEL2
			g.b.TextColor3 = Ui.GREEN
			g.icon.Text = "✨"
			if shine then
				shine:Destroy()
			end
		elseif mins >= p.minutes then
			g.b.Text = "Open!"
			g.b.BackgroundColor3 = Ui.GREEN
			g.b.TextColor3 = Ui.WHITE
			if not shine then
				Ui.shine(g.b, 1.8)
			end
		else
			g.b.Text = "⏱ " .. Ui.clock((p.minutes - mins) * 60)
			g.b.BackgroundColor3 = Ui.PANEL2
			g.b.TextColor3 = Ui.GREY
		end
	end
	if open == "Gifts" then
		subtitle.Text = "Played " .. math.floor(mins) .. " min"
	end
end

-------------------------------------------------------------------------------- open / redraw
local function paintHead(name: string)
	local c = COLOR[name] or Ui.ORANGE
	head.BackgroundColor3 = c
	headFill.BackgroundColor3 = c
	headGlyph.Text = GLYPH[name] or ""
	title.Text = if name == "Quests" then "Today's quests" elseif name == "Daily" then "Daily streak" elseif name == "Gifts" then "Playtime gifts" else name
end

local function redraw()
	local d = State.data
	if not open or open == "" or not d then
		return
	end
	local y = body.CanvasPosition
	clear()
	paintHead(open)
	if open == "Shop" then
		drawShop(d)
	elseif open == "Quests" then
		drawQuests(d)
	elseif open == "Daily" then
		drawDaily(d)
	elseif open == "Gifts" then
		drawGifts(d)
		updateGifts()
	end
	body.CanvasPosition = y
end

openPanel = function(name: string)
	if name == "" then
		open = nil
		shade.Visible = false
		if panel.Visible then
			local t = Ui.tween(panelScale, 0.12, { Scale = 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			t.Completed:Once(function()
				if not open then
					panel.Visible = false
				end
			end)
		end
		return
	end
	if not State.data then
		State.fire("toast", { text = "Loading your save..." })
		return
	end
	open = name
	local cc = _G.ClientCount
	if type(cc) == "function" then
		cc("menu." .. tostring(name))
	end
	shade.Visible = true
	panel.Visible = true
	body.CanvasPosition = Vector2.zero
	panelScale.Scale = 0.8
	Ui.tween(panelScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
	redraw()
end

-- which buttons have something waiting
local function updateDots()
	local d = State.data
	if not d then
		return
	end
	dots.Daily.Visible = d.dailyNext ~= nil
	local q = false
	for _, x in d.quests do
		local def = questDef(x.id)
		if def and not x.claimed and x.progress >= def.need then
			q = true
		end
	end
	dots.Quests.Visible = q
	local g = false
	local mins = State.minutes()
	for i, p in Progress.PLAYTIME do
		if not d.claimed[i] and mins >= p.minutes then
			g = true
		end
	end
	dots.Gifts.Visible = g
	local s = false
	for _, w in Weapons.LIST do
		if not d.owned[w.id] and d.level >= w.level and d.cash >= w.price then
			s = true
		end
	end
	dots.Shop.Visible = s
end

State.changed:Connect(function()
	updateDots()
	if open == "Shop" or open == "Quests" or open == "Daily" then
		redraw()
	end
end)

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 1 then
		return
	end
	acc = 0
	updateDots()
	if open == "Gifts" then
		updateGifts()
	elseif open == "Quests" and State.data then
		local left = (State.data.resetIn or 0) - (os.clock() - State.receivedAt)
		subtitle.Text = "New in " .. Ui.clock(left)
	end
end)

-- the first time in a session, open the daily reward if it's waiting
task.spawn(function()
	while not State.data do
		task.wait(0.5)
	end
	task.wait(2.5)
	updateDots()
	if State.data.dailyNext and not open then
		openPanel("Daily")
	end
end)
