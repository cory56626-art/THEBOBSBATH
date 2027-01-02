-- PLACE=game.rbxl PART=1 lune run tests/play/menu.luau (1 to 4: which places he is left for in the middle of a chase) : the owner's test menu.  Does every button put you where it says, and does nobody else have it, whatever they try?
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
local Shared = e.game:GetService("ReplicatedStorage").Shared
local server = e.game:GetService("ServerScriptService").Server
local Spots, Brain = e:require(server.Spots, "server"), e:require(server.Brain, "server")
local Pools, Place, Him, Halls = e:require(Shared.Pools, "client"), e:require(Shared.Place, "client"), e:require(e.client.Him, "client"), e:require(e.client.Halls, "client")
local Go, Hello = e.game:GetService("ReplicatedStorage").Net.Go, e.game:GetService("ReplicatedStorage").Net.Hello
local Switch = e:require(server.Switch, "server")
Switch.VISITS, Switch.FIRST = 0, { 9000, 9001 } -- you stand still in here, and in the dark he would never find you
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, s * 60 do e:frame(1 / 60) end end
local function at(p) local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") return r and r.Position end
-- like Roblox's own camera: it goes on from where the picture looks now
local camera = e.bound.RobloxCamera.f
e.bound.RobloxCamera.f = function(...) local _, y = e.camera.CFrame:ToOrientation() e.me.yaw = y camera(...) end
run(1)
local Deck, Menu = e.as(e:require(e.client.Deck, "client")), e.as(e:require(e.client.Menu, "client"))
check(Menu.there, "the owner has the menu")
local gui = e.player:FindFirstChild("PlayerGui"):FindFirstChild("Deck")
local function list() return e.wrap(e.unwrap(Deck.list("test"))) end
local function open() return Deck.open and Deck.page == "test" end
local function tap(b) e.signal(e.unwrap(b), "Activated"):Fire() end
local function button() if Deck.open then tap(Deck.state().panel.Close) else tap(gui.Corner.Menu) tap(Deck.state().panel["Tab test"]) end end
check(not open(), "it starts closed")
for i, s in Spots.list do
	if s.him or s.dark or s.friend or s.still then continue end -- (play/finds.luau, play/dark.luau, play/familiar.luau, play/figure.luau)
	button() e:frame(1 / 60)
	check(open() and Deck.state().behind.Modal, "open")
	local b for _, c in list():GetChildren() do if c.Name == s.name then b = c end end
	tap(b) run(1.5)
	local p = at(e.player)
	local far = s.x and math.sqrt((p.X - s.x) ^ 2 + (p.Z - s.z) ^ 2) or 0
	local floor = Pools.floor(p.X, p.Z)
	local _, yaw = e.camera.CFrame:ToOrientation()
	local turn = s.yaw and math.abs((yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi) or 0
	local pool = i <= 7 -- the pits and the office are kept from him like the pool rooms, but they are dry
	check(far < 0.5 and (floor ~= nil) == pool and Place.wet(p.X, p.Z) == (pool or s.name == "The pits" or s.name:find("ffice") ~= nil) and (not floor or floor > -2) and not open() and Halls.there(p.X, p.Z) and turn < math.rad(3), "%s: %.1f studs off, floor at %s, %d pieces up, looking %.0f degrees off", s.name, far, tostring(floor), Halls.parts, math.deg(turn))
end
-- on every screen: nothing beside it, all of it can be reached by scrolling, and nothing on top of anything else
for _, q in { { 474, 419, "a small phone" }, { 667, 375, "a phone" }, { 844, 390, "a longer phone" }, { 1180, 820, "the iPad" }, { 1920, 1080, "a monitor" } } do
	e.view = require("@lune/roblox").Vector2.new(q[1], q[2])
	do local cx = e.cx e.cx = "client" e.signal(e.unwrap(e.camera), "changed:ViewportSize"):Fire() e.cx = cx end run(0.5)
	button() e:frame(1 / 60)
	local k = e:require(e.client.Look, "client").k
	local across, one = Menu.sizes()
	local wide, high = Deck.sizes()
	local pad = gui.Parent:FindFirstChild("Tape"):FindFirstChild("Pad")
	check(not pad.Visible, "   and your other buttons are out of the way")
	local boxes, low, over = {}, 0, 0
	for _, c in list():GetChildren() do
		if not e.unwrap(c):IsA("GuiObject") or not c.Visible then continue end
		local x, y, w, h = c.Position.X.Offset, c.Position.Y.Offset, c.Size.X.Offset + c.Size.X.Scale * Deck.wide() * k, c.Size.Y.Offset
		for _, o in boxes do if x < o[1] + o[3] - 0.01 and x + w > o[1] + 0.01 and y < o[2] + o[4] - 0.01 and y + h > o[2] + 0.01 then over += 1 end end
		table.insert(boxes, { x, y, w, h }) low = math.max(low, y + h)
		if x < 0 or x + w > Deck.wide() * k + 2 then over += 1 end
	end
	check(over == 0 and wide * k <= q[1] - 10 and high * k <= q[2] - 10 and list().CanvasSize.Y.Offset >= low and #boxes > #Spots.list + 6 and one * k >= 130, "on %s (%d x %d): %d next to each other, %.0f wide each, %.0f to scroll through, %d things, %d on top of another or beside it", q[3], q[1], q[2], across, one * k, low, #boxes, over)
	button() e:frame(1 / 60)
	check(pad.Visible, "   shut: there again")
end
-- rubbish instead of a number
local was = at(e.player)
for _, x in { 0, 99, -1, 1.5, 0 / 0, math.huge, "1", true, { 1 } } do e:say(Go, x) end
e:say(Go) run(0.5)
check((at(e.player) - was).Magnitude < 1, "rubbish does nothing")
-- somebody else
local told
e.toMate = function(name) if name == "Go" then told = true end end
e:join2("Friend") run(6)
local cx = e.cx e.cx = "server"
local r = table.pack(e.store(e.unwrap(Hello)).f(e.mate)) e.cx = cx
check(r[3] == nil and r[2] == 1, "somebody else is given no places")
was = at(e.mate)
for i = 1, #Spots.list do e:say2(Go, i) end -- (and "Remainder, now")
run(1)
check((at(e.mate) - was).Magnitude < 1 and not told, "somebody else asks for all the places: they stay where they are")
check(Spots.owner(e.player) and not Spots.owner(e.mate), "the owner is the owner, and nobody else is")
check(Spots.may(e.player) and not Spots.may(e.mate) and Spots.names(e.mate) == nil, "nobody else has the menu")
-- the owner lets somebody in: the next time they ask they get the list, and it works for them; taken off it, it is gone
local function ask() local cx = e.cx e.cx = "server" local r = table.pack(e.store(e.unwrap(Hello)).f(e.mate)) e.cx = cx return r[3] end
e.data.BackroomsTesters.list = "[" .. e.mate.UserId .. "]"
run(11) local list = ask()
check(list ~= nil and #list == #Spots.list and Spots.may(e.mate) and not Spots.owner(e.mate), "let in: they have the menu")
was = at(e.mate) e:say2(Go, 2) run(2)
check((at(e.mate) - was).Magnitude > 20, "and it takes them there")
e.data.BackroomsTesters.list = "[]"
-- the chat: a tester's own words are kept, and /nolog stops it
local Tapes = e:require(server.Tapes, "server")
local kept, write = {}, Tapes.write
Tapes.write = function(p, text) if text:find("^said") then table.insert(kept, text) end return write(p, text) end
local Said = e.game:GetService("ReplicatedStorage").Net.Said
local function types(word) local cx = e.cx e.cx = "server" for _, c in e.unwrap(e.game:GetService("TextChatService")):GetChildren() do if c.ClassName == "TextChatCommand" and c.PrimaryAlias == word then e.signal(c, "Triggered"):Fire({ UserId = e.mate.UserId }, word) end end e.cx = cx run(0.5) end
e.data.BackroomsTesters.list = "[" .. e.mate.UserId .. "]" run(11) ask()
e:say2(Said, "hello") run(1) e:say2(Said, 5) e:say2(Said, string.rep("a", 900)) run(1)
check(#kept == 2 and kept[1] == "said: hello" and #kept[2] == 206, "a tester writes something: it is in the notes (%d)", #kept)
types("/nolog") e:say2(Said, "secret") run(1) check(#kept == 2 and e.data.BackroomsTesters.quiet == "[" .. e.mate.UserId .. "]", "/nolog: nothing is kept any more, next time neither")
types("/log") e:say2(Said, "again") run(1) check(#kept == 3, "/log: it is again")
e.data.BackroomsTesters.list = "[]"
run(11) check(ask() == nil and not Spots.may(e.mate), "taken off the list: gone again")
e:say2(Said, "not a tester") run(1) check(#kept == 3, "somebody who is no tester: never kept")
was = at(e.mate) e:say2(Go, 4) run(1) check((at(e.mate) - was).Magnitude < 3, "and nothing happens any more")
e:leave2()
-- in the middle of being hunted: gone from under his nose, twice
button() e:frame(1 / 60) e:key("Eight", true) run(1)
local part = tonumber(require("@lune/process").env.PART or "1")
local hunts, t = 0, 0
while hunts < 2 and t < 900 do
	run(0.5) t += 0.5
	if Him.now.mode == "run" and Him.time - Him.now.since > 1 then
		hunts += 1
		local i = part * 2 - 2 + hunts
		local who = e.player.Character
		e:key("T", true) e:frame(1 / 60) e:key(({ "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight" })[i], true)
		run(12) t += 12
		local p = at(e.player)
		if e.player.Character ~= who then print("he had you before the button did, again", Him.now.mode) hunts -= 1 continue end
		check(i == 8 or Place.wet(p.X, p.Z), "left him mid-chase for %s: after 12 s he does %s, %.0f studs away", Spots.list[i].name, Him.now.mode, math.sqrt((p.X - Him.root.Position.X) ^ 2 + (p.Z - Him.root.Position.Z) ^ 2))
		e:key("T", true) e:frame(1 / 60) e:key("Eight", true) run(0.5)
	end
end
check(hunts == 2, "%d chases left", hunts)
-- and once he has you, there is no way out
local caught
while not caught and t < 1500 do run(0.1) t += 0.1 caught = Him.now.mode == "catch" end
if caught then
	run(0.3) was = at(e.player)
	check(not gui.Enabled, "caught: the menu is gone")
	e:say(Go, 1) run(0.5)
	check((at(e.player) - was).Magnitude < 30 and not Place.wet(at(e.player).X, at(e.player).Z), "caught: asking does nothing")
	run(12)
	check(gui.Enabled and not open(), "next tape: it is back")
else check(false, "he never got you") end
local n = 0 for _ in e.faults do n += 1 end
print("wrong", bad, "faults", n)
if bad + n > 0 then require("@lune/process").exit(1) end
