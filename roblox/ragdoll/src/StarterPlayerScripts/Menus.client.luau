--!strict
-- The menus behind the buttons at the top right: the Shop (weapons unlock by level, then you buy them), today's
-- three Quests, the Daily streak and the playtime Gifts. A red dot on a button means something is waiting there.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")
local Weapons = require(RS:WaitForChild("Weapons"))
local Progress = require(RS:WaitForChild("Progress"))
local Sfx = require(RS:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local State = require(script.Parent:WaitForChild("ClientState"))

local sg = Ui.screen("Menus", 5)

-------------------------------------------------------------------------------- the buttons
local bar = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 4),
	Size = UDim2.fromOffset(4 * 58, 58),
}, sg)
Ui.list(bar, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Right)

local dots: { [string]: Frame } = {}
local open: string? = nil
local openPanel: (name: string) -> ()

local function menuButton(name: string, glyph: string, order: number)
	local b = Ui.button(bar, "", {
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Ui.DARK,
		BackgroundTransparency = 0.1,
		LayoutOrder = order,
	}, function()
		Sfx.play("Ui", "Click", nil, { volume = 0.4 })
		if open == name then
			openPanel("")
		else
			openPanel(name)
		end
	end)
	Ui.stroke(b, 2, Ui.YELLOW, 0.3)
	Ui.label(b, glyph, { TextSize = 22, Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 3) })
	Ui.label(b, name:upper(), {
		TextSize = 10,
		FontFace = Ui.HEAVY,
		TextColor3 = Ui.YELLOW,
		Size = UDim2.new(1, 0, 0, 12),
		Position = UDim2.fromOffset(0, 35),
	})
	local dot = Ui.new("Frame", {
		BackgroundColor3 = Ui.RED,
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(1, -11, 0, -3),
		Visible = false,
		ZIndex = 3,
	}, b)
	Ui.round(dot)
	Ui.stroke(dot, 2, Ui.BLACK)
	dots[name] = dot
end
menuButton("Shop", "🛒", 1)
menuButton("Quests", "📋", 2)
menuButton("Daily", "📅", 3)
menuButton("Gifts", "🎁", 4)

-------------------------------------------------------------------------------- the panel
local shade = Ui.new("TextButton", {
	Text = "",
	AutoButtonColor = false,
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45,
	Size = UDim2.new(1, 0, 1, 80),
	Position = UDim2.fromOffset(0, -40),
	Visible = false,
	ZIndex = 1,
}, sg)
local panel = Ui.new("Frame", {
	BackgroundColor3 = Ui.DARK,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromOffset(600, 300),
	Visible = false,
	ZIndex = 2,
}, sg)
Ui.corner(panel, 14)
Ui.stroke(panel, 3, Ui.YELLOW)
local panelScale = Ui.new("UIScale", {}, panel)
-- hazard stripe header
local head = Ui.new("Frame", { BackgroundColor3 = Ui.YELLOW, Size = UDim2.new(1, 0, 0, 40), ZIndex = 2 }, panel)
Ui.corner(head, 12)
Ui.new("Frame", { BackgroundColor3 = Ui.YELLOW, Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12), ZIndex = 2 }, head)
local title = Ui.label(head, "SHOP", {
	FontFace = Ui.HEAVY,
	TextSize = 24,
	TextColor3 = Ui.BLACK,
	TextStrokeTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(16, 0),
	Size = UDim2.new(1, -120, 1, 0),
	ZIndex = 3,
})
local subtitle = Ui.label(head, "", {
	FontFace = Ui.HEAVY,
	TextSize = 15,
	TextColor3 = Ui.BLACK,
	TextStrokeTransparency = 1,
	TextXAlignment = Enum.TextXAlignment.Right,
	Position = UDim2.new(0, 0, 0, 0),
	Size = UDim2.new(1, -60, 1, 0),
	ZIndex = 3,
})
Ui.button(head, "✕", {
	Size = UDim2.fromOffset(34, 34),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -4, 0.5, 0),
	BackgroundColor3 = Ui.BLACK,
	TextColor3 = Ui.YELLOW,
	TextSize = 18,
	ZIndex = 4,
}, function()
	openPanel("")
end)
local body = Ui.new("ScrollingFrame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(10, 48),
	Size = UDim2.new(1, -20, 1, -56),
	ScrollBarThickness = 5,
	ScrollBarImageColor3 = Ui.YELLOW,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ZIndex = 2,
}, panel)

shade.Activated:Connect(function()
	openPanel("")
end)

local function clear()
	for _, c in body:GetChildren() do
		c:Destroy()
	end
end

local function denyText(why: string?, w: any): string
	if why == "level" then
		return "Reach level " .. w.level .. " first"
	elseif why == "cash" then
		return "Not enough cash"
	elseif why == "owned" then
		return "You have it"
	end
	return "Try again"
end

