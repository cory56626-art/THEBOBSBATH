--!strict
-- The camcorder's zoom.  A tap on the Zoom button (or Z, or the right mouse button held down) and the lens goes in, slowly, like a real one.
-- The further in it is the slower you look around, or you could never keep it on anything.  Running takes it out again.
local UserInputService = game:GetService("UserInputService")
local Keys = require(script.Parent:WaitForChild("Keys"))
local Zoom = { on = false, now = 0, go = 0 } -- now: 0 all the way out, 1 all the way in.  go: how fast the lens is moving just now, and out is less than 0 (you hear it: Motor)
Zoom.most = 3 -- times bigger.  It was 4.2, and too much
local IN, OUT = 1.15, 0.55 -- seconds from one end to the other
local shown: (boolean) -> () = function() end
local go = 0 -- how fast the lens is moving

function Zoom.set(on: boolean)
	if on == Zoom.on then return end
	Zoom.on = on
	shown(on)
end
-- out at once: a new tape, or the end of this one
function Zoom.stop()
	Zoom.set(false)
	Zoom.now, Zoom.go, go = 0, 0, 0
end
function Zoom.load(button: GuiButton?, show: (boolean) -> (), pressed: (InputObject) -> boolean)
	shown = show
	if button then
		button.InputBegan:Connect(function(i) if pressed(i) then Zoom.set(not Zoom.on) end end)
	end
	UserInputService.InputBegan:Connect(function(i, used)
		if used then return end
		if Keys.is(i, "zoom") then Zoom.set(not Zoom.on) elseif i.UserInputType == Enum.UserInputType.MouseButton2 then Zoom.set(true) end
	end)
	UserInputService.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton2 then Zoom.set(false) end end)
end
-- once a frame.  can: you aren't running.  Says how many times bigger everything is
function Zoom.step(dt: number, can: boolean): number
	if not can then Zoom.set(false) end
	-- a little motor: it gets going, and it slows down before the end
	local want = (Zoom.on and 1 or 0) - Zoom.now
	local speed = math.clamp(want * 5, -1.25 / OUT, 1.25 / IN)
	go += (speed - go) * (1 - math.exp(-dt * 14))
	Zoom.now = math.clamp(Zoom.now + go * dt, 0, 1)
	if not Zoom.on and Zoom.now < 0.002 then Zoom.now, go = 0, 0 end
	Zoom.go = Zoom.now > 0 and Zoom.now < 1 and go or 0
	return Zoom.most ^ Zoom.now
end
return Zoom
