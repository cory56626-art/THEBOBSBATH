-- Each player's Logbook: the places they've photographed (best stars), the entities they've caught on camera,
-- and a few counts. Kept in a DataStore (saved a little after each change, when they leave and at shutdown).
-- Players' attributes Found (places logged) and Stars mirror it for the roster.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Logbook = {}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("HumLogbook_v1")
end)

export type Data = {
	places: { [string]: { s: number, t: number } }, entities: { [string]: number },
	photos: number, catches: number, caught: number, entityTurns: number,
}

local data: { [Player]: Data } = {}
local dirty: { [Player]: number } = {}
local loaded: { [Player]: boolean } = {}
Logbook.changed = nil :: ((Player, Data) -> ())?

local function blank(): Data
	return { places = {}, entities = {}, photos = 0, catches = 0, caught = 0, entityTurns = 0 }
end

local function mirror(player: Player)
	local d = data[player]
	if not d then
		return
	end
	local found, stars = 0, 0
	for _, p in d.places do
		found += 1
		stars += p.s
	end
	player:SetAttribute("Found", found)
	player:SetAttribute("Stars", stars)
	if Logbook.changed then
		Logbook.changed(player, d)
	end
end

local function key(player: Player): string
	return "u" .. player.UserId
end

function Logbook.load(player: Player)
	local d = blank()
	if store and player.UserId > 0 then
		for attempt = 1, 3 do
			local ok, saved = pcall(function()
				return (store :: DataStore):GetAsync(key(player))
			end)
			if ok then
				if type(saved) == "table" then
					d.places = if type(saved.places) == "table" then saved.places else {}
					d.entities = if type(saved.entities) == "table" then saved.entities else {}
					d.photos = tonumber(saved.photos) or 0
					d.catches = tonumber(saved.catches) or 0
					d.caught = tonumber(saved.caught) or 0
					d.entityTurns = tonumber(saved.entityTurns) or 0
				end
				loaded[player] = true
				break
			end
			task.wait(attempt)
		end
	end
	if not player.Parent then
		return -- left while loading
	end
	data[player] = d
	mirror(player)
end

function Logbook.get(player: Player): Data?
	return data[player]
end

local function touch(player: Player)
	dirty[player] = dirty[player] or os.clock()
	mirror(player)
end

-- returns isNew, improved, best stars
function Logbook.recordPlace(player: Player, placeId: string, stars: number): (boolean, boolean, number)
	local d = data[player]
	if not d then
		return false, false, 0
	end
	d.photos += 1
	local had = d.places[placeId]
	if not had then
		d.places[placeId] = { s = stars, t = os.time() }
		touch(player)
		return true, false, stars
	elseif stars > had.s then
		had.s = stars
		touch(player)
		return false, true, stars
	end
	touch(player)
	return false, false, had.s
end

function Logbook.recordEntity(player: Player, kind: string): boolean
	local d = data[player]
	if not d then
		return false
	end
	local isNew = (d.entities[kind] or 0) == 0
	d.entities[kind] = (d.entities[kind] or 0) + 1
	touch(player)
	return isNew
end

function Logbook.bump(player: Player, field: string)
	local d = data[player] :: any
	if d and type(d[field]) == "number" then
		d[field] += 1
		touch(player)
	end
end

local function save(player: Player)
	local d = data[player]
	if not d or not store or player.UserId <= 0 or RunService:IsStudio() then
		dirty[player] = nil
		return
	end
	if not loaded[player] then
		-- the load failed: don't overwrite their saved book with this session's partial one
		dirty[player] = nil
		return
	end
	dirty[player] = nil
	pcall(function()
		(store :: DataStore):SetAsync(key(player), d, { player.UserId })
	end)
end

task.spawn(function()
	while true do
		task.wait(5)
		for p, since in dirty do
			if os.clock() - since > 20 then
				task.spawn(save, p)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	save(p)
	data[p] = nil
	dirty[p] = nil
	loaded[p] = nil
end)

game:BindToClose(function()
	local left = 0
	for p in data do
		left += 1
		task.spawn(function()
			save(p)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 20 do
		task.wait(0.2)
	end
end)

return Logbook
