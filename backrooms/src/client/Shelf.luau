--!strict
-- Your tapes, two pages of the menu (Deck).  Tapes: what you have filmed, and the button that puts one into the television.  Entities: what there is to know about each of them, once
-- you have watched its tape from beginning to end.  And the little card that says so when a tape is full.
-- Nobody has to look at any of it: the camcorder records by itself (server Films).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Films = require(Shared:WaitForChild("Films"))
local Assets = require(Shared:WaitForChild("Assets"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Look = require(script.Parent:WaitForChild("Look"))
local Deck = require(script.Parent:WaitForChild("Deck"))
local Shelf = { ready = false } -- there is a television you can put one into
local PLATE = Color3.fromRGB(30, 29, 25)
local STILLS: { [string]: number } = { him = Assets.shot_him, still = Assets.shot_still, friend = Assets.shot_friend }
local make, px, words, picture = Look.make, Look.px, Look.text, Look.picture

local more: string? = nil -- which of them you are reading about
local book: any = nil
local play: (string) -> () = function() end

local LABEL = 0.212 -- how far down on the picture the label is (tools/shelf_pictures.py)
-- what is written on the label: your own word for it, until you know what it is
local function called(kind: string): string
	local f = Films.facts[kind]
	return book and book[kind] and book[kind].known and f.name or f.mark
end
-- a tape with that on its label, written by hand.  wide: how wide it is
local function cassette(parent: Instance, name: string, wide: number, with: { [string]: any }): ImageLabel
	local c = picture(parent, Assets.cassette, { Name = "Cassette", Size = UDim2.fromOffset(wide, wide * 0.551) })
	for k, v in with do (c :: any)[k] = v end
	words(c, name, wide * 0.108, { Name = "Label", FontFace = Font.fromEnum(Enum.Font.PermanentMarker), TextColor3 = Color3.fromRGB(34, 36, 58), TextXAlignment = Enum.TextXAlignment.Center, TextTruncate = Enum.TextTruncate.AtEnd,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, LABEL), Size = UDim2.fromScale(0.82, 0.34), Rotation = -1.2 })
	return c
end

-- THE PAGES, drawn anew each time something is different
local function long(s: number): string return string.format("%d:%02d", s // 60, math.floor(s) % 60) end
-- text that takes as many lines as it needs
local function lines(parent: Instance, text: string, big: number, order: number, with: { [string]: any }?): TextLabel
	local t = words(parent, text, px(big), { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -px(12), 0, 0), LayoutOrder = order })
	if with then for k, v in with do (t :: any)[k] = v end end
	return t
end
local function list(s: ScrollingFrame) make("UIListLayout", s, { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, px(10)) }) end
local function row(s: ScrollingFrame, class: string, name: string, high: number, order: number, with: { [string]: any }): any
	local r = make(class, s, { Name = name, BackgroundColor3 = PLATE, Size = UDim2.new(1, -px(12), 0, px(high)), LayoutOrder = order })
	for k, v in with do r[k] = v end
	return r
