--!strict
-- What changes when you come out of the yellow rooms into the pool rooms: the light turns pale and cool, the hum of the lamps stays behind,
-- and there is water: lapping at the tiles, and now and then a drop from a long way up.  You hear it through the doorway before you see it.
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Place = require(Shared:WaitForChild("Place"))
local Pools = require(Shared:WaitForChild("Pools"))

local Mood = { wet = 0, near = 0, dull = 0 }
local FAR = 70 -- studs from a doorway you can still just hear the water
local LAPS = 6 -- how loud it is inside.  It is a very quiet recording
-- real recordings from the sound library Roblox gives every game (Pro Sound Effects)
local LAPPING = 9126195224 -- "Water Lap, Small Pool or Hot Tub, Small Movements"
local DRIPS = { -- "Water Drips into Filled Bowl, Cave, Reverberant": which recording, from when to when, how loud
	{ 9126190654, 1.55, 2.15, 0.35 }, { 9126190654, 3.80, 4.44, 0.5 }, { 9126190654, 4.44, 5.15, 1.1 }, { 9126190654, 5.75, 7.3, 1.0 },
	{ 9126190860, 3.23, 3.85, 0.5 }, { 9126190860, 4.17, 4.98, 0.8 }, { 9126190860, 5.73, 6.45, 0.8 }, { 9126190860, 7.74, 8.34, 0.7 }, { 9126190860, 10.79, 11.36, 1.0 },
}
local DRY = { ambient = Color3.new(0.47, 0.37, 0.18), tint = Color3.new(1, 0.985, 0.94), sat = 0.04, contrast = 0.06, bloom = 0.25, size = 18, over = 1.6 }
local WET = { ambient = Color3.new(0.46, 0.53, 0.53), tint = Color3.new(0.985, 1, 1), sat = 0, contrast = 0.05, bloom = 0.42, size = 26, over = 1.35 }

local sky: Sky
local bloom, grade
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
	bloom, grade = Lighting:WaitForChild("Bloom") :: BloomEffect, Lighting:WaitForChild("Grade") :: ColorCorrectionEffect
	-- what the water mirrors.  There is no sky in here, only pale nothing
	sky = Instance.new("Sky")
	local id = "rbxassetid://" .. Assets.sky
	sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt, sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = id, id, id, id, id, id
	sky.StarCount, sky.CelestialBodiesShown = 0, false

	local group = Instance.new("SoundGroup")
	group.Name = "Water"
	dull = Instance.new("EqualizerSoundEffect")
	dull.LowGain, dull.MidGain, dull.HighGain = 0, 0, 0
	dull.Parent = group
	group.Parent = SoundService
	local hall = Instance.new("SoundGroup")
	hall.Name = "Hall"
	local echo = Instance.new("ReverbSoundEffect")
	echo.DecayTime, echo.Density, echo.Diffusion, echo.DryLevel, echo.WetLevel = 3.2, 1, 1, 0, -7
	echo.Parent = hall
	hall.Parent = SoundService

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

local function light(v: number)
	if math.abs(v - shown) < 0.002 and not (v ~= shown and (v == 0 or v == 1)) then return end
	shown = v
	local a = DRY.ambient:Lerp(WET.ambient, v)
	Lighting.Ambient, Lighting.OutdoorAmbient = a, a
	grade.TintColor = DRY.tint:Lerp(WET.tint, v)
	grade.Saturation = DRY.sat + (WET.sat - DRY.sat) * v
	grade.Contrast = DRY.contrast + (WET.contrast - DRY.contrast) * v
	bloom.Intensity = DRY.bloom + (WET.bloom - DRY.bloom) * v
	bloom.Size = DRY.size + (WET.size - DRY.size) * v
	bloom.Threshold = DRY.over + (WET.over - DRY.over) * v
end

-- jump: you are suddenly somewhere else.  quiet: the tape has ended
function Mood.step(now: number, dt: number, eye: Vector3, jump: boolean?, quiet: boolean?)
	local inside = Place.wet(eye.X, eye.Z)
	Mood.wet = jump and (inside and 1 or 0) or inside and math.min(1, Mood.wet + dt / 1.3) or math.max(0, Mood.wet - dt / 1.3)
	local v = Mood.wet
	light(v * v * (3 - 2 * v))

	if now > look or jump then
		look = now + 0.2
		local d
		way, d = nearest(eye.X, eye.Z)
		Mood.near = d
		-- round a corner it sounds duller
		blocked = way and not inside and not Place.clear(eye.X, eye.Z, way[1], way[2]) and 1 or 0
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

Mood.state = function() return { laps = laps, drips = drips, dull = dull, sky = sky } end
return Mood
