-- cloud.py run tests/panel.luau VERSION : the settings, the VHS filter, the buzz and the locked doors' sounds on Roblox's own machines
local SP, CP = game:GetService("StarterPlayer"), game:GetService("ContentProvider")
local out = {}
local function say(...) table.insert(out, string.format(...)) print(string.format(...)) end
local C = SP.StarterPlayerScripts.Client:Clone()
local home = Instance.new("Folder") home.Name = "Home" home.Parent = workspace
for _, n in { "Options", "Vhs", "Screen" } do
	local m, k = C:FindFirstChild(n), 0
	m.Source, k = m.Source:gsub('Players%.LocalPlayer:WaitForChild%("PlayerGui"%)', "workspace.Home") -- there is nobody here to have a screen
	if k ~= 1 then say("%s: no screen in it", n) end
end
C.Parent = workspace
local need: any = require
local function try(name, f) local ok, e = pcall(f) say("%s: %s", name, ok and "fine" or "FAULT " .. tostring(e)) end
local all = {}
local Vhs, Motor, Options, Screen, Creaks, Keys = need(C.Vhs), need(C.Motor), need(C.Options), need(C.Screen), need(C.Creaks), need(C.Keys)
local function more(list) for _, i in list or {} do table.insert(all, i) end end
try("filter", function() more(Vhs.load()) end)
try("buzz", function() more(Motor.load()) end)
try("creaks", function() more(Creaks.load()) end)
local sent
try("settings", function() Options.load(function() end, function(w) sent = w end) end)
try("buttons grow", function() Screen.load() Screen.size(1.3) end)
try("show", function() Options.show(true) Options.show(false) Options.testers() Options.play(true) end)
try("take", function() Options.take({ vhs = false, keys = { run = "C" } }) end)
say("taken: filter %s, running on %s", tostring(Options.wishes.vhs), tostring(Options.wishes.keys.run))
try("step", function() for i = 1, 240 do Vhs.step(i / 60, 1 / 60, (i % 60) / 60, i > 120, i > 200) Motor.step(1 / 60, i > 60) Options.step(i / 60) end Vhs.jolt() Vhs.set(false) Vhs.set(true) end)
local t = os.clock()
for i = 1, 2000 do Vhs.step(4 + i / 60, 1 / 60, 0.5, false, false) Motor.step(1 / 60, false) end
say("both cost %.3f ms a frame", (os.clock() - t) / 2)
local bad = 0
CP:PreloadAsync(all, function(id, s) if s ~= Enum.AssetFetchStatus.Success then bad += 1 say("didn't load: %s %s", id, s.Name) end end)
say("%d sounds and pictures, %d didn't load", #all, bad)
for _, i in all do if i:IsA("Sound") and i.PlaybackRegionsEnabled then say("%s: %.1f s long, plays %.1f to %.1f, %s", i.Name, i.TimeLength, i.PlaybackRegion.Min, i.PlaybackRegion.Max, i.IsLoaded and "loaded" or "NOT LOADED") end end
return table.concat(out, "\n")
