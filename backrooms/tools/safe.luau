-- lune run tools/safe.luau GAME.rbxl : the inside of a game file, for tools/safe.py.  Only what is known to be ours gets through; anything else is named.
-- Prints { bad = what's wrong, ids = every number of something on Roblox and where it is used, scripts = how many }
local fs, roblox, process, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/process"), require("@lune/serde")
local bad, ids, scripts = {}, {}, 0
local function wrong(...) table.insert(bad, string.format(...)) end
local function uses(id, where) ids[id] = ids[id] or where end

-- what may be in the game at all, and where scripts may be.  A new kind of thing has to be written down here first
local KINDS = {}
for k in ([[Workspace Lighting Players ReplicatedStorage ServerScriptService SoundService StarterPlayer StarterPlayerScripts Folder Model
	Script LocalScript ModuleScript Part MeshPart Bone Motor6D SurfaceAppearance Texture BloomEffect ColorCorrectionEffect]]):gmatch("%S+") do KINDS[k] = true end
local PLACES = { ["ReplicatedStorage.Shared"] = "src/shared", ["ServerScriptService.Server"] = "src/server", ["StarterPlayer.StarterPlayerScripts.Client"] = "src/client" }
local OFF = "StarterPlayer.StarterPlayerScripts.RbxCharacterSounds" -- empty on purpose: switches Roblox's own footsteps off

-- 1. the raw file, so that nothing can hide in a part of it that the reader below doesn't know
local file = fs.readFile(process.args[1])
if file:sub(1, 8) ~= "<roblox!" then wrong("not a Roblox game file") print(serde.encode("json", { bad = bad, ids = ids, scripts = 0 })) process.exit(0) end
local at, last = 33, ""
while at <= #file and last ~= "END\0" do
	local size, full
	last, size, full, at = string.unpack("<c4I4I4xxxx", file, at)
	local s = file:sub(at, at + (if size == 0 then full else size) - 1)
	at += #s
	if size > 0 then
		local kind = if s:sub(1, 4) == "\x28\xB5\x2F\xFD" then "zstd" else "lz4"
		if kind == "lz4" then s = string.pack("<I4", full) .. "\x04\x22\x4D\x18\x60\x70\x73" .. string.pack("<I4", size) .. s .. "\0\0\0\0" end -- Roblox leaves the wrapping off
		local ok, out = pcall(serde.decompress, kind, s)
		s = if ok then out else ""
	end
	if #s ~= full then wrong("a piece of the file can't be read: %s", last) end
	if last == "INST" and #s == full then
		local kind = string.unpack("<s4", s, 5)
		if not KINDS[kind] then wrong("a kind of thing we don't use: %s", kind) end
	end
	for how, rest in s:gmatch("(%a[%w+.-]*)://([^%s%c\"']*)") do
		local id = if how:lower():sub(-10) == "rbxassetid" then rest:match("^%d+") else nil
		if id then uses(id, "in the game file") elseif how:lower():sub(-10) == "rbxassetid" and rest == "" then continue elseif how:lower():sub(-8) ~= "rbxasset" then wrong("an address in the game file: %s://%s", how, rest:sub(1, 60)) end
	end
end
if last ~= "END\0" then wrong("the file stops too early") end

-- 2. every script: is it where one of ours belongs, and word for word the same?
local ours = {}
local function read(dir, path)
	for _, n in fs.readDir(dir) do
		local f, name = dir .. "/" .. n, n:gsub("%.luau$", "")
		if fs.isDir(f) then read(f, path .. "." .. n) continue end
		local class = "ModuleScript"
		if name:match("%.server$") then class = "Script" elseif name:match("%.client$") then class = "LocalScript" end
		name = name:gsub("%.server$", ""):gsub("%.client$", "")
		ours[if name == "init" then path else path .. "." .. name] = { class = class, source = fs.readFile(f), file = f }
	end
end
for path, dir in PLACES do read(dir, path) end
ours[OFF] = { class = "LocalScript", source = "", file = "(empty)" }
local game = roblox.deserializePlace(file)
local function walk(o, path)
	for _, d in o:GetChildren() do
		local here = if path == "" then d.Name else path .. "." .. d.Name
		if d:IsA("LuaSourceContainer") then
			scripts += 1
			local our = ours[here]
			if not our then wrong("a script that isn't ours: %s", here)
			elseif our.seen then wrong("a second script in the same spot: %s", here)
			elseif d.ClassName ~= our.class or d.Source ~= our.source then wrong("a script that was changed: %s", here) end
			if our then our.seen = true end
			local _, link = pcall(function() return tostring(d.LinkedSource) end)
			if link and link:find("%d") then wrong("a script that fetches its words from outside: %s", here) end
		end
		walk(d, here)
	end
end
walk(game, "")
for path, our in ours do if not our.seen then wrong("a script of ours is missing: %s", path) end end
for service, name in { ServerScriptService = "LoadStringEnabled", HttpService = "HttpEnabled" } do
	local s = game:FindFirstChildOfClass(service)
	local ok, on = pcall(function() return s[name] end)
	if s and ok and on then wrong("a switch that has to stay off is on: %s", name) end
end

-- 3. our own scripts: do they only do what they need to?
local SERVICES = {}
for k in ("ContentProvider DataStoreService Lighting PhysicsService Players ReplicatedStorage RunService SoundService StarterGui Stats TextChatService UserGameSettings UserInputService"):gmatch("%S+") do SERVICES[k] = true end
local GAME = { GetService = true, BindToClose = true, PlaceVersion = true, CreatorType = true, CreatorId = true } -- the last two: who owns the game
local NEVER = {} -- fetches or runs something from outside, takes Robux, moves people to other games, or hides what is being called
for k in ([[loadstring getfenv setfenv newproxy _G shared debug plugin LoadStringEnabled HttpEnabled HttpService RequestAsync RequestInternal PostAsync GetObjects InsertService LoadAsset
	LoadAssetVersion LoadAssetAsync AssetService LinkedSource PackageLink ScriptEditorService FindService MarketplaceService PromptPurchase PromptGamePassPurchase PromptProductPurchase
	PromptBundlePurchase PromptPremiumPurchase PromptSubscriptionPurchase ProcessReceipt TeleportService Teleport TeleportAsync TeleportToPlaceInstance TeleportToPrivateServer
	TeleportPartyAsync DataModel FindFirstAncestor FindFirstAncestorOfClass FindFirstAncestorWhichIsA reverse char utf8 fromhex MessagingService MemoryStoreService OpenCloudService BadgeService GuiService OpenBrowserWindow]]):gmatch("%S+") do NEVER[k] = true end
local SUMS = { [104729] = true, [262144] = true, [399963] = true, [15485863] = true, [4294967296] = true, [0x85ebca6b] = true, [0xc2b2ae35] = true } -- big numbers that are only sums

local function pieces(s, file)
	local out, i = {}, 1
	local function add(kind, v) table.insert(out, { kind = kind, v = v }) end
	while true do
		i = s:find("%S", i)
		if not i then return out end
		local eq = s:match("^%-%-%[(=*)%[", i)
		if eq then local _, e = s:find("]" .. eq .. "]", i, true) i = (e or #s) + 1 continue end
		if s:sub(i, i + 1) == "--" then i = s:find("\n", i, true) or #s + 1 continue end
		eq = s:match("^%[(=*)%[", i)
		if eq then
			local a, e = s:find("]" .. eq .. "]", i, true)
			add("text", s:sub(i + #eq + 2, (a or #s + 1) - 1)) i = (e or #s) + 1 continue
		end
		local c = s:sub(i, i)
		if c == "`" then wrong("words with sums inside (`...`), which can't be checked: %s", file) return out end
		if c == '"' or c == "'" then
			local j = i + 1
			while j <= #s and s:sub(j, j) ~= c do j += if s:sub(j, j) == "\\" then 2 else 1 end
			local t = s:sub(i + 1, j - 1)
			if t:find("\\[%dxuz]") then wrong("scrambled words (%s): %s", t:sub(1, 40), file) end
			add("text", t) i = j + 1 continue
		end
		local w = s:match("^[%a_][%w_]*", i)
		if w then add("word", w) i += #w continue end
		w = s:match("^0[xX][%x_]+", i) or s:match("^0[bB][01_]+", i) or s:match("^%d[%d_]*%.?[%d_]*[eE][+-]?[%d_]+", i) or s:match("^%.?%d[%d_]*%.?[%d_]*", i)
		if w and not s:match("^%.%.", i) then
			if w:sub(-1) == "." and s:sub(i + #w, i + #w) == "." then w = w:sub(1, -2) end
			add("number", tonumber((w:gsub("_", ""))) or 0) i += #w continue
		end
		if s:sub(i, i + 1) == ".." then add("..", "..") i += 2 continue end
		if c:byte() > 126 or c:byte() < 32 then wrong("letters that can fool the eye: %s", file) end
		add(c, c) i += 1
	end
end

for _, our in ours do
	local s, file = our.source, our.file
	if s:find("\u{202A}") or s:find("\u{202B}") or s:find("\u{202D}") or s:find("\u{202E}") or s:find("\u{2066}") or s:find("\u{2067}") or s:find("\u{2068}") or s:find("\u{200B}") or s:find("[%z\1-\8\11\12\14-\31\127]") then
		wrong("letters you can't see: %s", file)
	end
	local t = pieces(s, file)
	local function v(i) return t[i] and t[i].v end
	for i, p in t do
		if p.kind == "word" then
			if NEVER[p.v] then wrong("%s in %s", p.v, file) end
			if p.v == "require" then
				-- only something that is inside the game: script.X, or X:WaitForChild(...)
				local ok = v(i + 1) == "(" and t[i + 2] ~= nil and t[i + 2].kind == "word" and ((v(i + 2) == "script" and v(i + 3) == ".") or (v(i + 3) == ":" and v(i + 4) == "WaitForChild"))
				local j, deep = i + 2, 1
				while ok and deep > 0 do
					local q = t[j]
					if not q or q.kind == "number" or q.kind == ".." or q.kind == "[" or q.kind == "{" then ok = false break end
					deep += if q.kind == "(" then 1 elseif q.kind == ")" then -1 else 0
					j += 1
				end
				if not ok then wrong("fetches a script we can't check (require): %s", file) end
			elseif p.v == "GetService" then
				local from = v(i - 1) == ":" and (v(i - 2) == "game" or (v(i - 2) == ")" and v(i - 3) == "(" and v(i - 4) == "UserSettings"))
				if not (from and v(i + 1) == "(" and t[i + 2] and t[i + 2].kind == "text" and SERVICES[v(i + 2)] and v(i + 3) == ")") then wrong("asks Roblox for something we don't use (GetService %s): %s", tostring(v(i + 2)), file) end
			elseif p.v == "Parent" and ((v(i - 1) == "." and v(i - 2) == "workspace") or (v(i + 1) == "." and v(i + 2) == "Parent" and v(i + 3) == "." and v(i + 4) == "Parent")) then
				wrong("climbs up out of its own folder: %s", file)
			elseif p.v == "game" and v(i - 1) ~= "." and v(i - 1) ~= ":" then
				if not ((v(i + 1) == ":" or v(i + 1) == ".") and GAME[v(i + 2)]) then wrong("uses the whole game in a way we don't: %s", file) end
			end
		elseif p.kind == "text" then
			for w in p.v:gmatch("[%a_]+") do if NEVER[w] and #w > 7 then wrong("%s in %s", w, file) end end
			if p.v:find("Service") and not SERVICES[p.v] then wrong("asks Roblox for something we don't use (%s): %s", p.v:sub(1, 40), file) end
			local whole, j = p.v, i -- put together what was cut in pieces: "Ht" .. "tpServ" .. "ice"
			while v(j + 1) == ".." and t[j + 2] and t[j + 2].kind == "text" do whole ..= t[j + 2].v j += 2 end
			if j > i and v(i - 1) ~= ".." then wrong("a name cut in pieces (%s): %s", whole:sub(1, 40), file) end
			if #p.v <= 16 and p.v:find("^%d%d%d%d+$") then uses(p.v, file) end
			for how, rest in p.v:gmatch("(%a*):/+(.*)") do
				if how ~= "rbxassetid" then wrong("an address (%s): %s", p.v:sub(1, 60), file)
				elseif rest:find("^%d+$") then uses(rest, file)
				elseif rest ~= "" or v(i + 1) ~= ".." or not (v(i + 2) == "id" or (v(i + 2) == "Assets" and v(i + 3) == ".")) then wrong("a sound or picture whose number can't be checked: %s", file) end
			end
			if p.v:lower():find("rbxasset") and not p.v:find("^rbxassetid://") or p.v:lower():find("rbxthumb") or p.v:lower():find("asset/%?id") then wrong("an address (%s): %s", p.v:sub(1, 60), file) end
		elseif p.kind == "number" and p.v >= 100000 and p.v % 1 == 0 and not SUMS[p.v] then uses(string.format("%d", p.v), file) end
	end
end
print(serde.encode("json", { bad = bad, ids = ids, scripts = scripts }))
