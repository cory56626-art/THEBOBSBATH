-- Plays named sounds out of the packed sound sheets (SoundBank, written by tools/upload_sounds.py).
--   Sfx.play("Pacer", "Step1", part, { volume = 1, pitch = 1, range = 80 })
--   Sfx.play("World", "Heartbeat")             -- no part: a 2D sound (your own ears)
--   local s = Sfx.loop("World", "Hum", nil, { volume = 0.4 })
--   Sfx.at("Pacer", "Click", position, opts)   -- at a point in the world
-- A sound whose sheet isn't uploaded yet plays a built-in fallback if there is one, otherwise nothing.
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local Bank = require(script.Parent:WaitForChild("SoundBank"))

local Sfx = {}

type Opts = { volume: number?, pitch: number?, range: number?, minRange: number? }

-- sounds every Roblox client already has
local FALLBACK: { [string]: string } = {
	Step1 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Step2 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Step3 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Step4 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Run1 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Run2 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Run3 = "rbxasset://sounds/action_footsteps_plastic.mp3",
	Click = "rbxasset://sounds/switch.wav",
	Slam = "rbxasset://sounds/collide.wav",
}

local function make(sheet: string, name: string, parent: Instance?, opts: Opts?): (Sound?, number)
	local s = Bank[sheet]
	local r = s and s.Regions[name]
	local o = opts or {}
	local snd = Instance.new("Sound")
	snd.Name = name
	local len
	if r then
		snd.SoundId = s.Id
		snd.PlaybackRegionsEnabled = true
		snd.PlaybackRegion = NumberRange.new(r[1], r[2])
		len = (r[2] - r[1]) / (o.pitch or 1)
	elseif FALLBACK[name] then
		snd.SoundId = FALLBACK[name]
		len = 0.6
	else
		snd:Destroy()
		return nil, 0
	end
	snd.Volume = o.volume or 0.8
	snd.PlaybackSpeed = o.pitch or 1
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = o.minRange or 6
	snd.RollOffMaxDistance = o.range or 80
	snd.Parent = parent or SoundService
	return snd, len
end

function Sfx.play(sheet: string, name: string, parent: Instance?, opts: Opts?): Sound?
	local snd, len = make(sheet, name, parent, opts)
	if snd then
		snd:Play()
		Debris:AddItem(snd, len + 0.3)
	end
	return snd
end

-- pick a random sound from a list of names
function Sfx.any(sheet: string, names: { string }, parent: Instance?, opts: Opts?): Sound?
	return Sfx.play(sheet, names[math.random(1, #names)], parent, opts)
end

-- a one-shot at a point in the world (a tiny invisible anchor part carries it)
function Sfx.at(sheet: string, name: string, pos: Vector3, opts: Opts?): Sound?
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	a.WorldPosition = pos
	local snd, len = make(sheet, name, a, opts)
	if snd then
		snd:Play()
	end
	Debris:AddItem(a, (len or 0) + 0.4)
	return snd
end

function Sfx.loop(sheet: string, name: string, parent: Instance?, opts: Opts?): Sound?
	local snd = make(sheet, name, parent, opts)
	if snd then
		if snd.PlaybackRegionsEnabled then
			snd.LoopRegion = snd.PlaybackRegion
		end
		snd.Looped = true
		snd:Play()
	end
	return snd
end

function Sfx.has(sheet: string, name: string): boolean
	local s = Bank[sheet]
	return s ~= nil and s.Regions[name] ~= nil
end

function Sfx.ids(): { string }
	local list = {}
	for _, s in Bank do
		table.insert(list, s.Id)
	end
	return list
end

return Sfx
