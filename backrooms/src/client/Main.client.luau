--!strict
-- Your side of the game, one frame at a time.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local me = Players.LocalPlayer
local Client = script.Parent
local Screen = require(Client:WaitForChild("Screen"))
local touch = UserInputService.TouchEnabled
Screen.load(touch)
Screen.play(false)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Kill = require(Shared:WaitForChild("Kill"))
local Gait = require(Shared:WaitForChild("Gait"))
local Tall = require(Shared:WaitForChild("Tall"))
local Him = require(Client:WaitForChild("Him"))
local Ears = require(Client:WaitForChild("Ears"))
local Eyes = require(Client:WaitForChild("Eyes"))
local Lamps = require(Client:WaitForChild("Lamps"))
local Halls = require(Client:WaitForChild("Halls"))
local Limp = require(Client:WaitForChild("Limp"))
local Body = require(Client:WaitForChild("Body"))
local Legs = require(Client:WaitForChild("Legs"))
local Mood = require(Client:WaitForChild("Mood"))
local Glass = require(Client:WaitForChild("Glass"))
local Menu = require(Client:WaitForChild("Menu"))
local Prints = require(Client:WaitForChild("Prints"))
local Feet = require(Client:WaitForChild("Feet"))
local Torch = require(Client:WaitForChild("Torch"))
local Others = require(Client:WaitForChild("Others"))
local Familiar = require(Client:WaitForChild("Familiar"))
local Lean = require(Client:WaitForChild("Lean"))
local Said = require(Client:WaitForChild("Said"))
local Ask = require(Client:WaitForChild("Ask"))
local Hinges = require(Client:WaitForChild("Hinges"))
local Creaks = require(Client:WaitForChild("Creaks"))
local Sips = require(Client:WaitForChild("Sips"))
local Stretch = require(Client:WaitForChild("Stretch"))
local Cost = require(Client:WaitForChild("Cost"))
local Doors = require(Shared:WaitForChild("Doors"))
local Power = require(Shared:WaitForChild("Power"))
local net = ReplicatedStorage:WaitForChild("Net")

for _, k in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu } do
	pcall(function() StarterGui:SetCoreGuiEnabled(k, false) end)
end

local body = (ReplicatedStorage:WaitForChild("Bodies"):WaitForChild("Remainder") :: Model):Clone()
Him.load(body)
local heard = Ears.load(body:FindFirstChild("RootPart", true) :: BasePart)
local rooms = workspace:WaitForChild("Rooms")
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = rooms
Halls.load(walls)

local where, mode, touchHim, woke, hello, note, print_ = net:WaitForChild("Where") :: any, net:WaitForChild("Mode") :: any, net:WaitForChild("Touch") :: any, net:WaitForChild("Woke") :: any, net:WaitForChild("Hello") :: any, net:WaitForChild("Note") :: any, net:WaitForChild("Print") :: any
local aim = net:WaitForChild("Aim") :: any
local TOUCH = 3.4

Legs.load(Screen.button, Screen.running, Screen.low, Screen.kneeling)
Lean.load(Screen.leans, Screen.leaning, Legs.pressed)
local click = Torch.load(Screen.light, Screen.lighting, Legs.pressed, function(on: boolean, pitch: number, tired: number, low: boolean, lean: number) aim:FireServer(on, pitch, tired, low, lean) end)

-- the doors, the switches on the walls, and the bottles
local door = net:WaitForChild("Door") :: any
Hinges.load(function(id: number) door:FireServer(id) end)
Hinges.heard = Creaks.play
door.OnClientEvent:Connect(function(id: number, state: number, by: number) Hinges.change(id, state, by < 0) end)
local function switches(m: Instance)
	if m.Name ~= "Breaker" and m.Name ~= "Bottle" then return end
	local p = m:WaitForChild(m.Name == "Bottle" and "Glass" or "Case"):WaitForChild("ProximityPrompt")
	Ask.add(p :: ProximityPrompt)
