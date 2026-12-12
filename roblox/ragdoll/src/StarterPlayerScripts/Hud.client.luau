--!strict
-- The HUD: your level, XP and cash (top left), what you just earned (toasts, top middle), level-ups, and a card
-- for the dummy you're working on that shows every bone in its body: white is fine, orange is hurt, red is broken.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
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

local sg = Ui.screen("Hud", 1)

-------------------------------------------------------------------------------- level, XP, cash
local stats = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 4), Size = UDim2.fromOffset(240, 56) }, sg)
local badge = Ui.new("Frame", { BackgroundColor3 = Ui.YELLOW, Size = UDim2.fromOffset(50, 50) }, stats)
Ui.round(badge)
Ui.stroke(badge, 3, Ui.BLACK)
Ui.label(badge, "LVL", {
	FontFace = Ui.HEAVY,
	TextSize = 10,
	TextColor3 = Ui.BLACK,
	TextStrokeTransparency = 1,
	Size = UDim2.new(1, 0, 0, 12),
	Position = UDim2.fromOffset(0, 6),
})
local lvlText = Ui.label(badge, "1", {
	FontFace = Ui.HEAVY,
	TextSize = 24,
	TextColor3 = Ui.BLACK,
	TextStrokeTransparency = 1,
	Size = UDim2.new(1, 0, 0, 26),
	Position = UDim2.fromOffset(0, 16),
})
local xpBack, xpFill = Ui.bar(stats, Ui.YELLOW, { Position = UDim2.fromOffset(58, 7), Size = UDim2.fromOffset(170, 14) })
Ui.stroke(xpBack, 2, Ui.BLACK)
local xpText = Ui.label(xpBack, "", { TextSize = 11, ZIndex = 3, FontFace = Ui.HEAVY })
local cashPill = Ui.new("Frame", {
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.15,
	Position = UDim2.fromOffset(58, 26),
	Size = UDim2.fromOffset(110, 24),
}, stats)
Ui.round(cashPill)
Ui.stroke(cashPill, 2, Ui.BLACK)
local cashText = Ui.label(cashPill, "$0", { TextSize = 17, FontFace = Ui.HEAVY, TextColor3 = Ui.GREEN })

local shownCash = 0
local cashTween: Tween? = nil
local cashValue = Instance.new("NumberValue")
cashValue.Changed:Connect(function(v)
	cashText.Text = Ui.money(v)
end)

local function refresh(d: any)
	lvlText.Text = tostring(d.level)
	local f = if d.need and d.need > 0 then math.clamp(d.xp / d.need, 0, 1) else 1
	TweenService:Create(xpFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(math.max(f, 0.04), 1) })
		:Play()
	xpText.Text = string.format("%d / %d XP", d.xp, d.need)
	if d.cash ~= shownCash then
		shownCash = d.cash
		if cashTween then
			cashTween:Cancel()
		end
		cashTween = TweenService:Create(cashValue, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Value = d.cash })
		cashTween:Play()
	end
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
	Size = UDim2.fromOffset(340, 150),
}, sg)
Ui.list(toasts, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Center)

local function toast(text: string, color: Color3?, secs: number?)
	local items = {}
	for _, c in toasts:GetChildren() do
		if c:IsA("Frame") then
			table.insert(items, c)
		end
	end
	if #items >= 4 then
		items[1]:Destroy()
	end
	local f = Ui.new("Frame", {
		BackgroundColor3 = Ui.DARK,
		BackgroundTransparency = 0.2,
		Size = UDim2.fromOffset(0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = os.clock() * 1000 // 1,
	}, toasts)
	Ui.round(f)
	Ui.stroke(f, 2, color or Ui.YELLOW, 0.2)
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, f)
	local l = Ui.label(f, text, {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		TextSize = 15,
		TextColor3 = color or Ui.WHITE,
	})
	local s = Ui.new("UIScale", { Scale = 0.6 }, f)
	TweenService:Create(s, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(secs or 2.4, function()
		if f.Parent then
			local info = TweenInfo.new(0.3)
			TweenService:Create(f, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.32)
			f:Destroy()
		end
	end)
end

-- a gain fires a burst of toasts when lots happens at once; fold ones that arrive close together
local pending: { why: string, xp: number, cash: number }? = nil
local function flushGain()
	local p = pending
	pending = nil
	if not p then
		return
	end
	local parts = { p.why:upper() }
	if p.cash > 0 then
		table.insert(parts, "+" .. Ui.money(p.cash))
	end
	if p.xp > 0 then
		table.insert(parts, "+" .. p.xp .. " XP")
	end
	toast(table.concat(parts, "  "), if p.why == "KO" then Ui.ORANGE else nil)
end

-------------------------------------------------------------------------------- level up banner
local banner = Ui.new("Frame", {
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.32),
	Size = UDim2.fromOffset(420, 110),
	Visible = false,
}, sg)
local bannerScale = Ui.new("UIScale", {}, banner)
local bannerTitle = Ui.label(banner, "LEVEL 2", {
	FontFace = Ui.HEAVY,
	TextSize = 52,
	TextColor3 = Ui.YELLOW,
	TextStrokeTransparency = 0,
	Size = UDim2.new(1, 0, 0, 60),
})
local bannerSub = Ui.label(banner, "", {
	TextSize = 18,
	Size = UDim2.new(1, 0, 0, 44),
	Position = UDim2.fromOffset(0, 60),
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
})
local bannerLines: { string } = {}
local bannerUntil = 0

