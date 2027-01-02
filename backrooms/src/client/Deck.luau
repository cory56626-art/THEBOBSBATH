--!strict
-- The menu of the camcorder: one button at the top, and everything there is behind it, a page for each.  Your tapes and the entities (Shelf), the settings (Options), and for the owner
-- and the testers the test menu (Menu).  The game doesn't stop while it is open, there are others in it.
-- It is drawn anew for the size of your screen, and always fits: what is too long is for scrolling.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Look = require(script.Parent:WaitForChild("Look"))
local Deck = { open = false, page = "tapes", changed = function() end, shut = {} :: { () -> () } } -- shut: it has just been closed
local WIDE, HIGH, RAIL, HEAD = 860, 600, 138, 58 -- at most; of the pages' names on the left; of the line at the top
type Page = { name: string, title: string, order: number, build: (ScrollingFrame) -> (), list: ScrollingFrame?, tab: TextButton? }
local pages: { Page } = {}
local gui: ScreenGui, button: TextButton, dot: Frame, back: TextButton?, panel: Frame?, title: TextLabel
local old = true -- it has to be drawn again before you see it
local new = false
local make, px = Look.make, Look.px

local function find(name: string): Page? for _, p in pages do if p.name == name then return p end end return nil end
local function pick()
	for _, p in pages do
		if p.list and p.tab then
			p.list.Visible = p.name == Deck.page
			Look.pick(p.tab, p.name == Deck.page)
			if p.name == Deck.page then title.Text = p.title end
		end
	end
end
-- how wide and high all of it is on your screen, and how wide the names on the left, in our measure
function Deck.sizes(): (number, number, number)
	local w, h = Look.screen()
	local wide = math.min(w - 20, WIDE)
	return wide, math.min(h - 20, HIGH), wide < 640 and 112 or RAIL
end
-- down to where it was.  (Roblox only knows a moment later how long the page is)
local function down(s: ScrollingFrame, at: Vector2?)
	if not at or at.Y <= 0 then return end
	s.CanvasPosition = at
	task.delay(0.05, function() if s.Parent then s.CanvasPosition = at end end)
end
local function draw()
	old = false
	local at: { [string]: Vector2 } = {} -- how far down each page was
	for _, q in pages do if q.list then at[q.name] = q.list.CanvasPosition end end
	if back then back:Destroy() end
	local wide, high, rail = Deck.sizes()
	-- everything behind it goes darker, and a tap beside it closes it
	local b = make("TextButton", gui, { Name = "Behind", Text = "", AutoButtonColor = false, BackgroundColor3 = Look.DARK, BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 1), Visible = Deck.open, Modal = Deck.open, ZIndex = 2 })
	b.Activated:Connect(function() Deck.show(false) end)
	back = b
	local p = make("Frame", b, { Name = "Panel", Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(px(wide), px(high)), BackgroundColor3 = Look.DARK, BackgroundTransparency = 0.07 })
	panel = p
	make("UIStroke", p, { Color = Look.INK, Transparency = 0.72, Thickness = math.max(1, px(2)), LineJoinMode = Enum.LineJoinMode.Miter })
	-- (a tap on the panel itself must not go through to what is behind it)
	make("TextButton", p, { Name = "Still", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) })
	make("Frame", p, { Name = "Line", BackgroundColor3 = Look.INK, BackgroundTransparency = 0.8, Position = UDim2.fromOffset(px(rail), 0), Size = UDim2.new(0, math.max(1, px(2)), 1, 0) })
	Look.text(p, "Menu", px(26), { Name = "Name", Position = UDim2.fromOffset(px(16), 0), Size = UDim2.fromOffset(px(rail - 20), px(HEAD)), TextTransparency = 0.45 })
	title = Look.text(p, "", px(30), { Name = "Title", Position = UDim2.fromOffset(px(rail + 20), 0), Size = UDim2.new(1, -px(rail + 130), 0, px(HEAD)) })
	local shut = Look.plate(p, "Close", "Close", px(22), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -px(12), 0, px(10)), Size = UDim2.fromOffset(px(88), px(40)) })
	shut.Activated:Connect(function() Deck.show(false) end)
	table.sort(pages, function(a, c) return a.order < c.order end)
	for i, q in pages do
		local t = Look.plate(p, "Tab " .. q.name, "", px(22), { Position = UDim2.fromOffset(px(8), px(HEAD + (i - 1) * 50)), Size = UDim2.fromOffset(px(rail - 16), px(44)), TextXAlignment = Enum.TextXAlignment.Left, Text = q.title })
		make("UIPadding", t, { PaddingLeft = UDim.new(0, px(10)) })
		t.Activated:Connect(function() Deck.show(true, q.name) end)
		q.tab = t
		local s = make("ScrollingFrame", p, { Name = q.name, Visible = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(px(rail + 20), px(HEAD)), Size = UDim2.new(1, -px(rail + 30), 1, -px(HEAD + 12)), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = px(5), ScrollBarImageColor3 = Look.WARM, ScrollBarImageTransparency = 0.2 })
		q.list = s
		q.build(s)
		down(s, at[q.name])
	end
	pick()
