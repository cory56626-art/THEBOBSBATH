-- PLACE=game.rbxl VIEW=1180x820 lune run tests/play/screens.luau OUT.json [keys] : everything there is to see flat on the screen, one after the other, on a screen of that size, for tools/screens.cjs, which
-- draws it and says what doesn't fit.  keys: with a keyboard and a mouse instead of a finger.  And it checks itself that nothing lies on top of anything else.
local process, serde, fs, roblox = require("@lune/process"), require("@lune/serde"), require("@lune/fs"), require("@lune/roblox")
local V, CF, E = roblox.Vector3, roblox.CFrame, roblox.Enum
local W, H = (process.env.VIEW or "1180x820"):match("(%d+)x(%d+)")
W, H = tonumber(W), tonumber(H)
local keys = process.args[2] == "keys"
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam) Roam.QUIETEST, Roam.QUIET = 9000, 9001 end, uis = { TouchEnabled = not keys, KeyboardEnabled = keys, MouseEnabled = keys } })
e.view = roblox.Vector2.new(W, H)
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local server = e.game:GetService("ServerScriptService").Server
local Spots, Films, Switch = e:require(server.Spots, "server"), e:require(server.Films, "server"), e:require(server.Switch, "server")
Switch.FIRST, Switch.ALL = { 9000, 9001 }, { 9000, 9001 }
Spots.may = function(p) return p.UserId == e.player.UserId end
run(3)
local C = {} for _, n in { "Look", "Deck", "Shelf", "Screen", "Zoom", "Options", "Ask" } do C[n] = e.as(e:require(e.client[n], "client")) end
local Deck, Shelf, Screen = C.Deck, C.Shelf, C.Screen
local pg = e.unwrap(e.player:FindFirstChild("PlayerGui"))
local function press(name) for i, s in Spots.list do if s.name == name then e:say(e.game:GetService("ReplicatedStorage").Net.Go, i) return end end error(name) end
local function click(b) local cx = e.cx e.cx = "client" e.signal(e.unwrap(b), "Activated"):Fire() e.cx = cx run(0.05) end
local function font(i) return e.store(i).font end
local function dump(i)
	if i:IsA("GuiObject") and not i.Visible then return nil end
	local r = { kind = i.ClassName, name = i.Name, kids = {} }
	if i:IsA("GuiObject") then
		local p, s, a, c = i.Position, i.Size, i.AnchorPoint, i.BackgroundColor3
		r.pos, r.size, r.anchor = { p.X.Scale, p.X.Offset, p.Y.Scale, p.Y.Offset }, { s.X.Scale, s.X.Offset, s.Y.Scale, s.Y.Offset }, { a.X, a.Y }
		r.back, r.clear, r.z, r.order, r.turn = { c.R, c.G, c.B }, i.BackgroundTransparency, i.ZIndex, i.LayoutOrder, i.Rotation
		r.auto, r.clip = i.AutomaticSize.Name, i.ClipsDescendants or i.ClassName == "ScrollingFrame"
		if i.ClassName:find("^Text") then r.text, r.font, r.big, r.color, r.ink, r.ax, r.ay, r.wrap, r.cut = i.Text, font(i), i.TextSize, { i.TextColor3.R, i.TextColor3.G, i.TextColor3.B }, i.TextTransparency, i.TextXAlignment.Name, i.TextYAlignment.Name, i.TextWrapped, i.TextTruncate.Name r.edge = i.TextStrokeTransparency end
		if i.ClassName:find("^Image") and pcall(function() return i.Image end) then local q = i.ImageColor3 r.image, r.fade, r.fit, r.tint = i.Image:match("%d+"), i.ImageTransparency, i.ScaleType.Name, { q.R, q.G, q.B } end
	end
	if i.ClassName == "BillboardGui" then r.board = { i.Size.X.Offset, i.Size.Y.Offset } end
	if i.ClassName == "UICorner" then r.round = { i.CornerRadius.Scale, i.CornerRadius.Offset } end
	if i.ClassName == "UIStroke" then r.line = { i.Color.R, i.Color.G, i.Color.B, i.Transparency, i.Thickness } end
	if i.ClassName == "UIListLayout" then r.gap = i.Padding.Offset end
	if i.ClassName == "UIScale" then r.grow = i.Scale end
	if i.ClassName == "UIPadding" then r.inset = { i.PaddingLeft.Offset, i.PaddingRight.Offset } end
	for _, c in i:GetChildren() do local k = dump(c) if k then table.insert(r.kids, k) end end
	return r
