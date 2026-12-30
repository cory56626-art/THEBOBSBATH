-- for tests/safe.py: lune run tests/plant.luau GAME.rbxl WHAT OUT.rbxl : hides one bad thing in a copy of the game.  None of them do anything, and the copies never leave this computer
local fs, roblox, process = require("@lune/fs"), require("@lune/roblox"), require("@lune/process")
local game = roblox.deserializePlace(fs.readFile(process.args[1]))
local function at(path) local o = game for n in path:gmatch("[^/]+") do o = assert(o:FindFirstChild(n), n) end return o end
local function put(class, path, props) local o = roblox.Instance.new(class) for k, v in props or {} do o[k] = v end o.Parent = at(path) return o end
local WAYS = {
	["script in the lighting"] = function() put("Script", "Lighting", { Name = "Script", Source = "print(1)" }) end,
	["script inside the pool arches"] = function() put("Script", "ReplicatedStorage/Bodies/Pool/Arch3", { Name = "Weld", Source = "print(1)" }) end,
	["script inside Remainder"] = function() put("LocalScript", "ReplicatedStorage/Bodies/Remainder", { Name = "Animate", Source = "print(1)" }) end,
	["empty script somewhere else"] = function() put("Script", "Workspace", { Name = "Script", Source = "" }) end,
	["script that fetches its words"] = function() at("StarterPlayer/StarterPlayerScripts/RbxCharacterSounds").LinkedSource = "rbxassetid://1818" end,
	["one letter changed in our script"] = function() local s = at("ServerScriptService/Server/Brain") s.Source = s.Source .. " " end,
	["our script swapped for another"] = function() at("StarterPlayer/StarterPlayerScripts/Client/Ears").Source = "return {}" end,
	["words in the empty script"] = function() at("StarterPlayer/StarterPlayerScripts/RbxCharacterSounds").Source = "print(1)" end,
	["second script with our name"] = function() local s = at("ServerScriptService/Server/Main") put("Script", "ServerScriptService/Server", { Name = "Main", Source = s.Source }) end,
	["our script in the wrong spot"] = function() put("Script", "Workspace", { Name = "Main", Source = at("ServerScriptService/Server/Main").Source }) end,
	["our script gone"] = function() at("ServerScriptService/Server/Tapes"):Destroy() end,
	["model that updates itself from outside"] = function() put("PackageLink", "ReplicatedStorage/Bodies/Pool") end,
	["somebody else's sound"] = function() put("Sound", "SoundService", { SoundId = "rbxassetid://9117823639" }) end,
	["somebody else's shape in ours"] = function() at("ReplicatedStorage/Bodies/Pool/Arch3").MeshContent = roblox.Content.fromUri("rbxassetid://1818") end,
	["picture with an old kind of address"] = function() put("Decal", "ReplicatedStorage/Bodies/Pool/Arch3", { Texture = "http://www.roblox.com/asset/?id=1818" }) end,
	["somebody else's picture in our wallpaper"] = function() at("ReplicatedStorage/Papers/wall").TextureContent = roblox.Content.fromUri("rbxassetid://1818") end,
	["somebody else's bumps in our wallpaper"] = function() at("ReplicatedStorage/Papers/wall").NormalMapContent = roblox.Content.fromUri("rbxassetid://1818") end,
	["script inside our wallpaper"] = function() put("Script", "ReplicatedStorage/Papers/wall", { Name = "Script", Source = "print(1)" }) end,
	["address that isn't Roblox"] = function() at("ReplicatedStorage/Bodies/Pool/Arch3").TextureContent = roblox.Content.fromUri("https://example.com/x.png") end,
	["loading words as code switched on"] = function() game:GetService("ServerScriptService").LoadStringEnabled = true end,
	["talking to the internet switched on"] = function() game:GetService("HttpService").HttpEnabled = true end,
	["hidden message to the server"] = function() put("RemoteEvent", "ReplicatedStorage", { Name = "Event" }) end,
	["tool in the storage"] = function() put("Tool", "ReplicatedStorage") end,
}
assert(WAYS[process.args[2]], "no such way")()
fs.writeFile(process.args[3], roblox.serializePlace(game))
