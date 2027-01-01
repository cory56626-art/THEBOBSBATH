-- PLACE=game.rbxl lune run tests/play/options.luau [PANEL.json] : the settings button, by finger and by key.  Every switch does what it says, keys can be changed, and it is all still there next time
local process, roblox = require("@lune/process"), require("@lune/roblox")
local e = require("./world")(process.env.PLACE or "game.rbxl", { uis = { KeyboardEnabled = true, MouseEnabled = true } })
local E, V = roblox.Enum, roblox.Vector3
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) end end
local server = e.game:GetService("ServerScriptService").Server
local Brain = e:require(server.Brain, "server")
Brain.sees = function() return false end
local Kept = e:require(server.Kept, "server")
local C = {} for _, n in { "Options", "Keys", "Vhs", "Motor", "Eyes", "Legs", "Lean", "Torch", "Zoom", "Screen", "Ask", "Menu" } do C[n] = e:require(e.client[n], "client") end
local Shared = e.game:GetService("ReplicatedStorage").Shared
local Wishes = e:require(Shared.Wishes, "client")
run(2)
local pg = e.unwrap(e.player:FindFirstChild("PlayerGui"))
local gui = pg:FindFirstChild("Options")
local panel, list = gui.Panel, gui.Panel.List
local function click(b) assert(b, "no such button") local cx = e.cx e.cx = "client" e.signal(b, "Activated"):Fire() e.cx = cx run(0.05) end
local function tap(k) e:key(k, true) run(0.05) e:key(k, false) run(0.05) end
local icon = function() return e.unwrap(e.game:GetService("UserInputService").MouseIcon) end
local ids = require("@lune/serde").decode("json", require("@lune/fs").readFile("assets/ids.json"))
-- open and shut
check(gui.Enabled and not panel.Visible, "a button, and nothing else")
check(icon() == "rbxassetid://" .. ids.faint, "the pointer is the faint one")
click(gui.Settings) check(panel.Visible and gui.Settings.Text == "Close" and icon() == "rbxassetid://" .. ids.dot, "pressed: there it is, with a pointer you can see")
click(panel.Close) check(not panel.Visible and icon() == "rbxassetid://" .. ids.faint, "Done: gone")
tap("Tab") check(panel.Visible, "Tab opens it") tap("Tab") check(not panel.Visible, "and shuts it") tap("Tab")
-- the switches
local L = e.game:GetService("Lighting")
local tape, blur, over = L:FindFirstChild("Tape"), L:FindFirstChild("Soft"), pg:FindFirstChild("Vhs")
check(C.Vhs.on and over.Enabled and tape.Enabled, "the VHS filter is on at first")
local function loud() local n = 0 for _, v in C.Motor.state() do if v.s.IsPlaying then n += v.s.Volume end end return n end
-- (how loud a slider lets something be: every group it is in)
local SS = e.unwrap(e.game:GetService("SoundService"))
local function through(g) local v = 1 while g and g:IsA("SoundGroup") do v *= g.Volume g = g.Parent end return v end
run(2) check(loud() > 1 and C.Motor.much == 1, "and the camcorder buzzes (%.2f)", loud())
local buzz = SS.Everything.Camcorder
check(math.abs(through(buzz) - 0.4) < 1e-6, "at less than half of what it was (%.2f)", through(buzz))
local least, most = 9, 0
for _ = 1, 60 * 20 do run(1 / 60) least, most = math.min(least, loud()), math.max(most, loud()) end
check(least > 0.5 and most < 3.5, "for 20 s without a gap: %.2f to %.2f", least, most)
click(list.vhs.Press) run(0.1) check(not C.Vhs.on and not over.Enabled and not tape.Enabled and not blur.Enabled, "switched off: nothing of it is left")
click(list.vhs.Press) run(0.2) check(over.Enabled and blur.Enabled, "and on again")
-- a slider, by finger
local function drag(row, u)
	local track = row.Track
	local line = track:FindFirstChildWhichIsA("Frame")
	local at, size = e.wrap(line).AbsolutePosition, e.wrap(line).AbsoluteSize
	local f = { UserInputType = E.UserInputType.Touch, UserInputState = E.UserInputState.Begin, KeyCode = E.KeyCode.Unknown, Position = V.new(at.X + size.X * 0.5, at.Y, 0), Delta = V.zero }
	local cx = e.cx e.cx = "client" e.signal(track, "InputBegan"):Fire(f) e.cx = cx run(0.05)
	f.Position = V.new(at.X + size.X * u, at.Y, 0) e:fire("UserInputService", "InputChanged", f, true) run(0.05)
	e:fire("UserInputService", "InputEnded", f, true) run(0.05)
	return f
