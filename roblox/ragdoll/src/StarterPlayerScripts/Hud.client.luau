--!strict
-- The HUD: your level, XP and cash (top left), what you just earned (toasts, top middle), level-ups, and a card for
-- the dummy you're working on (top right) that shows every bone in its body: white is fine, orange is hurt, red is
-- broken, with what's wrong with it underneath.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local RS = game:GetService("ReplicatedStorage")
local Bones = require(RS:WaitForChild("Bones"))
local Sfx = require(RS:WaitForChild("Sfx"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local State = require(script.Parent:WaitForChild("ClientState"))

local player = Players.LocalPlayer

-- our own hotbar replaces Roblox's backpack (Weapons.client)
task.spawn(function()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

local sg, uiScale = Ui.screen("Hud", 1)

-------------------------------------------------------------------------------- level, XP, cash
local stats = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(250, 64) }, sg)

-- (a UIGradient multiplies the colour under it, so coloured gradients go on white)
local badge = Ui.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(56, 56) }, stats)
Ui.round(badge)
Ui.gradient(badge, Ui.lighten(Ui.BLUE, 0.3), Ui.darken(Ui.BLUE, 0.3))
Ui.stroke(badge, 3, Ui.INK)
local ring = Ui.new("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(4, 4),
	Size = UDim2.new(1, -8, 1, -8),
}, badge)
Ui.round(ring)
Ui.stroke(ring, 2, Color3.new(1, 1, 1), 0.7)
Ui.title(badge, "Lv", {
	TextSize = 12,
	Size = UDim2.new(1, 0, 0, 12),
	Position = UDim2.fromOffset(0, 8),
	StrokeThickness = 1.5,
})
local lvlText = Ui.title(badge, "1", {
	TextSize = 26,
	Size = UDim2.new(1, 0, 0, 26),
	Position = UDim2.fromOffset(0, 20),
})

local xpBack, xpFill = Ui.bar(stats, Ui.YELLOW, { Position = UDim2.fromOffset(62, 8), Size = UDim2.fromOffset(176, 18) })
Ui.stroke(xpBack, 2.5, Ui.INK)
local xpText = Ui.title(xpBack, "", { TextSize = 13, ZIndex = 3, StrokeThickness = 1.5 })

local cashPill = Ui.new("Frame", {
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.08,
	Position = UDim2.fromOffset(62, 32),
	Size = UDim2.fromOffset(0, 28),
	AutomaticSize = Enum.AutomaticSize.X,
}, stats)
Ui.round(cashPill)
Ui.stroke(cashPill, 2.5, Ui.INK)
Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 12) }, cashPill)
Ui.list(cashPill, Enum.FillDirection.Horizontal, 4).VerticalAlignment = Enum.VerticalAlignment.Center
Ui.glyph(cashPill, "💵", { TextSize = 18, Size = UDim2.fromOffset(24, 24) })
local cashText = Ui.title(cashPill, "$0", {
	TextSize = 19,
	TextColor3 = Ui.GREEN,
	Size = UDim2.fromOffset(0, 24),
	AutomaticSize = Enum.AutomaticSize.X,
	LayoutOrder = 2,
})

local shownCash = 0
local cashTween: Tween? = nil
local cashValue = Instance.new("NumberValue")
cashValue.Changed:Connect(function(v)
	cashText.Text = Ui.money(v)
end)

