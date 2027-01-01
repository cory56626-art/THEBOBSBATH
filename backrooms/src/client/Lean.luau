--!strict
-- Looking round a corner without stepping out.  Hold the Lean button (or Q and E, which say themselves which way) and your head goes out sideways, as far as
-- there is room.  The button finds out by itself on which side there is something to see.  Your body stays where it is, and that is all he looks for.
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Lean = { now = 0, side = 0 } -- now: -1 all the way to the left, 1 to the right
local FAR, ROOM = 2.1, 0.55 -- studs your head goes out; studs it stays away from a wall
local held, left, right = false, false, false
local shown: (boolean) -> () = function() end

-- how much more you would see with your head out on that side
local function worth(x: number, z: number, yaw: number, side: number): number
	local rx, rz = math.cos(yaw) * side, -math.sin(yaw) * side
	local out = math.min(FAR, Place.reach(x, z, rx, rz, FAR + ROOM) - ROOM)
	if out < 0.5 then return -1 end
	local sum = 0
	for _, a in { 0, 0.35, 0.8 } do
		local dx, dz = -math.sin(yaw - a * side), -math.cos(yaw - a * side)
		sum += math.min(60, Place.reach(x + rx * out, z + rz * out, dx, dz, 60)) - math.min(60, Place.reach(x, z, dx, dz, 60))
	end
	return sum
end
function Lean.choose(x: number, z: number, yaw: number): number
	return worth(x, z, yaw, -1) > worth(x, z, yaw, 1) and -1 or 1
end
function Lean.stop()
	held, left, right = false, false, false
	shown(false)
end
function Lean.load(button: GuiButton?, show: (boolean) -> (), pressed: (InputObject) -> boolean)
	shown = show
	local finger: InputObject? = nil
	if button then
		button.InputBegan:Connect(function(i)
			if pressed(i) then
				held, finger, Lean.side = true, i, 0
				shown(true)
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(i, used)
		if used then return end
		if i.KeyCode == Enum.KeyCode.Q or i.KeyCode == Enum.KeyCode.ButtonL1 then left = true elseif i.KeyCode == Enum.KeyCode.E or i.KeyCode == Enum.KeyCode.ButtonR1 then right = true end
	end)
	-- wherever the finger is by then
	UserInputService.InputEnded:Connect(function(i)
		if i == finger or held and i.UserInputType == Enum.UserInputType.MouseButton1 then
			held, finger = false, nil
			shown(false)
		end
		if i.KeyCode == Enum.KeyCode.Q or i.KeyCode == Enum.KeyCode.ButtonL1 then left = false elseif i.KeyCode == Enum.KeyCode.E or i.KeyCode == Enum.KeyCode.ButtonR1 then right = false end
	end)
	UserInputService.WindowFocusReleased:Connect(Lean.stop)
	UserInputService.TextBoxFocused:Connect(Lean.stop)
end
-- once a frame.  can: you aren't running.  Says how far to the right your head goes, in studs
function Lean.step(dt: number, x: number, z: number, yaw: number, can: boolean): number
	local want = 0
	if can then
		if left ~= right then want = left and -1 or 1
		elseif held then
			if Lean.side == 0 then Lean.side = Lean.choose(x, z, yaw) end
			want = Lean.side
		end
	end
	Lean.now += (want - Lean.now) * (1 - math.exp(-dt * 8))
	if math.abs(Lean.now) < 0.002 then Lean.now = 0 return 0 end
	local s = Lean.now > 0 and 1 or -1
	-- never into a wall
	local room = math.max(0, Place.reach(x, z, math.cos(yaw) * s, -math.sin(yaw) * s, FAR + ROOM) - ROOM)
	return s * math.min(math.abs(Lean.now) * FAR, room)
end
return Lean
