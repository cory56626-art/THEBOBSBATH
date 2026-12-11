-- Saves what the Pacer has learned, between sessions (DataStore "PacerMemory2"):
--   "u<userId>"  one wanderer's habits
--   "everyone"   everyone's habits merged (so it already knows what people tend to do when you're new)
-- Every call is protected: without DataStore access (Studio with API access off) it just doesn't remember.

local DataStoreService = game:GetService("DataStoreService")

local Memory = {}

local store: any = nil
local ok = pcall(function()
	store = DataStoreService:GetDataStore("PacerMemory2")
end)
if not ok then
	store = nil
end

function Memory.available(): boolean
	return store ~= nil
end

function Memory.load(key: string): any?
	if not store then
		return nil
	end
	for attempt = 1, 3 do
		local good, value = pcall(function()
			return store:GetAsync(key)
		end)
		if good then
			return value
		end
		task.wait(attempt)
	end
	return nil
end

function Memory.save(key: string, value: any): boolean
	if not store then
		return false
	end
	local good = pcall(function()
		store:SetAsync(key, value)
	end)
	return good
end

-- merge what one wanderer taught it this session into the shared "everyone" record, safely against other servers doing the same
function Memory.mergeShared(Habits: any, habits: any, scale: number): any?
	if not store then
		return nil
	end
	local merged = nil
	pcall(function()
		store:UpdateAsync("everyone", function(old)
			local h = Habits.new(old)
			h:newSession(0.97) -- the crowd's old habits fade slowly too
			h:absorb(habits, scale)
			merged = h
			return h:data()
		end)
	end)
	return merged
end

return Memory
