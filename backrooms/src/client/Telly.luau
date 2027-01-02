--!strict
-- The television in the office (shared Telly), on your screen: the blue it shows when there is nothing in it, the film that is on, what you hear of it, and the chairs in front of it.
-- Everybody near it sees and hears the same, at the same moment: the server only says which film, and since when.
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Spot = require(Shared:WaitForChild("Telly"))
local Films = require(Shared:WaitForChild("Films"))
local Reels = require(Shared:WaitForChild("Reels"))
local Assets = require(Shared:WaitForChild("Assets"))
local Power = require(Shared:WaitForChild("Power"))
local Ask = require(script.Parent:WaitForChild("Ask"))
local Mix = require(script.Parent:WaitForChild("Mix"))
local Look = require(script.Parent:WaitForChild("Look"))
local Telly = { on = nil :: string?, last = "him", mine = false, seat = nil :: number?, big = 1, u = 0 }
local me = Players.LocalPlayer
local FAR, HEARD = 140, 75 -- studs: from so far off the glass is dark, and there is nothing to hear
local LOUD = 0.75 -- how loud the film is, next to the real thing
local BLUE = Color3.fromRGB(16, 30, 150)

local glass: Part, gui: SurfaceGui, lamp: SurfaceLight, box: SoundGroup
local sheets: { ImageLabel } = {}
local snow: ImageLabel, band: ImageLabel, back: Frame, word: TextLabel, count: TextLabel
local slot: ProximityPrompt
local chairs: { ProximityPrompt } = {}
local since, who = 0, 0
local asks: () -> (), stops: () -> (), sits: (number) -> () = function() end, function() end, function() end

local function make(class: string, parent: Instance, with: { [string]: any }): any
	local i = Instance.new(class :: any) :: any
	for k, v in with do i[k] = v end
	if i:IsA("GuiObject") then i.BorderSizePixel = 0 end
	i.Parent = parent
	return i
end
local function picture(name: string, id: number, layer: number, with: { [string]: any }): ImageLabel
	local i = make("ImageLabel", gui, { Name = name, Image = "rbxassetid://" .. id, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = layer })
	for k, v in with do i[k] = v end
	return i
end
local function spot(name: string, at: CFrame, size: Vector3): Part
	return make("Part", workspace, { Name = name, Anchored = true, CanCollide = false, CanTouch = false, CanQuery = false, CastShadow = false, Transparency = 1, Size = size, CFrame = at })
end
local function button(at: Part, words: string, far: number, done: () -> ()): ProximityPrompt
	local p = make("ProximityPrompt", at, { ActionText = words, ObjectText = "", HoldDuration = 0, MaxActivationDistance = far, RequiresLineOfSight = false })
	p.Triggered:Connect(done)
	return p
end

-- ask: you want to put a tape in.  stop: and to take yours out.  sit: down on this chair
function Telly.load(ask: () -> (), stop: () -> (), sit: (number) -> ()): { Instance }
	asks, stops, sits = ask, stop, sit
	glass = spot("Glass", Spot.glass, Vector3.new(Spot.wide, Spot.high, 0.02))
	gui = make("SurfaceGui", glass, { Name = "Tube", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(682, 512), LightInfluence = 0, Brightness = 1.5, ClipsDescendants = true, ResetOnSpawn = false })
	back = make("Frame", gui, { Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = BLUE, ZIndex = 1 })
	for i = 1, 2 do
		sheets[i] = make("ImageLabel", gui, { Name = "Sheet", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Visible = false, ImageRectSize = Vector2.new(Films.WIDE, Films.HIGH) })
	end
	snow = picture("Snow", Assets.grain, 5, { ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(384, 384), Size = UDim2.new(1, 384, 1, 384), ImageTransparency = 0.9 })
	band = picture("Band", Assets.roll, 6, { ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(512, 70), Size = UDim2.new(1, 512, 0, 70), ImageTransparency = 0.5 })
	picture("Lines", Assets.scan, 7, { ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(6, 6), ImageTransparency = 0.72 })
	picture("Corner", Assets.corner, 8, { ScaleType = Enum.ScaleType.Stretch, ImageTransparency = 0.15 })
	word = make("TextLabel", gui, { Name = "Word", BackgroundTransparency = 1, FontFace = Look.font, TextSize = 40, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 0.1, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(56, 40), Size = UDim2.fromOffset(500, 50), ZIndex = 9, Text = "" })
	count = make("TextLabel", gui, { Name = "Count", BackgroundTransparency = 1, FontFace = Look.font, TextSize = 32, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 0.2, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -56, 1, -38), Size = UDim2.fromOffset(300, 40), ZIndex = 9, Text = "" })
	lamp = make("SurfaceLight", glass, { Face = Enum.NormalId.Front, Color = BLUE, Range = 20, Angle = 130, Brightness = 0, Shadows = false })
	-- a small loudspeaker behind some slits: not much at the bottom, and nothing at the very top
	box = make("SoundGroup", Mix.all, { Name = "Telly", Volume = 1 })
	make("EqualizerSoundEffect", box, { LowGain = -9, MidGain = 2, HighGain = -4 })

	local at = spot("Slot", Spot.slot, Vector3.new(0.4, 0.4, 0.4))
	slot = button(at, "Put in\na tape", Spot.NEAR, function() if Telly.on and Telly.mine then stops() elseif not Telly.on then asks() end end)
	local look = Spot.slot.LookVector
	local sx, sz = Spot.slot.Position.X + look.X * 0.6, Spot.slot.Position.Z + look.Z * 0.6
	Ask.add(slot, function() return sx, sz end)
	for k, s in Spot.seats do
		local p = button(spot("Chair", CFrame.new(s.x, 1.9, s.z), Vector3.new(0.4, 0.4, 0.4)), "Sit", 6, function() sits(k) end)
		Ask.add(p, function() return s.x, s.z end)
		chairs[k] = p
	end
	return { sheets[1], snow, band }