-------------------------------------------------------------------------------- shop
local function drawShop(d: any)
	title.Text = "SHOP"
	subtitle.Text = Ui.money(d.cash)
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(136, 176),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, body)
	for i, w in Weapons.LIST do
		local owned = d.owned[w.id] == true
		local locked = d.level < w.level
		local c = Ui.new("Frame", { BackgroundColor3 = Ui.PANEL, LayoutOrder = i }, body)
		Ui.corner(c, 10)
		Ui.stroke(c, 2, if owned then Ui.GREEN else Ui.BLACK, if owned then 0.4 else 0)
		local pic = Ui.new("Frame", {
			BackgroundColor3 = Ui.PANEL2,
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.new(1, -12, 0, 72),
		}, c)
		Ui.corner(pic, 8)
		local vp = Ui.icon(w.id, pic)
		if locked then
			vp.ImageColor3 = Color3.fromRGB(40, 40, 46)
			Ui.label(pic, "🔒 LVL " .. w.level, { TextSize = 16, FontFace = Ui.HEAVY, ZIndex = 3 })
		end
		Ui.label(c, w.name:upper(), {
			FontFace = Ui.HEAVY,
			TextSize = 15,
			Size = UDim2.new(1, -12, 0, 18),
			Position = UDim2.fromOffset(6, 80),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		Ui.label(c, w.blurb, {
			FontFace = Ui.BODY,
			TextSize = 11,
			TextWrapped = true,
			TextColor3 = Ui.GREY,
			Size = UDim2.new(1, -12, 0, 36),
			Position = UDim2.fromOffset(6, 98),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local text, color, tcolor = "", Ui.YELLOW, Ui.BLACK
		if owned then
			text, color, tcolor = "OWNED", Ui.PANEL2, Ui.GREEN
		elseif locked then
			text, color, tcolor = "LEVEL " .. w.level, Ui.BLACK, Ui.GREY
		elseif d.cash < w.price then
			text, color, tcolor = Ui.money(w.price), Ui.PANEL2, Color3.fromRGB(255, 120, 110)
		else
			text = "BUY " .. Ui.money(w.price)
		end
		Ui.button(c, text, {
			Size = UDim2.new(1, -12, 0, 30),
			Position = UDim2.new(0, 6, 1, -36),
			BackgroundColor3 = color,
			TextColor3 = tcolor,
			TextSize = 15,
		}, function()
			if owned or locked then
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
	end
end

-------------------------------------------------------------------------------- quests
local function questDef(id: string): any
	return Progress.QUEST_BY_ID[id]
end

local function drawQuests(d: any)
	title.Text = "TODAY'S QUESTS"
	local left = (d.resetIn or 0) - (os.clock() - State.receivedAt)
	subtitle.Text = "New in " .. Ui.clock(left)
	Ui.list(body, Enum.FillDirection.Vertical, 8)
	for i, q in d.quests do
		local def = questDef(q.id)
		if def then
			local done = q.progress >= def.need
			local row = Ui.new("Frame", { BackgroundColor3 = Ui.PANEL, Size = UDim2.new(1, -8, 0, 72), LayoutOrder = i }, body)
			Ui.corner(row, 10)
			Ui.stroke(row, 2, if q.claimed then Ui.GREEN else Ui.BLACK, if q.claimed then 0.5 else 0)
			Ui.label(row, def.text, {
				FontFace = Ui.HEAVY,
				TextSize = 17,
				Size = UDim2.new(1, -170, 0, 22),
				Position = UDim2.fromOffset(12, 8),
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			Ui.label(row, "+" .. Ui.money(def.cash) .. "  ·  +" .. def.xp .. " XP", {
				TextSize = 13,
				TextColor3 = Ui.GREEN,
				Size = UDim2.new(1, -170, 0, 16),
				Position = UDim2.fromOffset(12, 30),
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			local _, fill = Ui.bar(row, Ui.YELLOW, { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -180, 0, 10) })
			fill.Size = UDim2.fromScale(math.clamp(q.progress / def.need, 0.03, 1), 1)
			Ui.label(row, math.min(q.progress, def.need) .. " / " .. def.need, {
				TextSize = 12,
				Size = UDim2.fromOffset(60, 14),
				Position = UDim2.new(1, -164, 0, 50),
				TextXAlignment = Enum.TextXAlignment.Left,
			})
			local text, color, tcolor = "IN PROGRESS", Ui.PANEL2, Ui.GREY
			if q.claimed then
				text, color, tcolor = "✓ DONE", Ui.PANEL2, Ui.GREEN
			elseif done then
				text, color, tcolor = "CLAIM", Ui.GREEN, Ui.BLACK
			end
			Ui.button(row, text, {
				Size = UDim2.fromOffset(100, 40),
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				BackgroundColor3 = color,
				TextColor3 = tcolor,
				TextSize = 15,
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
		end
	end
end

-------------------------------------------------------------------------------- daily
local function drawDaily(d: any)
	title.Text = "DAILY STREAK"
	local next = d.dailyNext
	subtitle.Text = if next then "Ready!" else "Back tomorrow"
	local row = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 118) }, body)
	Ui.list(row, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Center)
	-- the streak you'd be on today
	local current = next or d.streak
	for i, g in Progress.DAILY do
		local got = (if next then i < next else i <= d.streak)
		local today = i == current
		local t = Ui.new("Frame", {
			BackgroundColor3 = if today and next then Ui.YELLOW else Ui.PANEL,
			Size = UDim2.fromOffset(74, if i == #Progress.DAILY then 112 else 104),
			LayoutOrder = i,
		}, row)
		Ui.corner(t, 10)
		Ui.stroke(t, 2, if got then Ui.GREEN else Ui.BLACK)
		local dark = today and next
		Ui.label(t, "DAY " .. i, {
			FontFace = Ui.HEAVY,
			TextSize = 13,
			TextColor3 = if dark then Ui.BLACK else Ui.GREY,
			TextStrokeTransparency = if dark then 1 else 0.35,
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.fromOffset(0, 6),
		})
		Ui.label(t, if i == #Progress.DAILY then "💰" else "💵", { TextSize = 26, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 26) })
		Ui.label(t, Ui.money(g.cash), {
			FontFace = Ui.HEAVY,
			TextSize = 15,
			TextColor3 = if dark then Ui.BLACK else Ui.GREEN,
			TextStrokeTransparency = if dark then 1 else 0.35,
			Size = UDim2.new(1, 0, 0, 18),
			Position = UDim2.fromOffset(0, 64),
		})
		if got then
			Ui.label(t, "✓", { TextSize = 18, TextColor3 = Ui.GREEN, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 82) })
		end
	end
	local foot = Ui.new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = 2 }, body)
	Ui.label(foot, "Come back every day for bigger rewards. Miss a day and the streak starts again.", {
		FontFace = Ui.BODY,
		TextSize = 13,
		TextColor3 = Ui.GREY,
		Size = UDim2.new(1, 0, 0, 20),
		Position = UDim2.fromOffset(0, 4),
	})
	Ui.button(foot, if next then "CLAIM " .. Ui.money(Progress.DAILY[next].cash) else "CLAIMED TODAY", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 32),
		Size = UDim2.fromOffset(220, 46),
		BackgroundColor3 = if next then Ui.GREEN else Ui.PANEL2,
		TextColor3 = if next then Ui.BLACK else Ui.GREY,
		TextSize = 20,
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
	Ui.list(body, Enum.FillDirection.Vertical, 6)
end

-------------------------------------------------------------------------------- gifts
local giftButtons: { { b: TextButton, i: number } } = {}
local function drawGifts(d: any)
	title.Text = "PLAYTIME GIFTS"
	subtitle.Text = "Played " .. math.floor(State.minutes()) .. " min"
	table.clear(giftButtons)
	Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(180, 108),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, body)
	for i, p in Progress.PLAYTIME do
		local t = Ui.new("Frame", { BackgroundColor3 = Ui.PANEL, LayoutOrder = i }, body)
		Ui.corner(t, 10)
		Ui.stroke(t, 2, Ui.BLACK)
		Ui.label(t, "🎁", { TextSize = 30, Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(6, 6) })
		Ui.label(t, p.minutes .. " MINUTES", {
			FontFace = Ui.HEAVY,
			TextSize = 15,
			Size = UDim2.new(1, -64, 0, 20),
			Position = UDim2.fromOffset(58, 10),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		Ui.label(t, "+" .. Ui.money(p.cash) .. "  +" .. p.xp .. " XP", {
			TextSize = 13,
			TextColor3 = Ui.GREEN,
			Size = UDim2.new(1, -64, 0, 16),
			Position = UDim2.fromOffset(58, 32),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local b = Ui.button(t, "", {
			Size = UDim2.new(1, -12, 0, 36),
			Position = UDim2.new(0, 6, 1, -42),
			TextSize = 15,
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
		table.insert(giftButtons, { b = b, i = i })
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
		if d.claimed[g.i] then
			g.b.Text = "✓ OPENED"
			g.b.BackgroundColor3 = Ui.PANEL2
			g.b.TextColor3 = Ui.GREEN
		elseif mins >= p.minutes then
			g.b.Text = "OPEN"
			g.b.BackgroundColor3 = Ui.GREEN
			g.b.TextColor3 = Ui.BLACK
		else
			g.b.Text = Ui.clock((p.minutes - mins) * 60)
			g.b.BackgroundColor3 = Ui.PANEL2
			g.b.TextColor3 = Ui.GREY
		end
	end
	if open == "Gifts" then
		subtitle.Text = "Played " .. math.floor(mins) .. " min"
	end
end

-------------------------------------------------------------------------------- open / redraw
local function redraw()
	local d = State.data
	if not open or open == "" or not d then
		return
	end
	local y = body.CanvasPosition
	clear()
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
		panel.Visible = false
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
	panelScale.Scale = 0.85
	TweenService:Create(panelScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
