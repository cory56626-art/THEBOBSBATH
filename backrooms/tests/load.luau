-- lets the game's own files run outside Roblox: script.Parent.X becomes a file path
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local cache = {}
local load
local function node(path: string)
	return setmetatable({ __path = path }, { __index = function(_, k)
		if k == "Parent" then return node((path:gsub("/[^/]+$", ""))) end
		if k == "WaitForChild" or k == "FindFirstChild" then return function(_, n) return node(n == "ReplicatedStorage" and "RS" or n == "Shared" and "shared" or path .. "/" .. n) end end
		if k == "Name" then return (path:gsub("^.*/", "")) end
		return node(path .. "/" .. k)
	end })
end
local extra = {}
load = function(path: string)
	if cache[path] ~= nil then return cache[path] end
	local file = fs.isFile("src/" .. path .. ".luau") and "src/" .. path .. ".luau" or "src/" .. path .. "/init.luau"
	local env = { script = node(path), require = function(n) return load(n.__path) end, CFrame = roblox.CFrame, Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, Color3 = roblox.Color3, Enum = roblox.Enum }
	for k, v in extra do env[k] = v end
	cache[path] = luau.load(luau.compile(fs.readFile(file), { optimizationLevel = 2 }), { debugName = path, environment = env, injectGlobals = true, codegenEnabled = true })()
	return cache[path]
end
return setmetatable({ extra = extra }, { __call = function(_, p) return load(p) end })
