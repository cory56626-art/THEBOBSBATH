--!strict
-- How loud everything is for you: the sliders in the settings (Options).  Every sound in the game hangs under one of these, so each slider reaches all of them.
-- They come after everything that shapes a sound, so turning something down never changes what it sounds like.
local SoundService = game:GetService("SoundService")
local Mix = {}
local function group(name: string, parent: Instance): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name, g.Volume = name, 1
	g.Parent = parent
	return g
end
Mix.all = group("Everything", SoundService)
Mix.him = group("Monsters", Mix.all) -- their feet, their voices, and how it ends
Mix.steps = group("Footsteps", Mix.all) -- yours and everybody else's
Mix.tape = group("Camcorder", Mix.all) -- the buzz
function Mix.set(w: { loud: number, buzz: number, him: number, steps: number })
	Mix.all.Volume, Mix.tape.Volume, Mix.him.Volume, Mix.steps.Volume = w.loud, w.buzz, w.him, w.steps
end
return Mix