-- "+$25" floats up off the cash pill
local function flyCash(n: number)
	local l = Ui.title(stats, "+" .. Ui.money(n), {
		TextSize = 18,
		TextColor3 = Ui.GREEN,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(62 + cashPill.AbsoluteSize.X / math.max(uiScale.Scale, 0.1) + 6, 46),
		Size = UDim2.fromOffset(80, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	Ui.tween(l, 0.9, { Position = l.Position - UDim2.fromOffset(0, 26), TextTransparency = 1 })
	local s = l:FindFirstChildOfClass("UIStroke")
	if s then
		Ui.tween(s, 0.9, { Transparency = 1 })
	end
	task.delay(0.95, function()
		l:Destroy()
	end)
end

local primed = false
local function refresh(d: any)
	if lvlText.Text ~= tostring(d.level) then
		lvlText.Text = tostring(d.level)
		Ui.pop(badge, 0.25)
	end
	local f = if d.need and d.need > 0 then math.clamp(d.xp / d.need, 0, 1) else 1
	Ui.tween(xpFill, 0.3, { Size = UDim2.fromScale(math.max(f, 0.06), 1) })
	xpText.Text = string.format("%s / %s XP", Ui.number(d.xp), Ui.number(d.need))
	if d.cash ~= shownCash then
		if d.cash > shownCash and primed then
			flyCash(d.cash - shownCash)
			Ui.pop(cashPill, 0.12)
		end
		shownCash = d.cash
		if cashTween then
			cashTween:Cancel()
		end
		cashTween = Ui.tween(cashValue, 0.5, { Value = d.cash })
	end
	primed = true
end
State.changed:Connect(refresh)
if State.data then
	refresh(State.data)
end

-------------------------------------------------------------------------------- toasts
local toasts = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 6),
	Size = UDim2.fromOffset(380, 150),
}, sg)
Ui.list(toasts, Enum.FillDirection.Vertical, 5, Enum.HorizontalAlignment.Center)
task.spawn(function()
	local weather=workspace:WaitForChild("Weather")
	local function layout()
		local kind=weather:GetAttribute("Kind")
		toasts.Position=UDim2.new(0.5,0,0,if kind and kind~="" and Ui.room(uiScale).X>=795 then 60 else 6)
	end
	weather:GetAttributeChangedSignal("Kind"):Connect(layout)
	layout()
end)

local function toast(text: string, color: Color3?, secs: number?, glyph: string?)
	local items = {}
	for _, c in toasts:GetChildren() do
		if c:IsA("Frame") then
			table.insert(items, c)
		end
	end
	if #items >= 4 then
		items[1]:Destroy()
	end
	local accent = color or Ui.YELLOW
	local f = Ui.new("Frame", {
		BackgroundColor3 = Ui.DARK,
		BackgroundTransparency = 0.06,
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = os.clock() * 1000 // 1,
	}, toasts)
	Ui.round(f)
	Ui.gradient(f, Color3.new(1, 1, 1), Ui.grey(0.8))
	local st = Ui.stroke(f, 2.5, Ui.INK)
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 14) }, f)
	Ui.list(f, Enum.FillDirection.Horizontal, 6).VerticalAlignment = Enum.VerticalAlignment.Center
	-- a coloured dot (or an emoji) on the left says what kind of news it is
	local dot = Ui.new("Frame", { BackgroundColor3 = accent, Size = UDim2.fromOffset(22, 22) }, f)
	Ui.round(dot)
	Ui.stroke(dot, 2, Ui.INK)
	Ui.glyph(dot, glyph or "", { TextSize = 13 })
	local l = Ui.title(f, text, {
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 16,
		RichText = true,
		LayoutOrder = 2,
	})
	local s = Ui.new("UIScale", { Scale = 0.5 }, f)
	Ui.tween(s, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(secs or 2.4, function()
		if f.Parent then
			Ui.tween(s, 0.25, { Scale = 0.8 })
			Ui.tween(f, 0.25, { BackgroundTransparency = 1 })
			Ui.tween(st, 0.25, { Transparency = 1 })
			Ui.tween(l, 0.25, { TextTransparency = 1 })
			local ls = l:FindFirstChildOfClass("UIStroke")
			if ls then
				Ui.tween(ls, 0.25, { Transparency = 1 })
			end
			dot.Visible = false
			task.wait(0.27)
			f:Destroy()
		end
	end)
end

local GREEN_HEX = Ui.hex(Ui.GREEN)
local YELLOW_HEX = Ui.hex(Ui.YELLOW)

-- a gain fires a burst of toasts when lots happens at once; fold ones that arrive close together
local pending: { why: string, xp: number, cash: number }? = nil
local function flushGain()
	local p = pending
	pending = nil
	if not p then
		return
	end
	local why = p.why
	if why == "KO" then
		why = "Knockout"
	end
	local parts = { why }
	if p.cash > 0 then
		table.insert(parts, string.format('<font color="%s">+%s</font>', GREEN_HEX, Ui.money(p.cash)))
	end
	if p.xp > 0 then
		table.insert(parts, string.format('<font color="%s">+%s XP</font>', YELLOW_HEX, Ui.number(p.xp)))
	end
	local glyph, color = "💥", Ui.GREEN
	if p.why == "KO" then
		glyph, color = "💫", Ui.ORANGE
	elseif p.why == "Patched up" then
		glyph, color = "💚", Ui.CYAN
	end
	toast(table.concat(parts, "  "), color, nil, glyph)
end

-------------------------------------------------------------------------------- level up banner
local banner = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.34),
	Size = UDim2.fromOffset(440, 120),
	Visible = false,
}, sg)
local bannerScale = Ui.new("UIScale", {}, banner)
-- rays turning slowly behind the title
local rays = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0, 34),
	Size = UDim2.fromOffset(10, 10),
}, banner)
for i = 1, 10 do
	local r = Ui.new("Frame", {
		BackgroundColor3 = Ui.YELLOW,
		BackgroundTransparency = 0.78,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 14),
		Rotation = i * 18,
	}, rays)
	Ui.new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, r)
