--!strict
-- Walking or running?  Shift (held down; which key that is you can change, Keys), the Run button and a gamepad's left stick (a press, until you stand still) all end up here.
-- Roblox also tells a button about a finger that only slides over it while you look around, and that used to switch the running on or off by
-- itself.  A finger counts here only if it came down on the button.
-- C, the Crouch button and a gamepad's right stick put you on your knees and up again.  Running gets you up too, unless there is a wall over your head.
local UserInputService = game:GetService("UserInputService")
local Keys = require(script.Parent:WaitForChild("Keys"))
local STILL = 0.35 -- seconds of standing still that end a run started with a press
local Legs = { running = false, low = false, hold = true, kneel = false } -- hold: you run while the key is down; if not, a press starts it and a press ends it.  kneel: the same for crouching
local shown: (boolean) -> () = function() end
local knelt: (boolean) -> () = function() end
local under = false -- there is a wall right over you
local shift, press = false, false -- the two ways to run
local still = 0
local rise = false -- you have let go of the key, and a wall kept you down
local down: { [InputObject]: number } = {} -- since when each finger is on the screen
local count = { shift = 0, press = 0, slid = 0 }
local ran, whole, most, clock = 0, 0, 0, 0
local trail: { { at: number, x: number, z: number } } = {}

local function settle()
	local on = (shift or press) and not Legs.low
	if on ~= Legs.running then
		Legs.running = on
		shown(on)
	end
end
function Legs.stop()
	under = false
	shift, press, still = false, false, 0
	settle()
end
function Legs.crouch(low: boolean)
	if low == Legs.low or not low and under then return end
	Legs.low = low
	if low then press = false end
	knelt(low)
	settle()
end

-- a finger that came down on a button, and didn't just slide there
function Legs.pressed(i: InputObject): boolean
	if i.UserInputType ~= Enum.UserInputType.Touch then return i.UserInputType == Enum.UserInputType.MouseButton1 end
	-- (by the time this runs a quick finger may already be marked as moving, so go by when it came down)
	local since = down[i]
	if since and os.clock() - since > 0.03 or not since and i.UserInputState ~= Enum.UserInputState.Begin then
		count.slid += 1
		return false
	end
	return true
end

function Legs.load(button: GuiButton?, show: (boolean) -> (), low: GuiButton?, showLow: (boolean) -> ())
	shown, knelt = show, showLow
	if low then
		low.InputBegan:Connect(function(i) if Legs.pressed(i) then Legs.crouch(not Legs.low) end end)
	end
	if button then
		button.InputBegan:Connect(function(i)
			if not Legs.pressed(i) then return end
			count.press += 1
			press, shift, still = not Legs.running, false, 0
			if press then Legs.crouch(false) end
			settle()
		end)
	end
	UserInputService.InputBegan:Connect(function(i, used)
		if i.UserInputType == Enum.UserInputType.Touch then
			down[i] = os.clock()
		elseif not used and not Keys.pad(i, "run") and Keys.is(i, "run") then
			count.shift += 1
			if Legs.hold then shift = true else press, still = not press, 0 end
			if shift or press then Legs.crouch(false) end
			settle()
		elseif not used and Keys.is(i, "run") then
			count.press += 1
			press, still = true, 0
			Legs.crouch(false)
			settle()
		elseif not used and Keys.is(i, "crouch") then
			rise = false
			Legs.crouch(Legs.kneel or not Legs.low)
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch then
			down[i] = nil
		elseif not Keys.pad(i, "run") and Keys.up(i, "run") then
			if Legs.hold then Legs.stop() end
		elseif Legs.kneel and Keys.up(i, "crouch") then
			-- up again, as soon as there is room over your head
			rise = Legs.low
		end
	end)
	-- a key let go of while you type or while the game isn't in front is never heard of
	UserInputService.TextBoxFocused:Connect(Legs.stop)
	UserInputService.WindowFocusReleased:Connect(Legs.stop)
	table.insert(Keys.changed, Legs.stop)
end

-- once a frame.  going: you are pushing the stick or a key
function Legs.step(dt: number, going: boolean, x: number, z: number, hole: boolean)
	under = hole
	if rise and not under then
		rise = false
		Legs.crouch(false)
	end
	still = going and 0 or still + dt
	if press and still > STILL then
		press = false
		settle()
	end
	whole += dt
	clock += dt
	if Legs.running and going then ran += dt end
	-- how fast you really move over the floor, over a quarter of a second; being put somewhere else doesn't count
	local last = trail[#trail]
	if last and (x - last.x) ^ 2 + (z - last.z) ^ 2 > 36 then table.clear(trail) end
	table.insert(trail, { at = clock, x = x, z = z })
	while clock - trail[1].at > 0.3 do table.remove(trail, 1) end
	local first = trail[1]
	if clock - first.at > 0.2 then most = math.max(most, math.sqrt((x - first.x) ^ 2 + (z - first.z) ^ 2) / (clock - first.at)) end
end

-- for the notes: what happened since the last time
function Legs.note(): string
	local s = string.format("ran %.0f%%, fastest %.1f, shift %d, button %d, slid over the button %d", whole > 0 and ran / whole * 100 or 0, most, count.shift, count.press, count.slid)
	ran, whole, most = 0, 0, 0
	count.shift, count.press, count.slid = 0, 0, 0
	return s
end
return Legs
