--!strict
-- Looking round a corner without stepping out.  Hold the Lean button and push the stick to one side: your feet stay where they are, and your head goes out to that side, as far as there
-- is room.  With a keyboard it is Q and E.  Your body stays where it is, and that is all he looks for.
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Ask = require(script.Parent:WaitForChild("Ask"))
local Keys = require(script.Parent:WaitForChild("Keys"))
local Lean = { now = 0, held = false } -- now: -1 all the way to the left, 1 to the right.  held: the button is down, so the stick is for leaning
local FAR, ROOM = 2.1, 0.55 -- studs your head goes out; studs it stays away from a wall
local left, right = false, false -- a key is down
local push = 0 -- how far the stick is pushed to the side while the button is down
local shown: (boolean) -> () = function() end

local function hold(on: boolean)
	if on == Lean.held then return end
	Lean.held, push = on, 0
	shown(on)
end
function Lean.stop()
	left, right = false, false
	hold(false)
end
function Lean.load(button: GuiButton?, show: (boolean) -> (), pressed: (InputObject) -> boolean)
	shown = show
	local finger: InputObject? = nil
	if button then
		button.InputBegan:Connect(function(i)
			if pressed(i) then
				finger = i
				hold(true)
			end
		end)
	end
	UserInputService.InputBegan:Connect(function(i, used)
		if used then return end
		-- a key that also opens things only leans while there is nothing to open
		if Ask.shown > 0 and Keys.is(i, "use") then return end
		if Keys.is(i, "left") then left = true elseif Keys.is(i, "right") then right = true end
	end)
	-- wherever the finger is by then
	UserInputService.InputEnded:Connect(function(i)
		if i == finger or Lean.held and i.UserInputType == Enum.UserInputType.MouseButton1 then
			finger = nil
			hold(false)
		end
		if Keys.up(i, "left") then left = false elseif Keys.up(i, "right") then right = false end
	end)
	UserInputService.WindowFocusReleased:Connect(Lean.stop)
	UserInputService.TextBoxFocused:Connect(Lean.stop)
	table.insert(Keys.changed, Lean.stop)
end
-- where the stick is pushed, seen from where you look: this much of it is to the right.  Before Lean.step
function Lean.stick(go: Vector3, yaw: number)
	local side = go.X * math.cos(yaw) - go.Z * math.sin(yaw)
	-- (a thumb never goes exactly sideways, and a little of it is nothing)
	push = Lean.held and math.abs(side) > 0.3 and math.clamp(side * 1.25, -1, 1) or 0
end
-- once a frame.  can: you aren't running.  Says how far to the right your head goes, in studs
function Lean.step(dt: number, x: number, z: number, yaw: number, can: boolean): number
	local want = if not can then 0 elseif left ~= right then (left and -1 or 1) else push
	Lean.now += (want - Lean.now) * (1 - math.exp(-dt * 8))
	if math.abs(Lean.now) < 0.002 then Lean.now = 0 return 0 end
	local s = Lean.now > 0 and 1 or -1
	-- never into a wall
	local room = math.max(0, Place.reach(x, z, math.cos(yaw) * s, -math.sin(yaw) * s, FAR + ROOM) - ROOM)
	return s * math.min(math.abs(Lean.now) * FAR, room)
end
return Lean