end
local bannerTitle = Ui.title(banner, "Level 2!", {
	TextSize = 56,
	TextColor3 = Color3.new(1, 1, 1),
	Size = UDim2.new(1, 0, 0, 64),
	StrokeThickness = 4,
	ZIndex = 2,
})
Ui.gradient(bannerTitle, Color3.fromRGB(255, 236, 120), Ui.ORANGE)
local bannerSub = Ui.title(banner, "", {
	TextSize = 19,
	Size = UDim2.new(1, 0, 0, 50),
	Position = UDim2.fromOffset(0, 66),
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	ZIndex = 2,
})
local bannerLines: { string } = {}
local bannerUntil = 0

RunService.Heartbeat:Connect(function(dt)
	if banner.Visible then
		rays.Rotation = (rays.Rotation + dt * 25) % 360
	end
end)

local function showBanner(title: string, line: string)
	if os.clock() > bannerUntil then
		table.clear(bannerLines)
	end
	table.insert(bannerLines, line)
	bannerTitle.Text = title
	bannerSub.Text = table.concat(bannerLines, "\n")
	banner.Visible = true
	bannerUntil = os.clock() + 3.2
	bannerScale.Scale = 0.3
	Ui.tween(bannerScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(3.3, function()
		if os.clock() >= bannerUntil then
			Ui.tween(bannerScale, 0.2, { Scale = 0.01 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.wait(0.21)
			if os.clock() >= bannerUntil then
				banner.Visible = false
			end
		end
	end)
end

State.notify:Connect(function(kind: string, info: any)
	info = info or {}
	if kind == "gain" then
		local why = tostring(info.why or "")
		if pending and pending.why == why then
			pending.xp += info.xp or 0
			pending.cash += info.cash or 0
		else
			flushGain()
			pending = { why = why, xp = info.xp or 0, cash = info.cash or 0 }
			task.delay(0.35, flushGain)
		end
		if (info.cash or 0) > 0 then
			Sfx.play("Ui", "Coin", nil, { volume = 0.35, pitch = 0.95 + math.random() * 0.1 })
		end
	elseif kind == "level" then
		showBanner("Level " .. tostring(info.level) .. "!", "+" .. Ui.money(info.cash or 0) .. " level bonus")
		Sfx.play("Ui", "LevelUp", nil, { volume = 0.7 })
	elseif kind == "unlock" then
		showBanner(bannerTitle.Text, "New in the shop: " .. tostring(info.name))
	elseif kind == "questDone" then
		toast("Quest done: " .. tostring(info.text) .. "  (claim it in Quests)", Ui.BLUE, 4, "✓")
		Sfx.play("Ui", "Quest", nil, { volume = 0.6 })
	elseif kind == "toast" then
		toast(tostring(info.text), Ui.YELLOW, 3, "!")
	end
end)

-------------------------------------------------------------------------------- the dummy card
local CARD_W = 236
local card = Ui.panel(sg, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 8),
	Size = UDim2.fromOffset(CARD_W, 237),
	Visible = false,
	BackgroundTransparency = 0.12,
}, 14)
local cardTitle = Ui.title(card, "Dummy", {
	TextSize = 17,
	Size = UDim2.new(1, -20, 0, 20),
	Position = UDim2.fromOffset(10, 7),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextTruncate = Enum.TextTruncate.AtEnd,
})
local thoughtText = Ui.title(card, "", {
	TextSize = 13, TextColor3 = Ui.YELLOW, TextTruncate = Enum.TextTruncate.AtEnd,
	Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 210),
	TextXAlignment = Enum.TextXAlignment.Left,
})
local chips = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -20, 0, 20) }, card)
Ui.list(chips, Enum.FillDirection.Horizontal, 6)
local statusChip, statusText = Ui.chip(chips, "Standing", Ui.GREEN, { LayoutOrder = 1 })
local alertChip, alertText = Ui.chip(chips, "", Ui.RED, { LayoutOrder = 2, Visible = false })

