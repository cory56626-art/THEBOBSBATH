-- Read the play-session diagnostics (Diagnostics.server) for a UTC day: python3 tools/run_luau.py tools/read_diag.luau
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("BonebreakDiag")
local out = {}
for back = 0, 1 do
	local key = os.date("!%Y%m%d", os.time() - back * 86400)
	local ok, list = pcall(function()
		return store:GetAsync(key)
	end)
	if ok and type(list) == "table" then
		table.insert(out, ("== %s (%d entries)"):format(key, #list))
		for i = math.max(1, #list - 150), #list do
			local e = list[i]
			table.insert(out, ("%s %s %s: %s"):format(os.date("!%H:%M:%S", e.t), e.s, e.src, e.m))
		end
	end
end
return table.concat(out, "\n")
