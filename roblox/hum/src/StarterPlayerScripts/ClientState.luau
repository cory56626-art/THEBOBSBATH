-- What this client's scripts share: am I an explorer or an entity, is the viewfinder up, my logbook, cooldowns.
-- Scripts read fields directly and listen to State.changed (fired with the name of what changed).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Grid = require(ReplicatedStorage:WaitForChild("Grid"))
local LevelData = require(ReplicatedStorage:WaitForChild("LevelData"))

local State = {
	grid = Grid.new(LevelData), -- this client's copy of the level grid (Atmos keeps its outages current)
	role = "survivor",
	entity = nil :: string?,
	returnAt = 0, -- os.clock() when an entity may turn back
	aiming = false,
	lightOn = false,
	battery = 100,
	stamina = 100,
	winded = false,
	logbook = nil :: any,
	cooldowns = {} :: { [string]: number }, -- ability -> os.clock() when ready
	sprinting = false,
	menuOpen = false,
}
local ev = Instance.new("BindableEvent")
State.changed = ev.Event

function State.set(key: string, value: any)
	(State :: any)[key] = value
	ev:Fire(key, value)
end

return State
