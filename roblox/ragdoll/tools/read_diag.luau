-- Read the flight recorder (Telemetry) back out of the live DataStore, as JSON.
-- Used by tools/diag_report.py, which fills in HOURS; run alone it reads the last 6 hours.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local store = DataStoreService:GetDataStore("BonebreakDiag")
local HOURS = tonumber("__HOURS__") or 6

local out = {}
local keys = {}
local now = os.time()
for back = HOURS - 1, 0, -1 do
	table.insert(keys, os.date("!%Y%m%d-%H", now - back * 3600))
end
-- the older one-key-per-day format, for days before the hourly keys
table.insert(keys, 1, os.date("!%Y%m%d", now))
for _, key in keys do
	local ok, list = pcall(function()
		return store:GetAsync(key)
	end)
	if ok and type(list) == "table" then
		for _, e in list do
			e.k = key
			table.insert(out, e)
		end
	end
end
local selftest = nil
pcall(function()
	selftest = store:GetAsync("selftest")
end)
return HttpService:JSONEncode({ now = now, hours = HOURS, selftestVersion = selftest, entries = out })