local function statBar(y: number, glyph: string, color: Color3): (Frame, TextLabel)
	Ui.glyph(card, glyph, { TextSize = 13, Size = UDim2.fromOffset(16, 14), Position = UDim2.fromOffset(9, y - 2) })
	local back, fill = Ui.bar(card, color, { Position = UDim2.fromOffset(28, y), Size = UDim2.fromOffset(CARD_W - 74, 10) })
	Ui.stroke(back, 1.5, Ui.INK)
	local n = Ui.title(card, "100", {
		TextSize = 12,
		Size = UDim2.fromOffset(34, 12),
		Position = UDim2.new(1, -42, 0, y - 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		StrokeThickness = 1.5,
	})
	return fill, n
end
local healthFill, healthNum = statBar(58, "❤️", Ui.GREEN)
local bloodFill, bloodNum = statBar(74, "🩸", Ui.BLOOD)

-- the body, front view (its left is on your right), on a dark plate
local plate = Ui.new("Frame", {
	BackgroundColor3 = Ui.INK,
	BackgroundTransparency = 0.45,
	Position = UDim2.fromOffset(10, 90),
	Size = UDim2.fromOffset(82, 116),
}, card)
Ui.corner(plate, 10)
local fig = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(9, 4), Size = UDim2.fromOffset(64, 108) }, plate)
local LAYOUT: { [string]: { number } } = {
	Head = { 24, 0, 16, 16 },
	UpperTorso = { 20, 18, 24, 21 },
	LowerTorso = { 20, 40, 24, 9 },
	RightUpperArm = { 10, 18, 9, 17 },
	RightLowerArm = { 9, 36, 9, 15 },
	RightHand = { 8, 52, 9, 7 },
	LeftUpperArm = { 45, 18, 9, 17 },
	LeftLowerArm = { 46, 36, 9, 15 },
	LeftHand = { 47, 52, 9, 7 },
	RightUpperLeg = { 20, 50, 11, 25 },
	RightLowerLeg = { 20, 76, 11, 23 },
	RightFoot = { 17, 100, 14, 7 },
	LeftUpperLeg = { 33, 50, 11, 25 },
	LeftLowerLeg = { 33, 76, 11, 23 },
	LeftFoot = { 33, 100, 14, 7 },
}
local figParts: { [string]: Frame } = {}
for name, r in LAYOUT do
	local f = Ui.new("Frame", {
		BackgroundColor3 = Ui.WHITE,
		Position = UDim2.fromOffset(r[1], r[2]),
		Size = UDim2.fromOffset(r[3], r[4]),
	}, fig)
	Ui.corner(f, if name == "Head" then 8 else 4)
	Ui.stroke(f, 1.5, Ui.INK)
	figParts[name] = f
