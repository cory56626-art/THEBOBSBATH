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
	-- handed over as arguments, not as an environment: only then does Lune turn the code into machine code, the way Roblox does with --!native
	local names, values = {}, {}
	for k, v in env do table.insert(names, k) table.insert(values, v) end
	local code = "local " .. table.concat(names, ", ") .. " = ... " .. fs.readFile(file)
	cache[path] = luau.load(luau.compile(code, { optimizationLevel = 2 }), { debugName = path, injectGlobals = false, codegenEnabled = true })(table.unpack(values, 1, #names))
	return cache[path]
end
-- some square of the yellow rooms: he is never in a pool room.  pick(): a number of a square
local function dry(pick: () -> number, off: number?): { number }
	local Place = load("shared/Place")
	local r = off or 0
	while true do
		local s = Place.spot(pick(), pick())
		if not (Place.wet(s[1] - r, s[2] - r) or Place.wet(s[1] + r, s[2] - r) or Place.wet(s[1] - r, s[2] + r) or Place.wet(s[1] + r, s[2] + r)) then return s end
	end
end
-- where he stands while he is away from somebody at me.x, me.z (Main, hide)
local function away(me: { x: number, z: number }): { number }
	local Place = load("shared/Place")
	local i, j, di, dj, round = me.x < 720 and Place.squares - 14 or 13, me.z < 720 and Place.squares - 14 or 13, 0, 0, 9
	while true do
		local s = Place.spot(math.clamp(i + di, 0, Place.squares - 1), math.clamp(j + dj, 0, Place.squares - 1))
		if not Place.wet(s[1], s[2]) then return s end
		di, dj = math.random(-round, round), math.random(-round, round)
		round += 1 -- (one corner is the office: further and further round it)
	end
end
-- somebody at me.x, me.z goes that way (dx, dz: one stud long) and pushes open the door in front of them.  Smashed ones are whole again after a while, as in the game (Keeper)
local smashed = {}
local function push(me: { x: number, z: number }, dx: number, dz: number, now: number)
	local Place, Doors = load("shared/Place"), load("shared/Doors")
	local b = Place.gate(me.x, me.z, me.x + dx * 2.5, me.z + dz * 2.5)
	if b then Doors.set(b.door, -Doors.side(b, me.x, me.z), 1) end
	for _, n in Doors.news do if math.abs(n.state) == Doors.GONE then smashed[n.id] = now end end
	table.clear(Doors.news)
	for id, at in smashed do if now - at > 200 or now < at then Doors.again(id) smashed[id] = nil end end
end
return setmetatable({ extra = extra, dry = dry, away = away, push = push }, { __call = function(_, p) return load(p) end })