local function showBanner(title: string, line: string)
	if os.clock() > bannerUntil then
		table.clear(bannerLines)
	end
	table.insert(bannerLines, line)
	bannerTitle.Text = title
	bannerSub.Text = table.concat(bannerLines, "\n")
	banner.Visible = true
	bannerUntil = os.clock() + 3.2
	bannerScale.Scale = 0.4
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	task.delay(3.3, function()
		if os.clock() >= bannerUntil then
			banner.Visible = false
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
		showBanner("LEVEL " .. tostring(info.level), "+" .. Ui.money(info.cash or 0) .. " level bonus")
		Sfx.play("Ui", "LevelUp", nil, { volume = 0.7 })
	elseif kind == "unlock" then
		showBanner(bannerTitle.Text, "New in the shop: " .. tostring(info.name))
	elseif kind == "questDone" then
		toast("QUEST DONE: " .. tostring(info.text) .. "  (claim it in Quests)", Ui.GREEN, 4)
		Sfx.play("Ui", "Quest", nil, { volume = 0.6 })
	elseif kind == "toast" then
		toast(tostring(info.text), nil, 3)
	end
end)

-------------------------------------------------------------------------------- the dummy card
local card = Ui.new("Frame", {
	BackgroundColor3 = Ui.DARK,
	BackgroundTransparency = 0.18,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 8, 0.5, 10),
	Size = UDim2.fromOffset(210, 206),
	Visible = false,
}, sg)
Ui.corner(card, 12)
Ui.stroke(card, 2, Ui.BLACK)
local cardTitle = Ui.label(card, "DUMMY", {
	FontFace = Ui.HEAVY,
	TextSize = 15,
	TextColor3 = Ui.YELLOW,
	Size = UDim2.new(1, -16, 0, 18),
	Position = UDim2.fromOffset(8, 6),
	TextXAlignment = Enum.TextXAlignment.Left,
})
local cardStatus = Ui.label(card, "", {
	TextSize = 12,
	Size = UDim2.new(1, -16, 0, 14),
	Position = UDim2.fromOffset(8, 23),
	TextXAlignment = Enum.TextXAlignment.Left,
})
local function statBar(y: number, label: string, color: Color3): Frame
	Ui.label(card, label, {
		TextSize = 10,
		TextColor3 = Ui.GREY,
		Size = UDim2.fromOffset(40, 10),
		Position = UDim2.fromOffset(8, y),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local _, fill = Ui.bar(card, color, { Position = UDim2.fromOffset(50, y + 1), Size = UDim2.fromOffset(150, 8) })
	return fill
end
local healthFill = statBar(41, "HEALTH", Ui.GREEN)
local bloodFill = statBar(54, "BLOOD", Ui.BLOOD)

-- the body, front view (its left is on your right)
local fig = Ui.new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 68), Size = UDim2.fromOffset(72, 130) }, card)
local LAYOUT: { [string]: { number } } = {
	Head = { 27, 0, 18, 18 },
	UpperTorso = { 22, 20, 28, 24 },
	LowerTorso = { 22, 45, 28, 10 },
	RightUpperArm = { 11, 20, 10, 20 },
	RightLowerArm = { 11, 41, 10, 17 },
	RightHand = { 11, 59, 10, 8 },
	LeftUpperArm = { 51, 20, 10, 20 },
	LeftLowerArm = { 51, 41, 10, 17 },
	LeftHand = { 51, 59, 10, 8 },
	RightUpperLeg = { 22, 56, 13, 28 },
	RightLowerLeg = { 22, 85, 13, 27 },
	RightFoot = { 20, 113, 15, 8 },
	LeftUpperLeg = { 37, 56, 13, 28 },
	LeftLowerLeg = { 37, 85, 13, 27 },
	LeftFoot = { 37, 113, 15, 8 },
}
local figParts: { [string]: Frame } = {}
for name, r in LAYOUT do
	local f = Ui.new("Frame", {
		BackgroundColor3 = Ui.WHITE,
		Position = UDim2.fromOffset(r[1], r[2]),
		Size = UDim2.fromOffset(r[3], r[4]),
	}, fig)
	Ui.corner(f, if name == "Head" then 6 else 3)
	figParts[name] = f