end
-- the volume
drag(list.buzz, 0) run(1) check(loud() == 0 and through(buzz) == 0, "the buzz all the way down: silent")
drag(list.buzz, 1) run(1.5) check(loud() > 1 and through(buzz) == 1, "all the way up: as loud as it used to be")
drag(list.him, 0.5) check(math.abs(through(SS.Everything.Monsters) - 0.5) < 1e-6 and through(SS.Everything.Footsteps) == 1, "monsters at half, and nothing else")
drag(list.steps, 0) check(through(SS.Everything.Footsteps) == 0 and through(buzz) == 1, "no footsteps")
drag(list.loud, 0.25) check(math.abs(through(SS.Everything.Monsters) - 0.125) < 1e-6 and math.abs(through(buzz) - 0.25) < 1e-6, "everything at a quarter: all of it")
-- and there is nothing anywhere that no slider reaches
do
	local out = {}
	local function look(i) for _, d in i:GetDescendants() do if d:IsA("Sound") then local g = d.SoundGroup while g and g.Parent and g.Parent:IsA("SoundGroup") do g = g.Parent end if not g or g ~= SS.Everything then out[d.Name] = (out[d.Name] or 0) + 1 end end end end
	look(SS) look(e.unwrap(workspace or e.game:GetService("Workspace")))
	local names = {} for n, c in out do table.insert(names, n .. " " .. c) end
	check(#names == 0, "every sound in the game is on a slider%s", #names > 0 and ", but not " .. table.concat(names, ", ") or "")
end
drag(list.loud, 1) drag(list.him, 1) drag(list.steps, 1) drag(list.buzz, 0.4) run(1)
local f = drag(list.turn, 1) check(math.abs(C.Options.wishes.turn - 2.5) < 1e-6 and C.Eyes.turn == C.Options.wishes.turn, "look speed all the way up: %.1f", C.Eyes.turn)
f.Position = V.new(0, 0, 0) e:fire("UserInputService", "InputChanged", f, true) run(0.05) check(C.Eyes.turn > 2, "a finger that has let go moves nothing")
drag(list.turn, 0) check(math.abs(C.Eyes.turn - 0.3) < 1e-6, "all the way down: %.1f", C.Eyes.turn)
drag(list.sway, 0) check(C.Eyes.sway == 0, "no camera shake")
drag(list.size, 1) check(math.abs(pg.Tape.Pad:FindFirstChildOfClass("UIScale").Scale - 1.4) < 1e-6, "bigger buttons")
-- how fast you turn
local function turned(k) C.Eyes.turn = k e.me.yaw = 0 run(0.3) local cam = e.unwrap(e.camera) local a = cam.CFrame.LookVector e.me.spin = 0.01 for _ = 1, 20 do e:frame(1 / 60) end e.me.spin = nil local b = cam.CFrame.LookVector return math.acos(math.clamp(a.X * b.X + a.Z * b.Z, -1, 1)) end
local one, two, half = turned(1), turned(2), turned(0.5)
check(math.abs(two / one - 2) < 0.15 and math.abs(half / one - 0.5) < 0.1, "the same push of your thumb: %.2f, %.2f at twice the speed, %.2f at half", one, two, half)
C.Eyes.turn = 1
-- keys
local function pick(what, name) click(list["Key " .. what].Pick) check(list["Key " .. what].Pick.Text == "Press a key" and C.Keys.busy, "%s: waits for a key", what) e:key(name, true) run(0.1) e:key(name, false) run(0.1) end
pick("light", "G")
check(list["Key light"].Pick.Text == "G" and not C.Torch.on and not C.Keys.busy, "the flashlight is on G, and picking it didn't switch it on")
tap("F") check(not C.Torch.on, "F does nothing any more") tap("G") check(C.Torch.on, "G does") tap("G")
pick("run", "C") check(list["Key crouch"].Pick.Text == "Left Shift" and not C.Legs.low and not C.Legs.running, "running on C: crouching gets Shift")
e:key("C", true) run(0.2) check(C.Legs.running and not C.Legs.low, "C runs") e:key("C", false) run(0.1) check(not C.Legs.running, "until you let go")
tap("LeftShift") check(C.Legs.low, "Shift crouches") tap("LeftShift") check(not C.Legs.low, "and up")
click(list["Key zoom"].Pick) e:key("W", true) run(0.05) check(C.Keys.busy and C.Options.wishes.keys.zoom == "Z", "W is for walking: it waits for another one") click(list["Key zoom"].Pick) check(not C.Keys.busy and not C.Zoom.on, "pressed again: never mind") run(0.1)
click(list["Key options"].Pick) e:key("P", true) run(0.1) check(panel.Visible, "its own key: it stays open") tap("Tab") check(panel.Visible, "Tab is free now") tap("P") check(not panel.Visible, "P shuts it") tap("P")
-- press instead of hold
click(list.hold.Press) e.me.move = V.new(0, 0, -1) tap("C") run(0.3) check(C.Legs.running, "without holding: a press and you run") run(1) tap("C") run(0.1) check(not C.Legs.running, "another one and you walk") e.me.move = V.zero
click(list.kneel.Press) e:key("LeftShift", true) run(0.3) check(C.Legs.low, "hold to crouch: down") e:key("LeftShift", false) run(0.3) check(not C.Legs.low, "let go: up")
-- the test menu is only in the list for those who have it
check(list["Key test"].Visible == (pg:FindFirstChild("Menu") ~= nil), "the key of the test menu: only if you have one")
-- the server has it, in a shape that fits
run(8)
local me = e.unwrap(e.player)
local saved
do local cx = e.cx e.cx = "server" saved = Kept.of(e.player) e.cx = cx end
check(saved and saved.keys.run == "C" and saved.keys.light == "G" and saved.sway == 0 and saved.hold == false, "the server has kept it all")
-- back to how it was
click(list.Again.Reset) run(0.2)
check(C.Options.wishes.keys.run == "LeftShift" and C.Eyes.sway == 1 and C.Legs.hold and not C.Legs.kneel and list["Key light"].Pick.Text == "F", "everything back")
-- what was kept comes back, unless you were faster
local w = Wishes.fresh() w.vhs = false
C.Options.take(w) check(C.Vhs.on, "you have changed something already: what the server sends comes too late")
-- while he has you there are no settings
C.Options.play(false) check(not gui.Enabled and not panel.Visible, "while he has you: gone") C.Options.play(true)
click(gui.Settings)
local out = process.args[1]
if out then
	local rows = {}
	local function dump(i, x, y, w, h, clip)
		if i:IsA("GuiObject") and not i.Visible then return end
		if i:IsA("GuiObject") then
			local c, s = i:FindFirstChildOfClass("UICorner"), i:FindFirstChildOfClass("UIStroke")
			local function rgb(q) return { math.round(q.R * 255), math.round(q.G * 255), math.round(q.B * 255) } end
			local text = i:IsA("TextLabel") or i:IsA("TextButton")
			table.insert(rows, { name = i.Name, x = x, y = y, w = w, h = h, back = rgb(i.BackgroundColor3), a = 1 - i.BackgroundTransparency, r = c and (c.CornerRadius.Scale * math.min(w, h) + c.CornerRadius.Offset) or 0, text = text and i.Text or nil, size = text and i.TextSize or nil, color = text and rgb(i.TextColor3) or nil, ta = text and 1 - i.TextTransparency or nil, al = text and i.TextXAlignment.Name or nil, va = text and i.TextYAlignment.Name or nil, bold = text and (select(2, pcall(function() return tostring(i.FontFace.Weight) end))):find("Medium") ~= nil or nil, edge = s and rgb(s.Color) or nil, clip = clip })
		end
		local lay, at = i:FindFirstChildOfClass("UIListLayout"), 0
		local kids = i:GetChildren()
		if lay then table.sort(kids, function(a, b) return (a:IsA("GuiObject") and a.LayoutOrder or -1) < (b:IsA("GuiObject") and b.LayoutOrder or -1) end) clip = { x, y, w, h } end
		for _, k in kids do
			if k:IsA("GuiObject") then
				local kw, kh = k.Size.X.Scale * w + k.Size.X.Offset, k.Size.Y.Scale * h + k.Size.Y.Offset
				local m = k:FindFirstChildOfClass("UISizeConstraint") if m then kw, kh = math.min(kw, m.MaxSize.X), math.min(kh, m.MaxSize.Y) end
				if lay then if k.Visible then dump(k, x, y + at, kw, kh, clip) at += kh end
				else dump(k, x + k.Position.X.Scale * w + k.Position.X.Offset - k.AnchorPoint.X * kw, y + k.Position.Y.Scale * h + k.Position.Y.Offset - k.AnchorPoint.Y * kh, kw, kh, clip) end
			end
		end
	end
	local W, H = tonumber(process.args[2] or "1180"), tonumber(process.args[3] or "820")
	for _, n in { "Tape", "Options", "Menu" } do local g = pg:FindFirstChild(n) if g then dump(g, 0, 0, W, H, nil) end end
	require("@lune/fs").writeFile(out, require("@lune/serde").encode("json", { w = W, h = H, rows = rows }))
end
print("wrong", bad, "faults", #e.faults)
if bad > 0 or #e.faults > 0 then for _, q in e.faults do print(q) end error("no") end
