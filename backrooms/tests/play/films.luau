-- PLACE=game.rbxl PART=1 lune run tests/play/films.luau : your tapes.  1: what gets on them, and that nobody notices.  2: the television, the chairs, and that you have to watch all of it.
-- 3: kept for the next time, rubbish and cheating.  (What the pages look like: play/screens.luau)
local process, serde, fs, roblox = require("@lune/process"), require("@lune/serde"), require("@lune/fs"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local PART = tonumber(process.env.PART or "1")
local Roam_
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam) Roam.QUIETEST, Roam.QUIET = 9000, 9001 Roam_ = Roam end, uis = { KeyboardEnabled = true, MouseEnabled = true } })
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s, each) for i = 1, math.ceil(s * 60) do if each then each(i) end e:frame(1 / 60) end end
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Shared = RS.Shared
local Films, Facts, Telly, Reels = e:require(server.Films, "server"), e:require(Shared.Films, "client"), e:require(Shared.Telly, "client"), e:require(Shared.Reels, "client")
local Tv, Shelf, Him = e:require(e.client.Telly, "client"), e:require(e.client.Shelf, "client"), e:require(e.client.Him, "client")
local Deck = e.as(e:require(e.client.Deck, "client"))
local function page(name) return Deck.list(name) end
local Place, Office, Power = e:require(Shared.Place, "client"), e:require(Shared.Office, "client"), e:require(Shared.Power, "server")
local Brain, Still, Fam, Switch, Spots = e:require(server.Brain, "server"), e:require(server.Still, "server"), e:require(server.Familiar, "server"), e:require(server.Switch, "server"), e:require(server.Spots, "server")
Switch.FIRST, Switch.ALL = { 9000, 9001 }, { 9000, 9001 }
Spots.may = function(p) return p.UserId == e.player.UserId end
local function root(p) return e.unwrap((p or e.player).Character).HumanoidRootPart end
local function put(x, z, yaw) root().CFrame = CF.new(x, 3, z) if yaw then e.me.yaw = yaw end end
local function toward(x, z, tx, tz) return math.atan2(-(tx - x), -(tz - z)) end
local function book(p) return Films.book(p or e.player) end
local function press(name) for i, s in Spots.list do if s.name == name then e:say(RS.Net.Go, i) return end end error(name) end
local pg = e.unwrap(e.player:FindFirstChild("PlayerGui"))
local function click(b) assert(b, "no such button") local cx = e.cx e.cx = "client" e.signal(e.unwrap(b), "Activated"):Fire() e.cx = cx run(0.05) end
-- he stands where we want him
local spot = nil
local him
Roam_.step = function(_, h, now) him = h if spot then h.x, h.z = spot[1], spot[2] if h.mode ~= (spot[3] or "stand") or h.who ~= (spot[4] or 0) then h.who = spot[4] or 0 h:enter(spot[3] or "stand", now, "test") h.who = spot[4] or 0 end end return false end
Brain.update = function() end
Still.update = function(self) if Still.at then self.x, self.z = Still.at[1], Still.at[2] end end
Still.at = { Office.x + 20, Office.z + 20 }
run(6)
-- a long straight hallway
local hx, hz, dx, dz
for i = 14, 106 do for j = 14, 106 do
	local s = Place.spot(i, j)
	if hx or Place.wet(s[1], s[2]) or Office.inside(s[1], s[2]) or Power.level(s[1], s[2]) < 0.5 then continue end
	for _, d in { { 1, 0 }, { 0, 1 } } do if Place.reach(s[1], s[2], d[1], d[2], 200) > 70 and Power.level(s[1] + d[1] * 50, s[2] + d[2] * 50) > 0.5 then hx, hz, dx, dz = s[1], s[2], d[1], d[2] break end end
end end
local on = function(d) return hx + dx * d, hz + dz * d end
local ahead = toward(0, 0, dx, dz)
local function rate(seconds, what) local was = book()[what].sec run(seconds) return (book()[what].sec - was) / seconds end