end
for _, m in rooms:GetChildren() do task.spawn(switches, m) end
rooms.ChildAdded:Connect(switches)

-- which pieces have electricity
local function wired() Power.read(net:GetAttribute("Power") or "", os.clock()) end
net:GetAttributeChangedSignal("Power"):Connect(wired)
Power.read(net:GetAttribute("Power") or "", -99)

-- everything he needs is on your device before you wake up, so he never shows up half loaded
do
	local need: { Instance } = { body, rooms:WaitForChild("Carpet"), rooms:WaitForChild("Ceiling") }
	for _, list in { heard, Halls.samples(), Mood.load(), Feet.load(), Creaks.load(), Sips.load(), Stretch.load(), click } do
		for _, s in list do table.insert(need, s) end
	end
	local ready = false
	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync(need) end)
		ready = true
	end)
	local t = os.clock()
	Halls.study(task.wait)
	while not ready and os.clock() - t < 20 do task.wait(0.05) end
end

local began = workspace:GetServerTimeNow()
local speed = 0
local held: { at: any, from: CFrame, since: number, sure: boolean, off: boolean, tall: boolean?, fell: boolean? }? = nil
local limp: any = nil -- the body he has, yours or somebody else's
local fresh = 0 -- when this tape began, for the fade in


local function parts(): (BasePart?, Humanoid?, Model?)
	local c = me.Character
	if not c then return nil, nil, nil end
	return c:FindFirstChild("HumanoidRootPart") :: BasePart?, c:FindFirstChildOfClass("Humanoid"), c
end

local fear = Pace.calm() -- the adrenaline when he comes for you
local wind = Pace.fresh() -- and your breath
-- Almond Water: all of it back at once
;(net:WaitForChild("Drink") :: any).OnClientEvent:Connect(function()
	wind.left, wind.dry, wind.rest = 1, false, Pace.REST
	Sips.play()
end)
local gait = Gait.new()
local pulse = 0 -- how hard your heart goes
local shoes: Feet.Shoes? = nil
local sunk = 0 -- how far your eyes have come down: you are on your knees
local groups = false -- and whether the wall over a crawl hole knows it
local self_: Others.Person? = nil -- your real body.  You never see it, but the lamps do: it is your shadow
local function wakeUp(tape: number)
	fear, wind, gait, pulse = Pace.calm(), Pace.fresh(), Gait.new(), 0
	Torch.set(false)
	Torch.again()
	held = nil
	Him.release()
	Familiar.release()
	if limp then
		limp:drop()
		limp = nil
	end
	Eyes.forget()
	Legs.stop()
	Legs.crouch(false)
	Lean.stop()
	Lean.now, sunk = 0, 0
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	Screen.blue(false)
	Screen.play(true)
	Menu.play(true)
	Screen.tape(tape)
	Ears.quiet(false)
	began = workspace:GetServerTimeNow()
	fresh = os.clock()
end

-- he has reached you
local function reached(at: any, since: number, sure: boolean)
	if held then return end
	local cam = workspace.CurrentCamera
	held = { at = at, from = cam.CFrame, since = since, sure = sure, off = false }
	Body.drop() -- from here on it is Limp's
	Torch.set(false)
	Feet.hush()
	Him.take({ since = since, x = at.x, z = at.z, yaw = at.yaw })
	Ears.taken()
	Screen.play(false)
	Menu.play(false)
	cam.CameraType = Enum.CameraType.Scriptable
end

-- or the Familiar has (client Familiar)
local function kept(at: any, since: number, sure: boolean)
	if held then return end
	local cam = workspace.CurrentCamera
	held = { at = at, from = cam.CFrame, since = since, sure = sure, off = false, tall = true, fell = false }
	Body.drop()
	Torch.set(false)
	Familiar.take(at, since)
	Screen.play(false)
	Menu.play(false)
	cam.CameraType = Enum.CameraType.Scriptable
