--!strict
-- Everybody's own settings (shared Wishes), kept between visits if Roblox lets us.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Wishes = require(Shared:WaitForChild("Wishes"))
local Kept = {}
type One = { wishes: any, ready: boolean, due: number?, told: number }
local all: { [Player]: One } = {}
local store: any = nil
pcall(function() store = game:GetService("DataStoreService"):GetDataStore("BackroomsSettings") end)
local LATER = 6 -- seconds after the last change it is written down, so that a slider is one write and not fifty

function Kept.open(p: Player)
	local one: One = { wishes = nil, ready = store == nil, due = nil, told = 0 }
	all[p] = one
	if not store then return end
	task.spawn(function()
		local ok, kept = pcall(function() return store:GetAsync(tostring(p.UserId)) end)
		-- whatever you have changed since then counts more
		if ok and kept ~= nil and one.wishes == nil then one.wishes = Wishes.read(kept) end
		one.ready = true
	end)
end
-- nil: you have never changed anything (or Roblox didn't answer)
function Kept.of(p: Player): any
	local one = all[p]
	local t = os.clock()
	while one and not one.ready and os.clock() - t < 6 do task.wait(0.1) end
	return one and one.wishes
end
function Kept.set(p: Player, wishes: unknown, now: number): boolean
	local one = all[p]
	if not one or now - one.told < 0.15 then return false end
	one.told = now
	one.wishes = Wishes.read(wishes)
	one.due = now + LATER
	return true
end
local function write(p: Player, one: One)
	one.due = nil
	if not store then return end
	local id, what = tostring(p.UserId), one.wishes
	task.spawn(function() pcall(function() store:SetAsync(id, what) end) end)
end
function Kept.step(now: number)
	for p, one in all do if one.due and now > one.due then write(p, one) end end
end
function Kept.close(p: Player)
	local one = all[p]
	all[p] = nil
	if one and one.due then write(p, one) end
end
return Kept