end

-- what the server says is on: "him|123.456|77", or nothing
local loading = 0
function Telly.read(text: string)
	local kind, t, id = text:match("^(%a+)|([%d%.]+)|(%-?%d+)$")
	if not kind or not Reels[kind] then
		Telly.on = nil
		return
	end
	local new = Telly.on ~= kind or since ~= tonumber(t)
	Telly.on, since, who = kind, tonumber(t) or 0, tonumber(id) or 0
	Telly.mine, Telly.last = who == me.UserId, kind
	if not new then return end
	-- the sheets come one after the other, each of them before it is needed
	loading += 1
	local mine = loading
	task.spawn(function()
		for _, id in Reels[kind].sheets do
			if loading ~= mine then return end
			pcall(function() ContentProvider:PreloadAsync({ "rbxassetid://" .. id } :: any) end)
		end
	end)
end

-- what you hear
local voices: { [any]: Sound } = {}
local function level(keys: { number }, u: number): number
	local n = #keys
	if u <= keys[1] then return keys[2] end
	for i = 3, n, 2 do
		if u < keys[i] then
			local a, b = keys[i - 2], keys[i]
			return keys[i - 1] + (keys[i + 1] - keys[i - 1]) * (u - a) / math.max(1e-3, b - a)
		end
	end
	return keys[n]
end
local function hush() for cue, s in voices do s:Destroy() voices[cue] = nil end end
local function sound(u: number)
	for cue, s in voices do
		if u >= cue[5] or u < cue[4] then
			s:Destroy()
			voices[cue] = nil
		end
	end
	for _, cue in Reels[Telly.on :: string].cues do
		-- which, from where in it, how fast, from when, until when, round and round, and how loud all along
		if u < cue[4] or u >= cue[5] then continue end
		local s = voices[cue]
		if not s then
			local id: number = cue[1]
			s = make("Sound", glass, { Name = "Film", SoundId = "rbxassetid://" .. id, PlaybackSpeed = cue[3], Looped = cue[6] == 1, RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 13, RollOffMaxDistance = HEARD, SoundGroup = box, Volume = 0 })
			s:Play()
			s.TimePosition = cue[2] + (u - cue[4]) * cue[3]
			voices[cue] = s
		end
		s.Volume = math.min(4, level(cue[7], u) * LOUD)
	end
end

