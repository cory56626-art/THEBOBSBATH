--!strict
-- What changes when you come out of the yellow rooms into the pool rooms: the light turns pale and cool, the hum of the lamps stays behind,
-- and there is water: lapping at the tiles, and now and then a drop from a long way up.  You hear it through the doorway before you see it.
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Glow = require(Shared:WaitForChild("Glow"))
local Place = require(Shared:WaitForChild("Place"))
local Pools = require(Shared:WaitForChild("Pools"))
local Street = require(Shared:WaitForChild("Street"))
local Finds = require(Shared:WaitForChild("Finds"))
local Office = require(Shared:WaitForChild("Office"))
local Power = require(Shared:WaitForChild("Power"))
local Mix = require(script.Parent:WaitForChild("Mix"))

local Mood = { kind = "dim", wet = 0, street = 0, near = 0, dull = 0, find = 0, hush = 0, lit = 1, hum = 1 } -- hush: how much of the hum of the lamps is gone for good here.  lit: how light it is where you are, the way your eyes see it.  hum: how much of it the lamps round you make
local FAR = 70 -- studs from a doorway you can still just hear the water
local LAPS = 6 -- how loud it is inside.  It is a very quiet recording
-- real recordings from the sound library Roblox gives every game (Pro Sound Effects)
local LAPPING = 9126195224 -- "Water Lap, Small Pool or Hot Tub, Small Movements"
local DRIPS = { -- "Water Drips into Filled Bowl, Cave, Reverberant": which recording, from when to when, how loud
	{ 9126190654, 1.55, 2.15, 0.35 }, { 9126190654, 3.80, 4.44, 0.5 }, { 9126190654, 4.44, 5.15, 1.1 }, { 9126190654, 5.75, 7.3, 1.0 },
	{ 9126190860, 3.23, 3.85, 0.5 }, { 9126190860, 4.17, 4.98, 0.8 }, { 9126190860, 5.73, 6.45, 0.8 }, { 9126190860, 7.74, 8.34, 0.7 }, { 9126190860, 10.79, 11.36, 1.0 },
}
local NIGHT = 0.38 -- how much of the ambient is left where there is no light at all
local DRY = { ambient = Color3.new(0.33, 0.312, 0.25), tint = Color3.new(1, 0.995, 0.975), sat = 0, contrast = 0.05, bloom = 0.25, over = 0.1, fog = Color3.new(0.15, 0.134, 0.088), gone = 330, shine = 0 }
local WET = { tint = Color3.new(0.985, 1, 1), sat = 0, over = 0 } -- the rest is different in every room (Glow.kinds)
-- the big room round the street: only the street lamps, so it is dimmer and yellower, and the walls go up into the dark
local WIDE = { ambient = Color3.new(0.3, 0.272, 0.19), contrast = 0.09, bloom = 0.3, fog = Color3.new(0.085, 0.072, 0.034), gone = 460 }
-- fog: what the far end of a hallway fades into, and gone: how far off that is, in studs.  shine: how much of the sky the wet tiles mirror
-- The bloom is off wherever you can see the pool rooms: white tiles right under a lamp are nearly as bright as the lamp, and it would smear them
local CLEAR, FULL = 220, 300 -- studs from a doorway: nearer than this none at all, further than that as always

local bloom, grade
local sky: Sky
local laps: { Sound } = {}
local drips: { Sound } = {}
local at: Attachment
local drop: Attachment
local dull: EqualizerSoundEffect
local nextDrop, look, blocked, shown = 0, 0, 1, -1
local way: { number }? = nil

local function sound(name: string, id: number, parent: Instance, group: SoundGroup): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. id
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.Linear
	s.RollOffMinDistance, s.RollOffMaxDistance = 9000, 10000
	s.SoundGroup = group
	s.Parent = parent
	return s
end