end
local injuryText = Ui.label(card, "", {
	TextSize = 12,
	TextColor3 = Ui.WHITE,
	TextWrapped = true,
	RichText = true,
	Size = UDim2.fromOffset(CARD_W - 112, 116),
	Position = UDim2.fromOffset(100, 90),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	FontFace = Ui.FONT,
	LineHeight = 1.05,
})

local HURT_LO = Color3.fromRGB(240, 240, 236)
local HURT_HI = Color3.fromRGB(255, 140, 40)
local INJURY_HEX = Ui.hex(Color3.fromRGB(255, 128, 118))
local DEATH_HEX = Ui.hex(Ui.RED)

local cardModel: Model? = nil
local cardConns: { RBXScriptConnection } = {}
local cardUntil = 0
local shownState = ""
local broken: { [string]: boolean } = {}

local function setChip(chip: Frame, text: TextLabel, s: string, color: Color3)
	if text.Text ~= s then
		text.Text = s
		chip.BackgroundColor3 = color
		Ui.pop(chip, 0.2)
	end
end

local function drawCard()
	local m = cardModel
	if not m then
		return
	end
	local id = m.Name:match("%d+") or ""
	local look = tostring(m:GetAttribute("Look") or "")
	cardTitle.Text = (m:GetAttribute("Callsign") or "Dummy") .. " #" .. id .. "  ·  " .. (m:GetAttribute("Job") or look)
	local st = m:GetAttribute("State")
	local trait = tostring(m:GetAttribute("Trait") or "")
	local friend = m:GetAttribute("Friend")
	local thought = if st == "stand" then tostring(m:GetAttribute("Thought") or "") else ""
	thoughtText.Text = trait .. (if friend then "  ·  ♡ #" .. tostring(friend) else "")
		.. (if thought ~= "" then "  ·  " .. thought else "")
	local awake = m:GetAttribute("Awake")
	local mob = m:GetAttribute("Mobility")
	local para = m:GetAttribute("Paralysis")
	local status, color
	if st == "dead" then
		status, color = "Dead", Ui.RED
	elseif awake == false then
		status, color = "Out cold", Ui.PURPLE
	elseif para == "full" then
		status, color = "Paralysed", Ui.RED
	elseif para == "legs" then
		status, color = "Legs paralysed", Ui.ORANGE
	elseif mob == "crawl" then
		status, color = "Crawling", Ui.ORANGE
	elseif st == "down" then
		status, color = "Down", Ui.YELLOW
	elseif st == "getup" then
		status, color = "Getting up", Ui.YELLOW
	elseif mob == "limp" then
		status, color = "Limping", Ui.YELLOW
	else
		status, color = "Standing", Ui.GREEN
	end
	setChip(statusChip, statusText, status, color)
	if st == "dead" and shownState ~= "dead" then
		Ui.pop(card, 0.06)
	end
	shownState = tostring(st)
	local alert = ""
	local breath = m:GetAttribute("Breath")
	if st ~= "dead" and m:GetAttribute("Pulse") == false then
		alert = "No pulse"
	elseif st ~= "dead" and type(breath) == "number" and breath < 60 then
		alert = "Not breathing"
	elseif (m:GetAttribute("Arteries") or "") ~= "" then
		alert = "Artery cut"
	elseif m:GetAttribute("Bleeding") then
		alert = "Bleeding"
	end
	if alert ~= "" then
		alertChip.Visible = true
		setChip(alertChip, alertText, alert, if alert == "Bleeding" then Ui.BLOOD else Ui.RED)
	else
		alertChip.Visible = false
		alertText.Text = ""
	end
	local hp = (m:GetAttribute("Health") or 100) :: number
	local blood = (m:GetAttribute("Blood") or 100) :: number
	healthFill.Size = UDim2.fromScale(math.clamp(hp / 100, 0.02, 1), 1)
	healthFill.BackgroundColor3 = if hp > 50 then Ui.GREEN elseif hp > 25 then Ui.YELLOW else Ui.RED
	healthNum.Text = tostring(math.max(0, math.floor(hp + 0.5)))
	bloodFill.Size = UDim2.fromScale(math.clamp(blood / 100, 0.02, 1), 1)
	bloodNum.Text = tostring(math.max(0, math.floor(blood + 0.5)))
	local code = tostring(m:GetAttribute("Bones") or "")
	for i, part in Bones.PARTS do
		local c = code:sub(i, i)
		local f = figParts[part]
		if f then
			if c == "X" then
				f.BackgroundColor3 = Ui.RED
				if not broken[part] then
					broken[part] = true
					Ui.pop(f, 0.6)
				end
			else
				broken[part] = nil
				local n = tonumber(c) or 0
				f.BackgroundColor3 = HURT_LO:Lerp(HURT_HI, n / 9)
			end
		end
	end
	-- what's wrong with it: what it died of, the organs, nerves and arteries, then broken bones
	local lines = {}
	local cause = tostring(m:GetAttribute("Cause") or "")
	if st == "dead" and cause ~= "" then
		table.insert(lines, string.format('<font color="%s">%s</font>', DEATH_HEX, "Died: " .. cause))
	end
	local inj = tostring(m:GetAttribute("Injuries") or "")
	for _, t in (if inj == "" then {} else inj:split("|")) do
		table.insert(lines, string.format('<font color="%s">•</font> %s', INJURY_HEX, t))
	end
	local brokenList = tostring(m:GetAttribute("Broken") or "")
	for _, bone in (if brokenList == "" then {} else brokenList:split(",")) do
		if not inj:find(bone, 1, true) then
			table.insert(lines, string.format('<font color="%s">•</font> %s broken', INJURY_HEX, bone))
		end
	end
	if #lines == 0 then
		injuryText.Text = '<font color="' .. Ui.hex(Ui.GREY) .. '">Not a scratch on it</font>'
	else
		while #lines > 8 do
			table.remove(lines, if st == "dead" and cause ~= "" then 2 else 1)
		end
		injuryText.Text = table.concat(lines, "\n")
	end