end
local function tapes(s: ScrollingFrame)
	list(s)
	local n = 0
	for i, kind in Films.list do
		local b = book and book[kind]
		if not b or not b.tape then continue end
		n += 1
		local r = row(s, "Frame", kind, 100, i, {})
		cassette(r, called(kind), px(140), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, px(12), 0.5, 0) })
		words(r, called(kind), px(24), { Name = "Name", Position = UDim2.fromOffset(px(168), px(12)), Size = UDim2.new(1, -px(176), 0, px(28)), TextTruncate = Enum.TextTruncate.AtEnd })
		words(r, b.known and "Watched" or "Not watched yet", px(20), { Name = "Say", TextColor3 = b.known and Look.INK or Look.WARM, TextTransparency = b.known and 0.45 or 0, Position = UDim2.fromOffset(px(168), px(50)), Size = UDim2.new(1, -px(176), 0, px(36)) })
		if Shelf.ready then
			local p = Look.plate(r, "Play", "Play", px(22), { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -px(12), 1, -px(12)), Size = UDim2.fromOffset(px(92), px(40)) })
			Look.pick(p, true)
			p.Activated:Connect(function() play(kind) end)
		end
	end
	if n == 0 then
		local r = row(s, "Frame", "None", 116, 50, { BackgroundTransparency = 1 })
		cassette(r, "", px(170), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), ImageTransparency = 0.6 })
		words(r, "No tapes yet", px(24), { Name = "Say", Position = UDim2.fromOffset(px(190), 0), Size = UDim2.new(1, -px(190), 1, 0) })
	end
	if not Shelf.ready then lines(s, "Play them on the TV in the abandoned office. Watch one from beginning to end, and you know what it is.", 20, 51, { Name = "Where" }) end
	lines(s, "Your camcorder records by itself. 30 seconds of something that lives here, or of it chasing you, and you have a tape of it. It doesn't have to be all at once.", 20, 52, { Name = "How", TextTransparency = 0.4 })
end
local function entities(s: ScrollingFrame)
	list(s)
	local kind = more
	local b = kind and book and book[kind]
	if kind and b and b.known then
		-- all there is to know about one of them
		local f = Films.facts[kind]
		local top = row(s, "Frame", "Top", 40, 1, { BackgroundTransparency = 1 })
		local back = Look.plate(top, "Back", "Back", px(20), { Size = UDim2.fromOffset(px(76), px(36)), Position = UDim2.fromOffset(0, px(2)) })
		back.Activated:Connect(function() more = nil Deck.again("entities") end)
		words(top, f.name, px(28), { Name = "Name", Position = UDim2.fromOffset(px(92), 0), Size = UDim2.new(1, -px(246), 1, 0) })
		picture(s, STILLS[kind], { Name = "Shot", ScaleType = Enum.ScaleType.Crop, Size = UDim2.new(1, -px(12), 0, px(230)), LayoutOrder = 2 })
		words(top, long(b.sec) .. " on tape", px(20), { Name = "Much", TextTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, px(150), 1, 0) })
		local n = 3
		for _, part in { { "What it does", f.does }, { "What helps", f.helps } } do
			lines(s, part[1] :: string, 20, n, { TextColor3 = Look.WARM })
			n += 1
			for _, l in part[2] :: { string } do
				lines(s, l, 21, n)
				n += 1
			end
		end
		lines(s, b.caught == 0 and "It has never got you." or b.caught == 1 and "It got you once." or string.format("It got you %d times.", b.caught), 20, n, { Name = "Caught", TextTransparency = 0.4 })
		return
	end
	for i, k in Films.list do
		local q = book and book[k] or { sec = 0, tape = false, known = false, caught = 0 }
		local r = row(s, "TextButton", k, 100, i, { Text = "", AutoButtonColor = q.known, Active = q.known })
		picture(r, q.known and STILLS[k] or Assets.grain, { Name = "Shot", ScaleType = Enum.ScaleType.Crop, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, px(12), 0.5, 0), Size = UDim2.fromOffset(px(102), px(76)), BackgroundTransparency = 0, BackgroundColor3 = Look.DARK, ImageTransparency = q.known and 0 or 0.65 })
		words(r, (q.known or q.tape) and called(k) or "Unknown", px(24), { Name = "Name", TextTransparency = (q.known or q.tape) and 0 or 0.3, Position = UDim2.fromOffset(px(130), px(12)), Size = UDim2.new(1, -px(138), 0, px(28)), TextTruncate = Enum.TextTruncate.AtEnd })
		local say = q.known and "Tap to read" or q.tape and "You have the tape. Watch it" or q.sec >= 1 and string.format("%d of %d seconds on tape", math.floor(math.min(q.sec, Films.NEED)), Films.NEED) or "Nothing on tape"
		words(r, say, px(20), { Name = "Say", TextTransparency = (q.tape and not q.known) and 0 or 0.4, TextColor3 = (q.tape and not q.known) and Look.WARM or Look.INK, Position = UDim2.fromOffset(px(130), px(40)), Size = UDim2.new(1, -px(138), 0, px(24)), TextTruncate = Enum.TextTruncate.AtEnd })
		if not q.known then
			local _, fill = Look.bar(r, 30, { Position = UDim2.fromOffset(px(130), px(72)), Size = UDim2.new(1, -px(144), 0, px(12)) })
			fill(q.sec / Films.NEED, Look.WARM)
		else
			r.Activated:Connect(function() more = k Deck.again("entities") end)
		end
	end