end
local friendHas = net:WaitForChild("FriendHas") :: any
;(net:WaitForChild("FriendAt") :: any).OnClientEvent:Connect(Familiar.where)
;(net:WaitForChild("FriendDid") :: any).OnClientEvent:Connect(function(info: any)
	if info.mode == "catch" and info.who == me.UserId then
		if not held then kept(info.at, workspace:GetServerTimeNow(), true) end
		if held then (held :: any).sure = true end
		Familiar.sure(info)
	else
		Familiar.did(info)
	end
end)
;(net:WaitForChild("News") :: any).OnClientEvent:Connect(Screen.joined)
-- its clothes are here before it is
ReplicatedStorage:WaitForChild("Looks").ChildAdded:Connect(function(m: Instance)
	task.wait(1)
	pcall(function() ContentProvider:PreloadAsync({ m }) end)
end)

where.OnClientEvent:Connect(Him.where)
print_.OnClientEvent:Connect(Prints.add)
mode.OnClientEvent:Connect(function(info: any)
	Him.did(info)
	if info.mode == "catch" and info.who == me.UserId then
		if held then
			held.sure = true
			if math.abs(info.x - held.at.x) + math.abs(info.z - held.at.z) > 0.05 then Him.take({ since = held.since, x = info.x, z = info.z, yaw = info.yaw }) end
			held.at = info
		else
			reached(info, workspace:GetServerTimeNow() - Him.LATE, true)
		end
	end
end)
local info, tape, places, best, open, friend = hello:InvokeServer()
if friend and friend.mode ~= "none" then Familiar.did(friend) end
Doors.read(open or "")
local longest: number = best or 0
Him.now = info
local go = net:WaitForChild("Go") :: any
-- the owner's test menu.  Everybody else gets no places, and so no menu
if places then
	Said.load(net:WaitForChild("Said"))
	Menu.load(places, function(i: number)
		if held then return end
		if not places[i]:find(", now$") and not places[i]:find("^Blackout") then fresh = os.clock() end -- black, and it comes back up when you are there
		go:FireServer(i)
	end, function(name: string)
		Lamps.turned = name == "Darker" and 0.55 or name == "Brighter" and 1.7 or 1
		note:FireServer("lamps: " .. name)
	end)
end
-- you are somewhere else all of a sudden: you fell into one of the pits, or walked into the green light, or used the menu
go.OnClientEvent:Connect(function(yaw: number?, why: string?)
	local root = parts()
	if root then root.AssemblyLinearVelocity = Vector3.zero end
	fresh = os.clock() + (why == "fell" and 1.3 or 0)
	if why == "fell" then Ears.fell() end
	if yaw then Eyes.face(workspace.CurrentCamera, yaw) end
end)
woke.OnClientEvent:Connect(function(n: number)
	tape = n
	task.wait(0.1)
	wakeUp(n)
end)
while not me.Character do task.wait(0.05) end
Ears.start()
wakeUp(tape)

-- your hands shake the camera after Roblox has put it somewhere; before it is moved again, that is taken off
RunService:BindToRenderStep("EyesBefore", Enum.RenderPriority.Input.Value - 1, function() Eyes.before(workspace.CurrentCamera) end)
Others.start(function() return workspace.CurrentCamera.CFrame.Position end)
RunService.PreSimulation:Connect(function(dt: number) Familiar.step(dt, workspace.CurrentCamera.CFrame.Position) end)