function Mood.load(): { Instance }
	-- The light has to be Realistic: the other one (Soft) shows no bumps, no shine and no shadows, goes through walls, and lights whatever faces away from it.
	-- The place ran on that until the 30th of December, because a file without a Technology in it is loaded as Soft whatever its LightingStyle says.
	-- A script may not change it, so it is in default.project.json
	bloom, grade = Lighting:WaitForChild("Bloom") :: BloomEffect, Lighting:WaitForChild("Grade") :: ColorCorrectionEffect
	-- Water only ever mirrors the sky.  There is none in here, so the sky is a picture of a tiled ceiling with rows of lamps (tools/pool_textures.py):
	-- no brighter than the real one, so the water can never outshine the room
	sky = Instance.new("Sky")
	local side, top = "rbxassetid://" .. Assets.skyside, "rbxassetid://" .. Assets.skytop
	sky.SkyboxBk, sky.SkyboxFt, sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp, sky.SkyboxDn = side, side, side, side, top, top
	sky.StarCount, sky.CelestialBodiesShown = 0, false

	local group = Instance.new("SoundGroup")
	group.Name = "Water"
	dull = Instance.new("EqualizerSoundEffect")
	dull.LowGain, dull.MidGain, dull.HighGain = 0, 0, 0
	dull.Parent = group
	group.Parent = Mix.all
	local hall = Instance.new("SoundGroup")
	hall.Name = "Hall"
	local echo = Instance.new("ReverbSoundEffect")
	echo.DecayTime, echo.Density, echo.Diffusion, echo.DryLevel, echo.WetLevel = 3.2, 1, 1, 0, -7
	echo.Parent = hall
	hall.Parent = Mix.all

	at, drop = Instance.new("Attachment"), Instance.new("Attachment")
	at.Name, drop.Name = "Laps", "Drop"
	at.Parent, drop.Parent = workspace.Terrain, workspace.Terrain
	for i = 1, 2 do
		laps[i] = sound("Laps", LAPPING, at, group)
		laps[i].Looped = true
	end
	for i, d in DRIPS do
		local s = sound("Drip", d[1], drop, hall)
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(d[2], d[3])
		drips[i] = s
	end
	return { sky, laps[1], drips[1], drips[#drips] }
end

-- the nearest way in
local function nearest(x: number, z: number): ({ number }?, number)
	local best, pick = math.huge, nil
	for _, w in Pools.ways do
		local d = (w[1] - x) ^ 2 + (w[2] - z) ^ 2
		if d < best then best, pick = d, w end
	end
	return pick, math.sqrt(best)
end

local between, other, lately = -1, -1, -1
-- the light of the pool room you are in (Glow): it turns into the next one as you walk through the doorway
local now_ = table.clone(Glow.kinds.dim)
local stir, stirred = 0, -1 -- goes up as long as it is changing
local function turn(to: any, k: number)
	local most = 0
	for _, n in { "ambient", "fog" } do
		local c = table.clone(now_[n])
		for i = 1, 3 do most = math.max(most, math.abs(to[n][i] - c[i])) c[i] += (to[n][i] - c[i]) * k end
		now_[n] = c
	end
	for _, n in { "gone", "mirror", "contrast" } do now_[n] += (to[n] - now_[n]) * k end
	if most > 0.001 then stir += 1 end
end
local own: any = nil -- the light of the place you found (Finds, mood)
local function colour(c: { number }): Color3 return Color3.new(c[1], c[2], c[3]) end
local function light(v: number, s: number, o: number)
	local lit = Mood.lit
	if (stir == stirred or v == 0) and math.abs(v - shown) + math.abs(s - between) + math.abs(o - other) + math.abs(lit - lately) < 0.002 and not (v ~= shown and (v == 0 or v == 1)) and not (s ~= between and (s == 0 or s == 1)) and not (o ~= other and (o == 0 or o == 1)) then return end
	shown, between, other, lately, stirred = v, s, o, lit, stir
	local a = DRY.ambient:Lerp(WIDE.ambient, s)
	local fog = DRY.fog:Lerp(WIDE.fog, s)
	local dry = DRY.contrast + (WIDE.contrast - DRY.contrast) * s
	local gone = DRY.gone + (WIDE.gone - DRY.gone) * s
	if own then
		a, fog = a:Lerp(colour(own.ambient), o), fog:Lerp(colour(own.fog), o)
		dry += (own.contrast - dry) * o
		gone += (own.gone - gone) * o
	end
	local k = NIGHT + (1 - NIGHT) * lit
	a, fog = Color3.new(a.R * k, a.G * k, a.B * k), Color3.new(fog.R * k * k, fog.G * k * k, fog.B * k * k)
	a = a:Lerp(colour(now_.ambient), v)
	Lighting.Ambient, Lighting.OutdoorAmbient = a, a
	grade.TintColor = DRY.tint:Lerp(WET.tint, v)
	grade.Saturation = DRY.sat + (WET.sat - DRY.sat) * v
	grade.Contrast = dry + (now_.contrast - dry) * v
	Lighting.ExposureCompensation = DRY.over + (WET.over - DRY.over) * v
	Lighting.FogColor = fog:Lerp(colour(now_.fog), v)
	Lighting.FogEnd = gone + (now_.gone - gone) * v
	Lighting.EnvironmentSpecularScale = DRY.shine + (now_.mirror * 1.6 - DRY.shine) * v
	workspace.Terrain.WaterReflectance = now_.mirror
end

local felt, level, since, heard, settled = 0, 1, 0, 0, 0
-- jump: you are suddenly somewhere else.  quiet: the tape has ended
function Mood.step(now: number, dt: number, eye: Vector3, jump: boolean?, quiet: boolean?)
	local inside = Pools.wet(eye.X, eye.Z)
	Mood.wet = jump and (inside and 1 or 0) or inside and math.min(1, Mood.wet + dt / 1.3) or math.max(0, Mood.wet - dt / 1.3)
	-- before you are in, it is the light of the nearest room that waits for you
	local kind = inside and Pools.light(eye.X, eye.Z) or nil
	if kind and kind ~= Mood.kind then Mood.kind = kind end
	local to = (Glow.kinds :: any)[Mood.kind]
	if to then turn(to, (jump or Mood.wet < 0.05) and 1 or 1 - math.exp(-dt * 2.4)) end
	local wide = Street.inside(eye.X, eye.Z)
	Mood.street = jump and (wide and 1 or 0) or wide and math.min(1, Mood.street + dt / 1.6) or math.max(0, Mood.street - dt / 1.6)
	local find = Finds.at(eye.X, eye.Z)
	local mood = find and find.mood or Office.inside(eye.X, eye.Z) and Office.mood or nil
	if mood and mood ~= own then own, other = mood, -1 end
	Mood.find = jump and (mood and 1 or 0) or mood and math.min(1, Mood.find + dt / 1.6) or math.max(0, Mood.find - dt / 1.6)
	-- your eyes get used to the dark slowly, but when the lamps die or come back it is at once
	if now > felt or jump then felt, level = now + 0.15, inside and 1 or Power.level(eye.X, eye.Z) end
	local want = level * (inside and 1 or Power.glow(Power.at(eye.X, eye.Z), 0.45, now))
	local k = jump and 1 or 1 - math.exp(-dt * (Power.version ~= since and 9 or want > Mood.lit and 2.2 or 1.1))
	if Power.version ~= since and math.abs(want - Mood.lit) < 0.02 and now > settled then since = Power.version elseif Power.version ~= heard then heard, settled = Power.version, now + 2.5 end
	Mood.lit += (want - Mood.lit) * k
	Mood.hum += (math.min(1, want * 1.5) - Mood.hum) * (jump and 1 or 1 - math.exp(-dt * 5))
	local v, s, o = Mood.wet, Mood.street, Mood.find
	light(v * v * (3 - 2 * v), s * s * (3 - 2 * s), o * o * (3 - 2 * o))
	Mood.hush = math.max(v, own and own.hush * o or 0)

	if now > look or jump then
		look = now + 0.2
		local d
		way, d = nearest(eye.X, eye.Z)
		Mood.near = d
		-- round a corner it sounds duller
		blocked = way and not inside and not Place.clear(eye.X, eye.Z, way[1], way[2]) and 1 or 0
		local glow = inside and 0 or math.clamp((d - CLEAR) / (FULL - CLEAR), 0, 1)
		bloom.Enabled = glow > 0
		bloom.Intensity = DRY.bloom * glow
		local want = (inside or d < 170) and Lighting or nil
		if sky.Parent ~= want then sky.Parent = want end
	end
	local out = way and not inside and math.clamp(1 - math.sqrt((way[1] - eye.X) ^ 2 + (way[2] - eye.Z) ^ 2) / FAR, 0, 1) or 0
	local loud = quiet and 0 or math.max(v, out ^ 1.6 * 0.8)
	Mood.dull += ((inside and 0 or blocked) - Mood.dull) * (1 - math.exp(-dt * 5))
	dull.HighGain, dull.MidGain = -26 * Mood.dull, -7 * Mood.dull
	at.WorldPosition = way and not inside and Vector3.new(way[1], eye.Y - 2, way[2]) or eye
	-- two of the same loop half a round apart, each silent where it starts again: no seam
	for i, s in laps do
		local on = loud > 0.003
		if on and not s.IsPlaying then
			s:Play()
			if s.TimeLength > 0 then s.TimePosition = ((laps[1].IsPlaying and laps[1].TimePosition or 0) + (i - 1) * s.TimeLength / 2) % s.TimeLength end
		elseif not on and s.IsPlaying then
			s:Stop()
		end
		if on then s.Volume = LAPS * loud * (s.TimeLength > 0 and math.abs(math.sin(math.pi * s.TimePosition / s.TimeLength)) or 0) end
	end
	if v > 0.5 and not quiet and now > nextDrop then
		nextDrop = now + 1.5 + math.random() ^ 2 * 9
		local i = math.random(#drips)
		local s = drips[i]
		if not s.IsPlaying then
			local a, d = math.random() * 2 * math.pi, 12 + math.random() * 50
			drop.WorldPosition = Vector3.new(eye.X + math.cos(a) * d, -0.6, eye.Z + math.sin(a) * d)
			s.PlaybackSpeed = 0.82 + math.random() * 0.3
			s.Volume = DRIPS[i][4] * (0.5 - d / 180) * (0.6 + math.random() * 0.6)
			s:Play()
		end
	end
end

Mood.state = function() return { laps = laps, drips = drips, dull = dull, bloom = bloom, sky = sky } end
return Mood