end

-- a page.  build: puts everything on it; what it is given scrolls, and is as wide as Deck.wide says
function Deck.add(name: string, words: string, order: number, build: (ScrollingFrame) -> ())
	table.insert(pages, { name = name, title = words, order = order, build = build })
	old = true
	if Deck.open then draw() end
end
-- so much room there is on a page, in our measure, next to the bar you scroll with
function Deck.wide(): number
	local wide, _, rail = Deck.sizes()
	return wide - rail - 30 - 12
end
-- something on this page is different now
function Deck.again(name: string)
	local p = find(name)
	if old or not p or not p.list then return end
	local at = p.list.CanvasPosition
	for _, c in p.list:GetChildren() do c:Destroy() end
	p.build(p.list)
	down(p.list, at)
end
function Deck.list(name: string): ScrollingFrame?
	if old and gui then draw() end
	local p = find(name)
	return p and p.list
end
-- to: which page.  Nothing: the one it was at
function Deck.show(on: boolean, to: string?)
	if to and find(to) then Deck.page = to end
	if not find(Deck.page) and pages[1] then Deck.page = pages[1].name end
	if on and old then draw() end
	if on == Deck.open then
		if on then pick() Deck.changed() end
		return
	end
	Deck.open = on
	if back then back.Visible, back.Modal = on, on end -- (Modal: as long as it is there you have your pointer back)
	button.Visible = not on
	if on then
		pick()
		dot.Visible, new = false, false
	else
		for _, f in Deck.shut do f() end
	end
	Deck.changed()
end
-- can you open it just now?  (Not while something has you)
function Deck.can(): boolean return gui ~= nil and gui.Enabled end
-- the same key opens it and closes it
function Deck.turn(to: string) Deck.show(not (Deck.open and Deck.page == to), to) end
-- away while something has you
function Deck.play(on: boolean)
	gui.Enabled = on
	if not on then Deck.show(false) end
end
-- there is something in it that you haven't seen: a yellow dot on the button
function Deck.news()
	new = true
	dot.Visible = not Deck.open
end

function Deck.load()
	gui = Look.gui("Deck", 7)
	local corner = make("Frame", gui, { Name = "Corner", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(240, 60) })
	Look.grow(corner)
	button = make("TextButton", corner, { Name = "Menu", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -118, 0, 2), Size = UDim2.fromOffset(52, 48) })
	-- (the same sign in black a dot further down, or you would lose it on a white ceiling)
	for i, c in { Color3.new(0, 0, 0), Look.INK } do
		Look.see(Look.picture(button, Assets.sign_menu, { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 2 - i, 0.5, 2 - i), Size = UDim2.fromOffset(30, 30), ImageColor3 = c, ZIndex = i }), "ImageTransparency", i == 1 and 0.5 or 0.95)
	end
	dot = make("Frame", button, { Name = "New", Visible = new, BackgroundColor3 = Look.WARM, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, -17, 0.5, -12), Size = UDim2.fromOffset(8, 8), ZIndex = 3 })
	button.Activated:Connect(function() Deck.show(true) end)
	table.insert(Look.changed, function()
		old = true
		if Deck.open then draw() end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end
Deck.state = function(): any
	if old and gui then draw() end
	return { gui = gui, button = button, panel = panel, pages = pages, dot = dot, behind = back }
end
return Deck