end

-- what the server says you have
function Shelf.take(b: any)
	book = b
	Deck.again("tapes")
	Deck.again("entities")
end
-- can you put one in from where you are?
function Shelf.near(on: boolean)
	if on == Shelf.ready then return end
	Shelf.ready = on
	Deck.again("tapes")
end

-- THE CARD.  It waits until nothing is after you
local gui: ScreenGui, card: TextButton
local waiting: { { string } } = {}
local since, calm = 0, 0
function Shelf.tell(head: string, text: string, kind: string) table.insert(waiting, { head, text, kind }) end
-- away while it has you
function Shelf.play(on: boolean) gui.Enabled = on end
local LONG, IN = 6.5, 0.45
local head: TextLabel, text: TextLabel, tape: ImageLabel
local up = false
local function ease(u: number): number u = math.clamp(u, 0, 1) return 1 - (1 - u) ^ 3 end
-- once a frame.  hunted: something is after you
function Shelf.step(now: number, dt: number, hunted: boolean)
	calm = hunted and 0 or calm + dt
	if not up then
		if #waiting == 0 or calm < 3 or Deck.open then return end
		local one = table.remove(waiting, 1) :: { string }
		up, since = true, now
		head.Text, text.Text = one[1], one[2];
		(tape:FindFirstChild("Label") :: TextLabel).Text = called(one[3])
		card.Visible = true
		Deck.news()
	end
	local u = now - since
	if u > LONG + IN or Deck.open or hunted then
		up = false
		card.Visible = false
		return
	end
	local k = ease(u / IN) * (1 - ease((u - LONG) / IN))
	card.Position = UDim2.new(0, -px(400) + px(400 + 14) * k, 0, px(66)) -- (under Roblox's own buttons, where nothing of yours is)
end

-- put: this tape goes into the television.  ask: what do I have?
function Shelf.load(put: (string) -> (), ask: () -> ())
	play = put
	if Films.ready then
		Deck.add("tapes", "Tapes", 1, tapes)
		Deck.add("entities", "Entities", 2, entities)
	end
	table.insert(Deck.shut, function() more = nil end)
	table.insert(Look.changed, function() Deck.again("entities") end)
	gui = Look.gui("Shelf", 6)
	card = make("TextButton", gui, { Name = "Card", Text = "", AutoButtonColor = false, Visible = false, Position = UDim2.fromOffset(-500, 0), Size = UDim2.fromOffset(356, 92), BackgroundColor3 = Look.DARK, BackgroundTransparency = 0.12 })
	Look.grow(card)
	make("UIStroke", card, { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = Look.INK, Transparency = 0.72, Thickness = 2, LineJoinMode = Enum.LineJoinMode.Miter })
	tape = cassette(card, "", 118, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0) })
	head = words(card, "", 24, { Name = "Head", TextColor3 = Look.WARM, Position = UDim2.fromOffset(144, 10), Size = UDim2.new(1, -150, 0, 28) })
	text = words(card, "", 18, { Name = "Text", TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(144, 40), Size = UDim2.new(1, -152, 0, 46) })
	card.Activated:Connect(function() Deck.show(true, "tapes") end)
	UserInputService.InputBegan:Connect(function(i, used)
		if not used and Films.ready and Deck.can() and Keys.is(i, "tapes") then Deck.turn("tapes") end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	ask()
end
Shelf.state = function(): any return { gui = gui, card = card, head = head, text = text } end
return Shelf