-- once a frame.  t: the server's clock.  eye: your eyes
local flick, sheetWas = 0, { -1, -1 }
function Telly.step(t: number, now: number, eye: Vector3)
	local body = me.Character
	local seat = body and body:GetAttribute("Seat")
	Telly.seat = type(seat) == "number" and seat or nil
	local d = (Spot.glass.Position - eye).Magnitude
	local k = Power.at(Spot.glass.Position.X, Spot.glass.Position.Z)
	local live = d < FAR and not Power.out(k)
	if gui.Enabled ~= live then gui.Enabled = live end
	if d < 60 then
		-- the button on the recorder, and which chairs are free
		local own = Telly.on ~= nil and Telly.mine
		local words = own and "Take\nit out" or "Put in\na tape"
		if slot.ActionText ~= words then slot.ActionText = words end
		local free = not Power.out(k) and Telly.seat == nil and (Telly.on == nil or Telly.mine) and Films.ready
		if slot.Enabled ~= free then slot.Enabled = free end
		if now > flick then
			local used = {}
			for _, p in Players:GetPlayers() do
				local n = p.Character and p.Character:GetAttribute("Seat")
				if n then used[n] = true end
			end
			for i, c in chairs do
				local ok = Telly.seat == nil and not used[i]
				if c.Enabled ~= ok then c.Enabled = ok end
			end
		end
	end
	if not live then
		if lamp.Brightness ~= 0 then lamp.Brightness = 0 end
		if next(voices) then hush() end
		Telly.u = 0
		return
	end
	local kind = Telly.on
	local u = kind and t - since or 0
	Telly.u = u
	if now > flick then
		flick = now + 1 / 20
		snow.Position = UDim2.fromOffset(-math.random(0, 383), -math.random(0, 383))
		band.Position = UDim2.new(0, -math.random(0, 511), 1 - (now / 6.5) % 1 * 1.3, math.random(-3, 3))
	end
	if not kind or u < 0 or u > Films.long(kind) then
		if next(voices) then hush() end
		if sheets[1].Visible or sheets[2].Visible then sheets[1].Visible, sheets[2].Visible = false, false end
		back.BackgroundColor3 = BLUE
		snow.ImageTransparency, band.ImageTransparency = 0.93, 0.85
		if word.Text ~= "NO TAPE" then word.Text, count.Text = "NO TAPE", "" end
		lamp.Color, lamp.Brightness = BLUE, 1.5
		return
	end
	local reel = Reels[kind]
	local i = Films.frame(kind, u)
	local each = Films.ACROSS * Films.DOWN
	if i then
		local n = i // each
		-- the one that is on, and under it the one that comes next, so that it is there in time
		for s = 1, 2 do
			local label = sheets[s]
			local want = (n % 2 + 1 == s) and n or n + 1
			if sheetWas[s] ~= want then
				sheetWas[s] = want
				local id = reel.sheets[want + 1]
				label.Image = id and "rbxassetid://" .. id or ""
			end
			label.ZIndex = want == n and 3 or 2
			label.Visible = true
			local at = want == n and i % each or 0
			label.ImageRectOffset = Vector2.new(at % Films.ACROSS * Films.WIDE, at // Films.ACROSS * Films.HIGH)
		end
		back.BackgroundColor3 = Color3.new(0, 0, 0)
		local bright = (string.byte(reel.glow, i + 1) - 48) / 9
		lamp.Color, lamp.Brightness = Color3.new(1, 0.93, 0.74), 0.25 + 2.1 * bright
		snow.ImageTransparency, band.ImageTransparency = 0.9, 0.55
	else
		-- nothing but snow: it begins, or it is over
		sheets[1].Visible, sheets[2].Visible = false, false
		sheetWas[1], sheetWas[2] = -1, -1
		back.BackgroundColor3 = Color3.fromRGB(34, 34, 36)
		snow.ImageTransparency, band.ImageTransparency = 0.25 + 0.15 * math.random(), 0.3
		lamp.Color, lamp.Brightness = Color3.new(0.8, 0.85, 1), 0.9 + 0.5 * math.random()
	end
	local words = u < 4.5 and "PLAY" or ""
	if word.Text ~= words then word.Text = words end
	local s = math.floor(u)
	local clock = string.format("%d:%02d", s // 60, s % 60)
	if count.Text ~= clock then count.Text = clock end
	sound(u)
end

-- ON A CHAIR: while a film is on your camcorder turns to it by itself and goes in on it, until you look somewhere else
local left: CFrame? = nil
local busy = 0
-- once a frame, before your hands shake it.  Says where the lens looks now, and Telly.big is how much bigger everything is
function Telly.watch(dt: number, cam: CFrame): CFrame
	local was = left
	if was and (was.LookVector - cam.LookVector).Magnitude > 0.0015 then busy = 1.3 end
	busy = math.max(0, busy - dt)
	local on = Telly.seat ~= nil and Telly.on ~= nil and Telly.u > 0 and busy <= 0
	local to = Spot.glass.Position - cam.Position
	local off = math.acos(math.clamp(cam.LookVector:Dot(to.Unit), -1, 1))
	local want = on and off < math.rad(14) and math.clamp(0.36 * to.Magnitude, 1, 9) or 1
	Telly.big += (want - Telly.big) * (1 - math.exp(-dt * (want > Telly.big and 1.9 or 5)))
	if Telly.big < 1.01 and want == 1 then Telly.big = 1 end
	if not on then
		left = Telly.seat and cam or nil
		return cam
	end
	local y, x = math.atan2(-to.X, -to.Z), math.atan2(to.Y, math.sqrt(to.X ^ 2 + to.Z ^ 2))
	local px, py = cam:ToOrientation()
	local k = 1 - math.exp(-dt * 2.6)
	local turn = (y - py + math.pi) % (2 * math.pi) - math.pi
	local out = CFrame.new(cam.Position) * CFrame.Angles(0, py + turn * k, 0) * CFrame.Angles(px + (x - px) * k, 0, 0)
	left = out
	return out
end
Telly.state = function(): any return { gui = gui, sheets = sheets, voices = voices, lamp = lamp, slot = slot, chairs = chairs, word = word } end
return Telly
