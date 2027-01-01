-- PLACE=game.rbxl PART=1 lune run tests/play/legs.luau (1: fingers and keys, 2: a gamepad, 3 and 4: hammering everything at random) : do you run when you ask for it, only then, and never faster than you should?
local process = require("@lune/process")
local part = tonumber(process.env.PART or "1")
local e = require("./world")(process.env.PLACE or "game.rbxl", part == 2 and { uis = { TouchEnabled = false, GamepadEnabled = true } } or nil)
local roblox = require("@lune/roblox")
local V, E = roblox.Vector3, roblox.Enum
local Shared = e.game:GetService("ReplicatedStorage").Shared
local Pace = e:require(Shared.Pace, "client")
e:require(e.game:GetService("ServerScriptService").Server.Brain, "server").sees = function() return false end
local bad = 0
local function check(ok, ...) if not ok then bad += 1 end print((ok and "ok     " or "WRONG  ") .. string.format(...)) end
local fastest = 0
local function speed() local h = e.player.Character:FindFirstChildOfClass("Humanoid") return h.WalkSpeed end
local function run(s) for _ = 1, math.ceil(s * 60) do e:frame(1 / 60) fastest = math.max(fastest, speed()) end end
local function walk(on) e.me.move = on and V.new(1, 0, 0) or V.new(0, 0, 0) end
local function breathe() walk(false) e:key("LeftShift", false) run(9) end -- all of it back
local function is(v, ...) check(math.abs(speed() - v) < 0.6, "%s: %.1f, should be %d", string.format(...), speed(), v) end
local button = e.player:FindFirstChild("PlayerGui"):FindFirstChild("Run", true)
local uis = "UserInputService"
local function finger() return { UserInputType = E.UserInputType.Touch, UserInputState = E.UserInputState.Begin, KeyCode = E.KeyCode.Unknown, Position = V.zero, Delta = V.zero } end
local function onto(f) local cx = e.cx e.cx = "client" e.signal(e.unwrap(button), "InputBegan"):Fire(f) e.cx = cx end
local function tap() local f = finger() e:fire(uis, "InputBegan", f, true) onto(f) run(0.08) f.UserInputState = E.UserInputState.End e:fire(uis, "InputEnded", f, true) end
local function slide(mark) -- a finger that came down somewhere else, looks around, and passes the button on its way
	local f = finger() e:fire(uis, "InputBegan", f, false) run(0.3) if mark then f.UserInputState = E.UserInputState.Change end onto(f) run(0.2)
	f.UserInputState = E.UserInputState.End e:fire(uis, "InputEnded", f, false)
end
local function rest() breathe() walk(true) run(1) end
run(1)
if part == 1 then
	rest() is(Pace.walk, "walking")
	e:key("LeftShift", true) run(1) is(Pace.run, "Shift held") e:key("LeftShift", false) run(1) is(Pace.walk, "Shift let go")
	tap() run(1) is(Pace.run, "Run pressed") run(3) is(Pace.run, "still going") walk(false) run(1) walk(true) run(1) is(Pace.walk, "after a stop")
	tap() run(1) tap() run(1) is(Pace.walk, "Run pressed twice")
	rest() slide(true) run(1) is(Pace.walk, "looking round, a finger over the button")
	rest() slide(false) run(1) is(Pace.walk, "the same, if Roblox doesn't say it's an old finger")
	rest() tap() run(1) slide(true) run(1) is(Pace.run, "running, a finger over the button")
	local quick = finger() rest() e:fire(uis, "InputBegan", quick, true) quick.UserInputState = E.UserInputState.Change onto(quick) run(1) is(Pace.run, "a quick tap that is moving already")
	rest() walk(false) e:key("LeftShift", true) run(1.5) walk(true) run(1) is(Pace.run, "Shift first, then go")
	rest() e:key("LeftShift", true) run(1) e:fire(uis, "TextBoxFocused", {}) run(1) is(Pace.walk, "chat opened while running, Shift never let go")
	rest() e:key("LeftShift", true) run(1) e:fire(uis, "WindowFocusReleased") run(1) is(Pace.walk, "another app opened while running")
	rest() e:key("LeftShift", true) run(0.5) tap() run(1) is(Pace.walk, "Shift held and Run pressed") e:key("LeftShift", false) run(1) is(Pace.walk, "and Shift let go")
	rest() tap() run(0.5) e:key("LeftShift", true) run(0.5) is(Pace.run, "Run pressed and then Shift") e:key("LeftShift", false) run(1) is(Pace.walk, "and Shift let go")
elseif part == 2 then
	-- as on a console: no touching, only a stick you press
	rest() e:key("ButtonL3", true) e:key("ButtonL3", false) run(1) is(Pace.run, "stick pressed") walk(false) run(1) walk(true) run(1) is(Pace.walk, "after a stop")
else
	math.randomseed(part * 7)
	local wrong, going, stopped, quiet = 0, true, 0, 0
	for _ = 1, 60 * 45 do
		local q = math.random(140)
		if q == 1 then e:key("LeftShift", true) elseif q == 2 then e:key("LeftShift", false) elseif q == 3 then tap() elseif q == 4 then slide(math.random() < 0.5) elseif q == 5 then going = not going walk(going) elseif q == 6 then e:key("ButtonL3", true) elseif q == 7 then e:fire(uis, "TextBoxFocused", {}) end
		run(1 / 60)
	end
	rest() is(Pace.walk, "after 45 s of everything at once")
end
check(fastest <= Pace.run + 0.01, "never faster than %d: %.1f at most", Pace.run, fastest)
if part == 1 then
	-- dragged along faster than anybody can run: the notes have to catch it
	walk(false) run(1)
	local root = e.player.Character.HumanoidRootPart
	for _ = 1, 30 do root.CFrame = root.CFrame + V.new(31 / 60, 0, 0) run(1 / 60) end
	run(16) e:leave() run(3)
	local line = nil
	for _, tape in e.data.BackroomsTapes or {} do for _, l in require("@lune/serde").decode("json", tape).lines do if l:find("ran %d+%%") then line = l end end end
	local v = line and tonumber(line:match("fastest ([%d.]+)"))
	check(v ~= nil and math.abs(v - 31) < 1.5 and line:find("slid over the button %d") ~= nil, "the notes say: %s", tostring(line))
end
print(bad == 0 and "all right" or bad .. " WRONG")