end

local function setCard(m: Model?)
	for _, c in cardConns do
		c:Disconnect()
	end
	table.clear(cardConns)
	table.clear(broken)
	shownState = ""
	cardModel = m
	if not m then
		if card.Visible then
			local t = Ui.tween(card, 0.18, { Position = UDim2.new(1, CARD_W + 16, 0, 8) })
			t.Completed:Once(function()
				if not cardModel then
					card.Visible = false
				end
			end)
		end
		return
	end
	cardUntil = os.clock() + 9
	table.insert(cardConns, m.AttributeChanged:Connect(function()
		drawCard()
	end))
	table.insert(cardConns, m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) then
			setCard(nil)
		end
	end))
	drawCard()
	if not card.Visible or card.Position.X.Offset > 0 then
		card.Visible = true
		card.Position = UDim2.new(1, CARD_W + 16, 0, 8)
		Ui.tween(card, 0.24, { Position = UDim2.new(1, -8, 0, 8) }, Enum.EasingStyle.Back)
	end
end

State.focused:Connect(function(m: Model?)
	if m == cardModel then
		cardUntil = os.clock() + 9
		return
	end
	setCard(m)
end)

RunService.Heartbeat:Connect(function()
	if cardModel and os.clock() > cardUntil then
		setCard(nil)
	end
end)

_G.HudStatus = function(): string
	return string.format("hud card=%s lvl=%s", tostring(cardModel and cardModel.Name), lvlText.Text)
end

local _ = player
