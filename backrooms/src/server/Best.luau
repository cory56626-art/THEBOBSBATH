--!strict
-- How long the longest tape of everybody was, in seconds.  Kept between visits if Roblox lets us, and for as long as you are here if it doesn't.
local Best = {}
local best: { [Player]: number } = {}
local store: any = nil
pcall(function() store = game:GetService("DataStoreService"):GetDataStore("BackroomsBest") end)

function Best.open(p: Player)
	best[p] = best[p] or 0
	if not store then return end
	task.spawn(function()
		local ok, kept = pcall(function() return store:GetAsync(tostring(p.UserId)) end)
		if ok and type(kept) == "number" and best[p] then best[p] = math.max(best[p], kept) end
	end)
end
function Best.of(p: Player): number return best[p] or 0 end
-- a tape ended after this many seconds
function Best.ended(p: Player, seconds: number)
	local was = best[p]
	if not was or seconds <= was then return end
	best[p] = seconds
	if not store then return end
	task.spawn(function()
		pcall(function() store:UpdateAsync(tostring(p.UserId), function(kept) return if type(kept) == "number" and kept > seconds then nil else math.floor(seconds) end) end)
	end)
end
function Best.close(p: Player) best[p] = nil end
return Best
