-- lune run tools/safe.luau GAME.rbxl : before every publish.  Is every script in there word for word one of ours, and does nothing fetch or run code from outside?
local fs, roblox, process = require("@lune/fs"), require("@lune/roblox"), require("@lune/process")
local ours = { [""] = "empty on purpose: switches Roblox's own footsteps off" }
local function read(d) for _, n in fs.readDir(d) do local p = d .. "/" .. n if fs.isDir(p) then read(p) elseif n:match("%.luau$") then ours[fs.readFile(p)] = p end end end
read("src")
local OUTSIDE = { "loadstring", "getfenv", "setfenv", "HttpService", "InsertService", "LoadAsset", "MarketplaceService", "TeleportService", "require%s*%(%s*%d" }
local scripts, bad = 0, 0
for _, d in roblox.deserializePlace(fs.readFile(process.args[1])):GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		scripts += 1
		if not ours[d.Source] then bad += 1 print("NOT OURS: " .. d:GetFullName()) end
		for _, w in OUTSIDE do if d.Source:find(w) then bad += 1 print("REACHES OUTSIDE (" .. w .. "): " .. d:GetFullName()) end end
	end
end
print(string.format("%d scripts, %d wrong", scripts, bad))
if bad > 0 then process.exit(1) end
