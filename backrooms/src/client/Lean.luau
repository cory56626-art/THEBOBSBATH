--!strict
-- Looking round a corner without stepping out.  Hold one of the two Lean buttons (or Q and E) and your head goes out to that side, as far as there is room.
-- Nothing is guessed: left is left and right is right.  Your body stays where it is, and that is all he looks for.
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Ask = require(script.Parent:WaitForChild("Ask"))
local Lean = { now = 0 } -- now: -1 all the way to the left, 1 to the right
local FAR, ROOM = 2.1, 0.55 -- studs your head goes out; studs it stays away from a wall
local left, right = false, false -- a key is down
local held = 0 -- a button is: -1 the left one, 1 the right one
local shown: (number) -> () = function() end

function Lean.stop()
	held, left, right = 0, false, false
	shown(0)
end
function Lean.load(buttons: { [number]: GuiButton }, show: (number) -> (), pressed: (InputObject) -> boolean)
	shown = show
	local finger: InputObject? = nil
	for side, button in buttons do
		button.InputBegan:Connect(function(i)
			if pressed(i) then
				held, finger = side, i
				shown(side)
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(i, used)
		if used then return end
		if i.KeyCode == Enum.KeyCode.Q or i.KeyCode == Enum.KeyCode.ButtonL1 then left = true elseif i.KeyCode == Enum.KeyCode.E and Ask.shown == 0 or i.KeyCode == Enum.KeyCode.ButtonR1 then right = true end
	end)
	-- wherever the finger is by then
	UserInputService.InputEnded:Connect(function(i)
		if i == finger or held ~= 0 and i.UserInputType == Enum.UserInputType.MouseButton1 then
			held, finger = 0, nil
			shown(0)
		end
		if i.KeyCode == Enum.KeyCode.Q or i.KeyCode == Enum.KeyCode.ButtonL1 then left = false elseif i.KeyCode == Enum.KeyCode.E or i.KeyCode == Enum.KeyCode.ButtonR1 then right = false end
	end)
	UserInputService.WindowFocusReleased:Connect(Lean.stop)
	UserInputService.TextBoxFocused:Connect(Lean.stop)
end
-- once a frame.  can: you aren't running.  Says how far to the right your head goes, in studs
function Lean.step(dt: number, x: number, z: number, yaw: number, can: boolean): number
	local want = if not can then 0 elseif left ~= right then (left and -1 or 1) else held
	Lean.now += (want - Lean.now) * (1 - math.exp(-dt * 8))
	if math.abs(Lean.now) < 0.002 then Lean.now = 0 return 0 end
	local s = Lean.now > 0 and 1 or -1
	-- never into a wall
	local room = math.max(0, Place.reach(x, z, math.cos(yaw) * s, -math.sin(yaw) * s, FAR + ROOM) - ROOM)
	return s * math.min(math.abs(Lean.now) * FAR, room)
end
return Lean