local frames, slow, clockAt = 0, 0, os.clock()
local busy, beats, tired, eyeWas = 0, 0, 0, Vector3.new(0, -999, 0)
RunService:BindToRenderStep("Tape", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local cam = workspace.CurrentCamera
	local serverNow = workspace:GetServerTimeNow()
	local root, human, character = parts()
	Feet.tick(dt)

	-- Your body is made by us and not by Roblox (R6), so nobody else tells the camera whose eyes it is in, and it can get here later than the news about it
	if human and not held and cam.CameraSubject ~= human then
		cam.CameraSubject = human
		-- people wade in here, they don't swim
		human:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	end
	-- how fast you go
	if root and human then
		local v = root.AssemblyLinearVelocity
		speed = math.sqrt(v.X * v.X + v.Z * v.Z)
		Legs.step(dt, human.MoveDirection.Magnitude > 0.1, root.Position.X, root.Position.Z, Place.under(root.Position.X, root.Position.Z))
		local rush = Pace.fear(fear, serverNow, Him.now.mode == "run" and Him.now.who == me.UserId or Familiar.after(me.UserId))
		local can = Pace.breathe(wind, dt, Legs.running and speed > 3 and not held, rush > 0)
		local want = (Legs.running and (can and Pace.run + rush or Pace.jog) or Legs.low and Pace.crouch or Pace.walk) * (1 - 0.35 * math.abs(Lean.now)) * Ears.drag(root.Position.X, root.Position.Z)
		human.WalkSpeed += (want - human.WalkSpeed) * (1 - math.exp(-dt * 7))
		-- the camera is held 1.5 metres up.  Without this it is where the middle of your head is
		sunk += ((Legs.low and 1.72 or 0) - sunk) * (1 - math.exp(-dt * 8))
		human.CameraOffset = Vector3.new(0, 4.55 - 4.5 - sunk, 0)
		if Legs.low ~= groups and character then
			groups = Legs.low
			for _, d in character:GetDescendants() do
				if d:IsA("BasePart") then d.CollisionGroup = groups and "Low" or "Default" end
			end
		end
		Screen.breath(dt, wind.left, wind.dry)
	end

	-- him
	local target: Vector3? = nil
	local n = Him.now
	if n.who ~= 0 then
		if n.who == me.UserId then
			target = cam.CFrame.Position
		else
			local p = Players:GetPlayerByUserId(n.who)
			local h = p and p.Character and p.Character:FindFirstChild("Head") :: BasePart?
			target = h and h.Position or nil
		end
	end
	Him.step(serverNow, dt, target)
	n = Him.now
	local at = Him.root.Position
	local age = Him.time - n.since

	local h = held
	if h and h.tall then
		local u = serverNow - h.since
		if not h.sure and u > 1.2 then
			held = nil
			wakeUp(tape)
			return
		end
		if u < Tall.OFF then Familiar.film(cam, h.at, h.from, u, serverNow % 1000) end
		-- you can't be seen in your own picture
		if character then
			for _, d in character:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
			end
		end
		Screen.dim(0)
		if u < Tall.DROP then
			Feet.heart(1)
		elseif not h.fell then
			h.fell = true
			Feet.hush()
			Ears.fell()
		end
		-- the picture jumps when it lands, and once more.  After that it is somebody else who stands there
		local land, swap = u - Tall.DROP - 0.36, u - Tall.SWAP
		Screen.blue(land > 0 and land < 0.05 or swap > -0.05 and swap < 0.09 or u >= Tall.OFF)
		if u >= Tall.OFF and not h.off then
			h.off = true
			Ears.quiet(true)
			local lasted = h.since - began
			longest = math.max(longest, lasted)
			Screen.last(tape, lasted, longest)
		end
	elseif h then
		local u = Him.time - h.since
		if not h.sure and u > 1.2 then
			-- the server says no (somebody else was faster): give you your eyes back
			held = nil
			wakeUp(tape)
			return
		end
		local plan = Him.plan
		local stomp = plan and plan.stomp
		if u < Kill.SLAM or not stomp then
			Eyes.held(cam, Him.mine, h.from, math.min(u, Kill.SLAM - 0.01), serverNow % 1000, Him.head)
			Screen.dim(0)
		elseif u < stomp then
			if not limp and character then limp = Limp.new(character) end
			local d = (cam.CFrame.Position - at).Magnitude
			Eyes.lying(cam, plan, u, Him.playing, Him.age, Him.from, d)
			-- the picture drops out when it hits the floor, and goes dark under his foot
			local hit = u - Kill.SLAM
			Screen.blue(hit > 0.05 and hit < 0.09)
			Screen.dim(hit < 0.05 and 1 or math.clamp((u - stomp + 0.05) / 0.05, 0, 1))
		elseif not h.off then
			h.off = true
			Ears.crushed()
			Ears.quiet(true)
			Screen.dim(1)
			local lasted = h.since - began
			longest = math.max(longest, lasted)
			Screen.last(tape, lasted, longest)
			Screen.blue(true)
		end
		if limp and plan and stomp then limp:step(plan, u, dt, Him.hand, Eyes.lens(plan, u)) end
		if not h.off then Ears.step(dt, cam.CFrame.Position, at.X, at.Z, Him.playing, Him.age, Him.from, u < Kill.SLAM + 0.7) end
	else
		local eye = cam.CFrame.Position
		if n.mode == "catch" then
			-- somebody else
			local p = Players:GetPlayerByUserId(n.who)
			local c = p and p.Character
			if c and c ~= character and (not limp or limp.of ~= c) then
				if limp then limp:drop() end
				limp = Limp.new(c)
			end
			local plan = Him.plan
			if limp and plan and (plan.stomp or age < Kill.TURN - 0.1) then limp:step(plan, age, dt, Him.hand, Eyes.lens(plan, age)) end
		elseif limp and limp.of.Parent == nil then
			limp:drop()
			limp = nil
		end
		Ears.ending(n.mode == "catch" or n.mode == "halt" and n.after ~= nil)
		Ears.step(dt, eye, at.X, at.Z, Him.playing, Him.age, Him.from)
		if n.mode == "run" and age > 0.2 and root then
			local p = root.Position
			if (p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2 < TOUCH * TOUCH and not Place.wet(p.X, p.Z) and Place.clear(p.X, p.Z, at.X, at.Z) then
				local _, yaw = Him.root:ToOrientation()
				local x, z, y = Place.face(p.X, p.Z, at.X, at.Z, yaw)
				touchHim:FireServer(x, z, y)
				reached({ x = x, z = z, yaw = y }, Him.time, false)
				return
			end
		end
		if root and Familiar.mode == "chase" and serverNow - Familiar.since > 0.2 then
			local p, x, z = root.Position, Familiar.x, Familiar.z
			if (p.X - x) ^ 2 + (p.Z - z) ^ 2 < TOUCH * TOUCH and Place.clear(p.X, p.Z, x, z) then
				local sx, sz, yaw = Tall.spot(p.X, p.Z, x, z)
				friendHas:FireServer(sx, sz, yaw)
				kept({ px = p.X, pz = p.Z, x = sx, z = sz, yaw = yaw }, serverNow, false)
				return
			end
		end
		if root and character then
			if not shoes or shoes.sides[1].Parent ~= root then
				shoes, self_ = Feet.new(root, 0), Others.read(character)
				Torch.again()
			end
			local my = shoes :: Feet.Shoes
			local pitch, yaw = cam.CFrame:ToOrientation()
			local v, sin, cos = root.AssemblyLinearVelocity, math.sin(yaw), math.cos(yaw)
			gait.tired, gait.light, gait.pitch, gait.low, gait.lean = wind.tired, Torch.held, pitch, sunk / 1.72, Lean.now
			local foot = Gait.step(gait, dt, -v.X * sin - v.Z * cos, v.X * cos - v.Z * sin, yaw)
			if foot ~= 0 then Feet.down(my, foot, speed > Pace.loud * Ears.drag(eye.X, eye.Z), eye.X, eye.Z, 1 - 0.6 * gait.low) end
			Feet.step(my)
			-- your heart: he is after you, or you have nothing left.  It calms down slowly
			local hard = math.max((n.mode == "run" and n.who == me.UserId or Familiar.after(me.UserId)) and 1 or 0, wind.tired * 0.85)
			pulse += (hard - pulse) * (1 - math.exp(-dt * (hard > pulse and 1.4 or 0.16)))
			Feet.heart(pulse)
			if self_ then Others.put(self_, Gait.pose(gait), false) end
			local arm = Body.step(os.clock(), dt, cam, character, gait, Torch.arm(cam.CFrame, Vector3.new(math.cos(2 * math.pi * gait.phase) * 0.05, math.cos(4 * math.pi * gait.phase) * 0.06, 0) * (gait.run + 0.4 * gait.walk)), Torch.held, sunk)
			Torch.step(os.clock(), dt, cam.CFrame, arm, wind.tired, character, Legs.low, Lean.now)
		end
		local _, turned = cam.CFrame:ToOrientation()
		Eyes.after(cam, dt, serverNow % 1000, speed, gait, Him.playing, Him.age, at.X, at.Z, Him.from, Lean.step(dt, eye.X, eye.Z, turned, speed < Pace.loud))
		-- black while a tape begins, and the further you fall
		Screen.dim(math.max(1 - math.clamp((os.clock() - fresh - 0.15) / 0.7, 0, 1), root and math.clamp((-3 - root.Position.Y) / 9, 0, 1) or 0))
		Screen.clock(serverNow - began)
	end
	local jump = (cam.CFrame.Position - eyeWas).Magnitude > 20
	eyeWas = cam.CFrame.Position
	local going = root and root.AssemblyLinearVelocity or Vector3.zero
	if root and human and not held then Hinges.step(root.Position.X, root.Position.Z, human.MoveDirection.X, human.MoveDirection.Z, speed > 14) end
	Halls.step(os.clock(), eyeWas.X, eyeWas.Z, going.X, going.Z, jump)
	Lamps.step(os.clock(), dt, eyeWas, jump)
	Mood.step(os.clock(), dt, eyeWas, jump, h ~= nil and h.off)
	Glass.step(eyeWas)
	Ears.away(Mood.hush, Mood.hum)
	Prints.step(serverNow)

	-- too much for this device? then fewer lamps
	busy += dt
	beats += 1
	if busy > 3 then
		if beats / busy < 48 and Lamps.ease < 4 then
			tired += 1
			if tired >= 2 then Lamps.ease, tired = Lamps.ease + 1, 0 end
		else
			tired = 0
		end
		busy, beats = 0, 0
	end

	-- how it runs on your device
	frames += 1
	Cost.step()
	if dt > 1 / 40 then slow += 1 end
	if os.clock() - clockAt > 15 then
		note:FireServer(string.format("%d frames a second, %d slow, lamps %d (step %d), blocks %d, walls %d, %s, %s, quality %s, screen %dx%d", math.round(frames / (os.clock() - clockAt)), slow, Lamps.lit, Lamps.ease, Halls.up, Halls.parts, Mood.wet > 0.5 and "in the pools" or string.format("%.0f from the pools", Mood.near), touch and "touch" or "keys", tostring(UserSettings():GetService("UserGameSettings").SavedQualityLevel), cam.ViewportSize.X, cam.ViewportSize.Y))
		note:FireServer(Cost.note())
		note:FireServer(Legs.note() .. string.format(", breath %.0f%%, light %s, others %d", wind.left * 100, Torch.on and "on" or "off", Others.seen))
		note:FireServer(string.format("body %s%s, light %s, seen by %s", human and human.RigType.Name or "none", self_ and #self_.joints < 5 and " (joints missing)" or "", Lighting.LightingStyle.Name, cam.CameraSubject == human and "it" or "something else"))
		frames, slow, clockAt = 0, 0, os.clock()
	end
end)

-- there is no jumping here
task.spawn(function()
	local g = me:WaitForChild("PlayerGui")
	while true do
		local t = g:FindFirstChild("TouchGui")
		local j = t and t:FindFirstChild("JumpButton", true)
		if j then (j :: GuiObject).Visible = false; (j :: GuiObject).Size = UDim2.new() end
		task.wait(2)
	end
end)