end
local brokenText = Ui.label(card, "", {
	TextSize = 10,
	TextColor3 = Ui.WHITE,
	TextWrapped = true,
	Size = UDim2.fromOffset(120, 128),
	Position = UDim2.fromOffset(84, 68),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	FontFace = Ui.BODY,
})

local HURT_LO = Color3.fromRGB(240, 238, 228)
local HURT_HI = Color3.fromRGB(240, 140, 40)

local cardModel: Model? = nil
local cardConns: { RBXScriptConnection } = {}
local cardUntil = 0

local function drawCard()
	local m = cardModel
	if not m then
		return
	end
	local id = m.Name:match("%d+") or ""
	cardTitle.Text = "DUMMY " .. id .. "  ·  " .. string.upper(tostring(m:GetAttribute("Look") or ""))
	local st = m:GetAttribute("State")
	local awake = m:GetAttribute("Awake")
	local mob = m:GetAttribute("Mobility")
	local status, color
	local para = m:GetAttribute("Paralysis")
	if st == "dead" then
		status, color = "DEAD", Ui.RED
	elseif awake == false then
		status, color = "OUT COLD", Ui.ORANGE
	elseif para == "full" then
		status, color = "PARALYSED", Ui.RED
	elseif para == "legs" then
		status, color = "LEGS PARALYSED", Ui.ORANGE
	elseif mob == "crawl" then
		status, color = "CRAWLING", Ui.ORANGE
	elseif st == "down" then
		status, color = "DOWN", Ui.YELLOW
	elseif st == "getup" then
		status, color = "GETTING UP", Ui.YELLOW
	elseif mob == "limp" then
		status, color = "LIMPING", Ui.YELLOW
	else
		status, color = "STANDING", Ui.GREEN
	end
	local breath = m:GetAttribute("Breath")
	if st ~= "dead" and m:GetAttribute("Pulse") == false then
		status ..= "  ·  NO PULSE"
	elseif st ~= "dead" and type(breath) == "number" and breath < 60 then
		status ..= "  ·  NOT BREATHING"
	elseif (m:GetAttribute("Arteries") or "") ~= "" then
		status ..= "  ·  ARTERY"
	elseif m:GetAttribute("Bleeding") then
		status ..= "  ·  BLEEDING"
	end
	cardStatus.Text = status
	cardStatus.TextColor3 = color
	local hp = (m:GetAttribute("Health") or 100) :: number
	local blood = (m:GetAttribute("Blood") or 100) :: number
	healthFill.Size = UDim2.fromScale(math.clamp(hp / 100, 0, 1), 1)
	healthFill.BackgroundColor3 = if hp > 50 then Ui.GREEN elseif hp > 25 then Ui.YELLOW else Ui.RED
	bloodFill.Size = UDim2.fromScale(math.clamp(blood / 100, 0, 1), 1)
	local code = tostring(m:GetAttribute("Bones") or "")
	for i, part in Bones.PARTS do
		local c = code:sub(i, i)
		local f = figParts[part]
		if f then
			if c == "X" then
				f.BackgroundColor3 = Ui.RED
			else
				local n = tonumber(c) or 0
				f.BackgroundColor3 = HURT_LO:Lerp(HURT_HI, n / 9)
			end
		end
	end
	-- what's wrong with it: what it died of, the organs, nerves and arteries, then broken bones
	local lines = {}
	local cause = tostring(m:GetAttribute("Cause") or "")
	if st == "dead" and cause ~= "" then
		table.insert(lines, cause:upper())
	end
	local inj = tostring(m:GetAttribute("Injuries") or "")
	for _, t in (if inj == "" then {} else inj:split("|")) do
		table.insert(lines, t)
	end
	local broken = tostring(m:GetAttribute("Broken") or "")
	for _, bone in (if broken == "" then {} else broken:split(",")) do
		if not inj:find(bone, 1, true) then
			table.insert(lines, bone .. " broken")
		end
	end
	if #lines == 0 then
		brokenText.Text = "No injuries"
		brokenText.TextColor3 = Ui.GREY
	else
		while #lines > 9 do
			table.remove(lines, if st == "dead" and cause ~= "" then 2 else 1)
		end
		brokenText.Text = table.concat(lines, "\n")
		brokenText.TextColor3 = Color3.fromRGB(255, 120, 110)
	end
end

local function setCard(m: Model?)
	for _, c in cardConns do
		c:Disconnect()
	end
	table.clear(cardConns)
	cardModel = m
	if not m then
		card.Visible = false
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
	if not card.Visible then
		card.Visible = true
		card.Position = UDim2.new(0, -224, 0.5, 10)
		TweenService:Create(card, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Position = UDim2.new(0, 8, 0.5, 10) })
			:Play()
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
