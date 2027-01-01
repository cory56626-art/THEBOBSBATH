--!strict
-- A short record of every session (what he did, how fast the game ran), so it can be read afterwards.  No names, no ids.
-- The only chat in it is the owner's and the testers' own (client Said).
local Tapes = {}
local open: { [Player]: { lines: { string }, began: number } } = {}
local store: any = nil
pcall(function() store = game:GetService("DataStoreService"):GetDataStore("BackroomsTapes") end)

function Tapes.open(p: Player)
	open[p] = { lines = { string.format("version %d", game.PlaceVersion) }, began = os.clock() }
end
function Tapes.write(p: Player, text: string)
	local t = open[p]
	if t and #t.lines < 1500 then table.insert(t.lines, string.format("%.1f %s", os.clock() - t.began, text)) end
end
function Tapes.all(text: string)
	for p in open do Tapes.write(p, text) end
end
function Tapes.close(p: Player)
	local t = open[p]
	open[p] = nil
	if not t or not store then return end
	local key = os.date("!%m-%d/%H%M%S") :: string
	pcall(function() store:SetAsync(key, { lines = t.lines, seconds = os.clock() - t.began }) end)
end
game:BindToClose(function()
	local left = 0
	for p in open do
		left += 1
		task.spawn(function() Tapes.close(p); left -= 1 end)
	end
	local t = os.clock()
	while left > 0 and os.clock() - t < 20 do task.wait(0.1) end
end)
return Tapes