end
local shots = {}
local function shot(name)
	run(0.1)
	local all = {}
	for _, g in pg:GetChildren() do if g:IsA("LayerCollector") and g.Enabled and g.Name ~= "Vhs" then table.insert(all, dump(g)) end end
	table.sort(all, function(a, b) local function at(q) local g = pg:FindFirstChild(q.name) return g:IsA("ScreenGui") and g.DisplayOrder or -1 end return at(a) < at(b) end)
	table.insert(shots, { name = name, guis = all })
end
-- where the round buttons lie on the screen: x, y and how far out, in points
local k = C.Look.k
check(math.abs(k - math.clamp(math.min(W / 900, H / 580), 0.8, 1.15)) < 1e-6, "on %d x %d everything is %.2f times as big", W, H, k)
if not keys then
	local pad = pg.Tape.Pad
	for _, more in { 1, 1.4 } do
		Screen.size(more)
		local z = pad:FindFirstChildOfClass("UIScale").Scale
		local all, least = {}, 9999
		for _, b in pad:GetChildren() do if b:IsA("ImageButton") then table.insert(all, { b.Name, W + b.Position.X.Offset * z, H + b.Position.Y.Offset * z, b.Size.X.Offset / 2 * z }) end end
		local over = {}
		for i, a in all do
			if a[3] - a[4] < 56 * k or a[2] + a[4] > W or a[3] + a[4] > H or a[2] - a[4] < W * 0.4 then table.insert(over, a[1] .. " off") end
			least = math.min(least, a[4] * 2)
			for j = 1, i - 1 do local b = all[j] if math.sqrt((a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2) < a[4] + b[4] + 2 then table.insert(over, a[1] .. " on " .. b[1]) end end
		end
		check(#all == 5 and #over == 0 and least >= 44, "button size %.0f%%: %d for your thumb, none on another or off the screen, the smallest %.0f points wide%s", more * 100, #all, least, #over > 0 and ": " .. table.concat(over, ", ") or "")
	end
	Screen.size(1)
end
-- every size somebody may pick: the menu still fits
for _, ui in { 0.6, 1.5, 1 } do
	C.Look.resize(ui) run(0.5)
	local w, h = Deck.sizes() local q = C.Look.k
	check(w * q <= W - 8 and h * q <= H - 8 and Deck.wide() >= 300 and math.abs(q - math.min(k * ui, math.max(0.8, math.min(W / 560, H / 380)))) < 1e-6, "UI size %.0f%%: %.2f times as big, the menu %.0f x %.0f points, %.0f of ours for what is on a page", ui * 100, q, w * q, h * q, Deck.wide())
	
end
shot("play")
C.Zoom.set(true) run(1.4) Screen.breath(0.5, 0.45, false) Screen.breath(0.5, 0.45, false)
if not keys then Screen.running(true) end shot("busy") Screen.running(false) C.Zoom.stop()
local wide, high = Deck.sizes()
check(wide * k <= W - 8 and high * k <= H - 8, "the menu is %.0f x %.0f points", wide * k, high * k)
local films = e:require(e.game:GetService("ReplicatedStorage").Shared.Films, "client").ready
if films then Deck.show(true, "tapes") shot("none") end
Deck.show(true, "settings") shot("settings") Deck.list("settings").CanvasPosition = roblox.Vector2.zero
Deck.show(true, "test") shot("test")
if films then
Deck.show(false) press("Give me every tape") run(0.5) Deck.show(true, "tapes") shot("tapes") Deck.show(true, "entities") shot("unknown") Deck.show(false)
press("Office, the TV") run(1.5)
-- (Roblox shows a button when you come close; here somebody has to say so)
local ask = C.Ask.state() local n_ = 0
for p in ask do local q = e.unwrap(p) if q.ActionText == "Put in\na tape" then e.signal(q, "PromptShown"):Fire(keys and E.ProximityPromptInputType.Keyboard or E.ProximityPromptInputType.Touch) n_ += 1 end end
check(n_ == 1, "the button on the recorder") shot("ask")
for p in ask do local q = e.unwrap(p) if q.ActionText == "Put in\na tape" then e.signal(q, "PromptHidden"):Fire() end end Deck.show(true, "tapes") shot("near")
local cx = e.cx e.cx = "server" local b = Films.book(e.player) b.him.known, b.him.sec, b.him.caught, b.still.tape, b.still.sec, b.friend.sec, b.friend.tape = true, 94, 9, false, 17.4, 0, false Films.tell(e.player) e.cx = cx run(0.3)
Deck.show(true, "entities") shot("entities") click(Deck.list("entities").him) shot("him")
Deck.show(false) Shelf.tell("New tape", "Play it on the TV in the abandoned office.", "still") run(4.5) shot("card")
else
	local n_ = 0 for _, s in Spots.list do if s.tapes then n_ += 1 end end
	check(n_ == 0 and Deck.list("tapes") == nil and Deck.list("entities") == nil, "no films yet: nothing about tapes anywhere")
end
Deck.show(false) Screen.play(false) Deck.play(false) Shelf.play(false) Screen.blue(true) Screen.last(3, 312, 2604) shot("gone")
if process.args[1] then fs.writeFile(process.args[1], serde.encode("json", { w = W, h = H, shots = shots })) end
-- WHAT A FINGER REALLY HITS.  Roblox gives a tap to whatever is drawn last there and takes taps.  So whatever covers all of something (the dark behind the menu) must be drawn before
-- every button.  Global: by ZIndex alone, then the order they are in.  Sibling: what is in something is always over it
Deck.play(true)
local function covered()
	local hidden, buttons, kinds = {}, 0, {}
	for _, gui in pg:GetChildren() do
		if not gui:IsA("ScreenGui") then continue end
		local all, path, n = {}, {}, 0
		local sib = gui.ZIndexBehavior == roblox.Enum.ZIndexBehavior.Sibling
		local function walk(i, way)
			local list = i:GetChildren()
			for k, c in list do
				if not c:IsA("GuiObject") or not c.Visible then continue end
				n += 1
				local mine = table.clone(way) table.insert(mine, { c.ZIndex, k })
				table.insert(all, { it = c, n = n, way = mine })
				walk(c, mine)
			end
		end
		walk(gui, {})
		local function over(a, b) -- a is drawn after b
			if not sib then return a.it.ZIndex > b.it.ZIndex or a.it.ZIndex == b.it.ZIndex and a.n > b.n end
			for k = 1, math.min(#a.way, #b.way) do
				local x, y = a.way[k], b.way[k]
				if x[1] ~= y[1] then return x[1] > y[1] end
				if x[2] ~= y[2] then return x[2] > y[2] end
			end
			return #a.way > #b.way
		end
		for _, b in all do
			if not b.it:IsA("GuiButton") or b.it.Name == "Behind" or b.it.Name == "Still" then continue end
			buttons += 1
			if not sib then kinds[gui.Name] = true end
			for _, a in all do
				if a ~= b and (a.it:IsA("GuiButton") or a.it.Active) and (b.it:IsDescendantOf(a.it) or a.it.Size.X.Scale == 1 and a.it.Size.Y.Scale == 1 and b.it:IsDescendantOf(a.it.Parent)) and over(a, b) then table.insert(hidden, b.it.Name .. " under " .. a.it.Name) break end
			end
		end
	end
	return hidden, buttons, kinds
end
for _, page in { "settings", "test" } do
	Deck.show(true, page) run(0.1)
	local hidden, buttons, kinds = covered()
	check(#hidden == 0 and buttons > 8 and next(kinds) == nil, "a finger on the page %s: %d buttons, %d of them under something (%s)", page, buttons, #hidden, hidden[1] or "none")
end
Deck.show(false)
local n = 0 for _ in e.faults do n += 1 end
print("wrong", bad, "faults", n)
if bad + n > 0 then process.exit(1) end