if PART == 1 then
	local before = #pg:GetDescendants()
	-- (he has to be here at all: one step, and then he stands)
	put(hx, hz, ahead) spot = { hx + dx * 50, hz + dz * 50, "walk" } run(0.3) spot[3] = "halt" run(0.5)
	check(math.abs(rate(4, "him") - 1) < 0.1, "he is in your picture, 50 studs off: every second of it is on tape")
	e.me.yaw = ahead + math.pi run(0.5) check(rate(3, "him") == 0, "you look the other way: nothing")
	e.me.yaw = ahead + math.rad(75) run(0.5) check(rate(3, "him") == 0, "he is off to the side: nothing")
	e.me.yaw, e.me.pitch = ahead, -1.2 run(0.5) check(rate(3, "him") == 0, "you look at the floor: nothing") e.me.pitch = 0
	-- behind a wall
	local wx, wz
	for a = 0, 62 do local x, z = hx + math.cos(a / 10) * 40, hz + math.sin(a / 10) * 40 if not Place.clear(hx, hz, x, z) and not wx then wx, wz = x, z end end
	spot = { wx, wz, "halt" } e.me.yaw = toward(hx, hz, wx, wz) run(0.5) check(rate(3, "him") == 0, "there is a wall in between: nothing")
	-- he is after you: whichever way you look, and behind walls
	spot = { wx, wz, "run", e.player.UserId } e.me.yaw = ahead run(0.5) check(math.abs(rate(3, "him") - 1) < 0.12, "he is after you: it all counts, even behind you")
	spot = { wx, wz, "run", 99 } run(0.5) check(rate(3, "him") == 0, "after somebody else, and behind a wall: nothing")
	-- the dark
	local k = Power.at(hx, hz)
	spot = { hx + dx * 50, hz + dz * 50, "halt" } run(0.5)
	local cx = e.cx e.cx = "server" for q = 1, Power.count do Power.set(q, false, e.now) end e.cx = cx run(1)
	check(rate(3, "him") == 0, "no electricity and no flashlight: nothing (light there %.2f)", Power.level(hx + dx * 50, hz + dz * 50))
	e:key("F", true) e:key("F", false) run(1) check(math.abs(rate(3, "him") - 1) < 0.12, "with your flashlight on: there he is") e:key("F", true) e:key("F", false)
	cx = e.cx e.cx = "server" for q = 1, Power.count do Power.set(q, true, e.now) end e.cx = cx run(2)
	local shown = {} for _, d in pg:GetDescendants() do if d:IsA("GuiObject") and d.Visible and d.Name == "Card" then table.insert(shown, d.Name) end end
	check(#shown == 0 and not Deck.open and not book().him.tape, "%.0f seconds so far, and nothing has shown up on your screen", book().him.sec)
	-- thirty seconds
	spot = { hx + dx * 50, hz + dz * 50, "run", e.player.UserId }
	local t = 0
	while not book().him.tape and t < 40 do run(0.25) t += 0.25 end
	check(math.abs(book().him.sec - Facts.NEED) < 0.5, "a tape at %.1f seconds", book().him.sec)
	run(3) local card = Shelf.state().card check(not card.Visible, "he is still after you: you aren't told yet")
	spot = { hx + dx * 50, hz + dz * 50, "halt" } run(2) check(not card.Visible, "and not the moment he stops") run(2.5)
	check(card.Visible and Shelf.state().head.Text == "New tape" and card.Position.Y.Offset > 50, "then a card: %s. %s", Shelf.state().head.Text, Shelf.state().text.Text)
	run(7) check(not card.Visible, "and it goes away by itself")
	-- the Still Life, far away in the long room
	spot = { hx + dx * 50, hz + dz * 50, "halt" }
	local X = Office.x + 250 Still.at = { X, Office.z + 24 } put(X, Office.z + 148, 0) run(1)
	check(math.abs(rate(3, "still") - 1) < 0.12, "the Still Life at the far end of the hall: on tape") check(rate(1, "him") == 0, "and he isn't, he is somewhere else")
	-- the Familiar: nothing until it has turned
	put(hx, hz, ahead) spot = nil
	local fam_ do local update = Fam.update Fam.update = function(self, now, dt, ...) fam_ = self if Fam.hold then self.x, self.z = on(20) return end return update(self, now, dt, ...) end end
	press("Familiar, now") t = 0 while (not fam_ or fam_.mode ~= "here") and t < 30 do run(0.5) t += 0.5 end
	check(fam_ and fam_.mode == "here", "somebody you know is here") Fam.hold = true put(hx, hz, ahead) run(6)
	check(book().friend.sec == 0, "you have them in your picture for six seconds, and nothing says that there is anything to film")
	cx = e.cx e.cx = "server" fam_.who = e.player.UserId fam_:enter("turn", e.now) e.cx = cx run(1)
	check(book().friend.sec > 6, "until they turn: then it counts, with what you had already (%.1f)", book().friend.sec)
elseif PART == 2 then
	local T = Tv.state()
	press("Office, the TV") run(1.5)
	local p = root().CFrame.Position
	check((p.X - Telly.slot.Position.X) ^ 2 + (p.Z - Telly.slot.Position.Z) ^ 2 < 81, "the test menu puts you in front of it")
	check(T.gui.Enabled and T.word.Text == "NO TAPE" and T.lamp.Brightness > 1, "it is on, with nothing in it")
	e.signal(e.unwrap(T.slot), "Triggered"):Fire(e.player) run(0.3)
	check(Deck.open and page("tapes").Visible and page("tapes"):FindFirstChild("None"), "the button on it opens your tapes, and you have none")
	click(Deck.state().panel.Close) check(not Deck.open, "Done: shut")
	press("Give me every tape") run(0.5) Deck.show(true, "tapes") run(0.5)
	local row = page("tapes"):FindFirstChild("him") check(row and row:FindFirstChild("Play"), "all of them: each has a button that plays it")
	click(row.Play) run(0.6) check(not Deck.open and Tv.on == "him" and Tv.mine, "it is in, and the panel is out of the way")
	run(0.6) check(T.word.Text == "PLAY" and not T.sheets[1].Visible and not T.sheets[2].Visible, "snow first")
	-- every picture of it, in order, and the next sheet always under it
	local seen, wrong, loud, most, last = 0, 0, 0, 0, -1
	local long = Facts.long("him")
	e.me.yaw = toward(root().CFrame.Position.X, root().CFrame.Position.Z, Telly.glass.Position.X, Telly.glass.Position.Z)
	local since = e.now - 1.5
	while Tv.on == "him" and e.now - since < long + 6 do
		e:frame(1 / 60)
		local i = Facts.frame("him", Tv.u)
		if i and Tv.u > 0 then
			local n, top, under = i // 12, nil, nil
			for _, s in T.sheets do if s.ZIndex == 3 then top = s else under = s end end
			if not top or not top.Visible or top.Image ~= "rbxassetid://" .. Reels.him.sheets[n + 1] or top.ImageRectOffset.X ~= i % 12 % 3 * 341 or top.ImageRectOffset.Y ~= i % 12 // 3 * 256 then wrong += 1 end
			if Reels.him.sheets[n + 2] and (not under or under.Image ~= "rbxassetid://" .. Reels.him.sheets[n + 2]) then wrong += 1 end
			if i ~= last then seen += 1 last = i end
		end
		local v, c = 0, 0 for _, s in T.voices do v = math.max(v, s.Volume) c += 1 end
		loud, most = math.max(loud, v), math.max(most, c)
	end
	check(seen == #Reels.him.glow and wrong == 0, "%d pictures, one after the other, %d wrong", seen, wrong)
	check(loud > 0.3 and loud <= 4 and most >= 2, "and you hear it: %d sounds at once at most, %.2f the loudest", most, loud)
	check(next(T.voices) == nil and T.word.Text == "NO TAPE", "over: quiet, and blue again")
	run(0.5) check(book().him.known, "you have watched all of it: you know it now") run(4)
	check(Shelf.state().card.Visible and Shelf.state().head.Text == "You know it now", "and a card says so")
	-- half of it isn't enough
	local function play(kind) e:say(RS.Net.Films, "play", kind) run(1) end
	run(4) play("still") check(Tv.on == "still", "the next one") run(8) e.me.yaw += math.pi run(5) e.me.yaw -= math.pi run(Facts.long("still") - 10)
	check(Tv.on == nil and not book().still.known, "you looked away for five seconds: that doesn't count")
	play("still") run(6) put(Office.x + 250, Office.z + 148) run(1) check(Tv.on == nil, "you walk off: it stops")
	press("Office, the TV") run(1.5) play("still") run(3) e:say(RS.Net.Films, "stop") run(0.4) check(Tv.on == nil, "you can take it out")
	-- sitting
	local k = 0 for i, s in Telly.seats do if k == 0 and math.abs(s.x - Telly.glass.Position.X) < 2 then k = i end end
	local s = Telly.seats[k]
	put(s.x + 2, s.z - 3) run(0.5)
	local chair = T.chairs[k] check(chair.Enabled and chair.ActionText == "Sit", "a chair you can sit on")
	e.signal(e.unwrap(chair), "Triggered"):Fire(e.player) run(1.5)
	p = root().CFrame.Position
	check(root().Anchored and math.abs(p.X - s.x) < 0.6 and math.abs(p.Z - s.z) < 0.6 and Tv.seat == k, "you sit on it")
	local eye = e.camera.CFrame.Position check(eye.Y > 3.6 and eye.Y < 4.15, "your eyes are lower (%.2f)", eye.Y)
	local pose = e:require(Shared.Gait, "client")
	local open = 0 for _, c in T.chairs do if c.Enabled then open += 1 end end check(open == 0, "and there is no button to sit on another one")
	e.me.yaw = 1.2 run(0.1) e.me.follow = true play("still") local far = e.camera.FieldOfView run(5)
	local look = e.camera.CFrame.LookVector:Dot((Telly.glass.Position - e.camera.CFrame.Position).Unit)
	check(look > 0.998 and e.camera.FieldOfView < far / 2, "a film is on: the camcorder turns to it and goes in (%.1f degrees off, %.0f degrees wide)", math.deg(math.acos(math.min(1, look))), e.camera.FieldOfView)
	e.me.spin = 0.03 run(0.9) e.me.spin = nil run(0.2) look = e.camera.CFrame.LookVector:Dot((Telly.glass.Position - e.camera.CFrame.Position).Unit)
	check(look < 0.99, "you can still look round (%.0f degrees off)", math.deg(math.acos(math.clamp(look, -1, 1)))) run(3.5)
	look = e.camera.CFrame.LookVector:Dot((Telly.glass.Position - e.camera.CFrame.Position).Unit) check(look > 0.995, "and then it goes back to it")
	while Tv.on do run(0.25) end run(0.5) check(book().still.known, "watched it sitting down: you know that one too")
	e.me.follow = nil e.me.pitch = 0 e.me.move = V.new(0, 0, 1) run(0.8) e.me.move = V.new(0, 0, 0) run(0.3)
	check(not root().Anchored and Tv.seat == nil and Place.clear(root().CFrame.Position.X, root().CFrame.Position.Z, root().CFrame.Position.X, root().CFrame.Position.Z, 0.5), "you walk: you are up again, and not in a chair")
	-- the power fails
	play("friend") check(Tv.on == nil, "from back there you don't reach the recorder") press("Office, the TV") run(1.5) play("friend") run(2) check(Tv.on == "friend", "one more") local cx = e.cx e.cx = "server" Power.set(Power.at(Telly.glass.Position.X, Telly.glass.Position.Z), false, e.now) e.cx = cx run(1)
	check(Tv.on == nil and not T.gui.Enabled and T.lamp.Brightness == 0, "the power fails: it is dead")
elseif PART == 3 then
	local N = RS.Net.Films
	-- nobody gets anything by asking for it
	for _, x in { "play", "him", 5, true, 0 / 0 } do e:say(N, x, "him") e:say(N, "play", x) run(0.3) end
	for _, x in { 0, 1, -1, 999, 1.5, 0 / 0, "1", true } do e:say(RS.Net.Sit, x) run(0.3) end
	check(Films.on == nil and not root().Anchored, "rubbish does nothing, and nobody sits down from the other end of the building")
	check(not book().him.tape, "no tape")
	press("Give me every tape") run(0.5) check(book().him.tape and not book().him.known, "the test menu gives you all of them, and you still have to watch them")
	e:say(N, "play", "him") run(0.5) check(Films.on == nil, "but not from here")
	-- somebody else
	e:join2("Friend") run(6)
	local mine = book(e.mate)
	for i, s in Spots.list do if s.tapes then e:say2(RS.Net.Go, i) end end run(0.5) check(not mine.him.tape, "nobody else gets them from the test menu")
	press("Office, the TV") run(1)
	local at = root().CFrame.Position
	root(e.mate).CFrame = CF.new(at + V.new(3, 0, 4)) * CF.Angles(0, 0, 0) run(1)
	e:say2(N, "play", "him") run(0.5) check(Films.on == nil, "no tape, no film")
	e:say(N, "play", "him") run(0.5) check(Films.on and Films.on.who == e.player, "yours is on")
	run(0.3) e:say2(N, "stop") run(0.5) check(Films.on ~= nil, "nobody else takes it out")
	run(Facts.long("him") + 1) check(book().him.known and not mine.him.known, "you know it now.  They have seen it too, but it isn't on a tape of theirs")
	-- a seat is taken
	e:say(RS.Net.Sit, 10) run(0.5) local s = Telly.seats[10] put(s.x, s.z - 3) run(0.3) e:say(RS.Net.Sit, 10) run(0.5) check(root().Anchored, "you sit")
	root(e.mate).CFrame = CF.new(s.x + 2, 3, s.z - 3) run(0.3) e:say2(RS.Net.Sit, 10) run(0.5) check(not root(e.mate).Anchored, "and nobody sits on you")
	-- he gets you while you sit there
	Still.at = nil
	-- and it is all there the next time
	run(21) local kept = e.data.BackroomsFilms and e.data.BackroomsFilms[tostring(e.player.UserId)]
	check(kept ~= nil, "written down") if kept then local b = serde.decode("json", kept) check(b.him.known and b.still.tape and b.him.sec >= 30 and not b.still.known, "with everything in it") end
	Films.close(e.player) Films.open(e.player) run(0.5) check(book().him.known and book().still.tape, "you come back: still there")
	-- Roblox doesn't answer: nothing may be lost
	Films.close(e.player) run(1)
	local bytes = e.data.BackroomsFilms[tostring(e.player.UserId)]
	e.down = true
	Films.open(e.player) run(1) Films.add(e.player, "him", 2, e.now) Films.caught(e.player, "him", e.now) Films.close(e.player) run(1)
	e.down = false run(0.5)
	local now_ = e.data.BackroomsFilms[tostring(e.player.UserId)]
	check(now_ == bytes, "no answer from Roblox: nothing is written over it") if now_ ~= bytes then print(bytes, now_) end
	Films.open(e.player) run(1) check(book().him.known, "and the next time it is all there")
end
local n = 0 for k, v in e.faults do n += 1 end
print("wrong", bad, "faults", n)
if bad + n > 0 then process.exit(1) end
