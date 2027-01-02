--!strict
-- What everybody can set for themselves (client Options): what there is, how it is the first time you come in, and what a kept one may look like.
-- The server checks with the same file what a device sends it (server Kept).
local Wishes = {}
export type Wishes = { vhs: boolean, loud: number, buzz: number, him: number, steps: number, sway: number, turn: number, size: number, ui: number, see: number, hold: boolean, kneel: boolean, keys: { [string]: string } }
-- what has a key of its own, in the order of the list.  name, words, and the key it starts with
Wishes.keys = {
	{ "run", "Run", "LeftShift" }, { "crouch", "Crouch", "C" }, { "light", "Flashlight", "F" }, { "zoom", "Zoom", "Z" }, { "left", "Lean left", "Q" }, { "right", "Lean right", "E" },
	{ "use", "Open and use", "E" }, { "tapes", "Tapes", "I" }, { "options", "Settings", "Tab" }, { "test", "Test menu", "T" },
}
-- the sliders: from, to, in steps of, and where it starts
-- loud: everything.  buzz: the motor of the camcorder, which was all the way up until version 188 (too loud).  him: all the monsters.  steps: everybody's feet.  size: the buttons for your thumb.  ui: everything flat on the screen.  see: how much you see of what lies on the picture
Wishes.slides = { loud = { 0, 1, 0.05, 1 }, buzz = { 0, 1, 0.05, 0.4 }, him = { 0, 1, 0.05, 1 }, steps = { 0, 1, 0.05, 1 },
	sway = { 0, 1.5, 0.1, 1 }, turn = { 0.3, 2.5, 0.1, 1 }, size = { 0.7, 1.4, 0.1, 1 }, ui = { 0.6, 1.5, 0.1, 1 }, see = { 0.2, 1, 0.1, 0.6 } }
-- the switches
Wishes.switches = { vhs = true, hold = true, kneel = false }
-- every key somebody may pick: not the ones you walk with, and not the ones Roblox needs (Escape, the chat)
Wishes.allowed = {} :: { [string]: string }
for k in ("B C E F G H I J K L M N O P Q R T U V X Y Z"):gmatch("%a") do Wishes.allowed[k] = k end
for i, k in { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Zero" } do Wishes.allowed[k] = tostring(i % 10) end
for k, v in { LeftShift = "Left Shift", RightShift = "Right Shift", LeftControl = "Left Ctrl", RightControl = "Right Ctrl", LeftAlt = "Left Alt", RightAlt = "Right Alt", Tab = "Tab", CapsLock = "Caps Lock", Space = "Space", Return = "Enter",
	Minus = "-", Equals = "=", LeftBracket = "[", RightBracket = "]", Semicolon = ";", Quote = "'", Comma = ",", Period = ".", BackSlash = "\\" } do Wishes.allowed[k] = v end

function Wishes.fresh(): Wishes
	local w: any = { keys = {} }
	for k, v in Wishes.switches do w[k] = v end
	for k, v in Wishes.slides do w[k] = v[4] end
	for _, k in Wishes.keys do w.keys[k[1]] = k[3] end
	return w
end
-- two things on the same key?  Opening something and leaning may share one: E opens as long as there is something to open (Ask)
function Wishes.share(a: string, b: string): boolean return a == "use" and b == "right" or a == "right" and b == "use" or a == "use" and b == "left" or a == "left" and b == "use" end
local function free(keys: { [string]: string }, what: string, name: string): boolean
	for _, k in Wishes.keys do if k[1] ~= what and keys[k[1]] == name and not Wishes.share(what, k[1]) then return false end end
	return true
end
-- what gets another key.  If something else was on it, that gets the old one; if that is no good either, the one it began with, or any that is free
function Wishes.bind(from: { [string]: string }, what: string, name: string): { [string]: string }
	local keys = table.clone(from)
	local old = keys[what]
	if not Wishes.allowed[name] or not old then return keys end
	keys[what] = name
	for _, k in Wishes.keys do
		local o = k[1]
		if o == what or keys[o] ~= name or Wishes.share(what, o) then continue end
		keys[o] = ""
		local pick: string? = nil
		for _, q in { old, k[3], "G", "H", "B", "V", "X", "R", "Y", "U", "J", "K", "L", "M", "N" } do
			if free(keys, o, q) then pick = q break end
		end
		keys[o] = pick :: string
	end
	return keys
end
-- whatever somebody sends or the store gives back, made into something that can be used.  What makes no sense is as it was at first
function Wishes.read(from: unknown): Wishes
	local w: any = Wishes.fresh()
	if type(from) ~= "table" then return w end
	local f = from :: any
	for k in Wishes.switches do if type(f[k]) == "boolean" then w[k] = f[k] end end
	for k, v in Wishes.slides do
		local n = f[k]
		if k == "buzz" and n == false then n = 0 end -- it was a switch once: off stays off
		if type(n) == "number" and n == n then w[k] = math.round(math.clamp(n, v[1], v[2]) / v[3]) / math.round(1 / v[3]) end
	end
	if type(f.keys) == "table" then
		local keys = table.clone(w.keys)
		for _, k in Wishes.keys do
			local name = f.keys[k[1]]
			if type(name) == "string" and Wishes.allowed[name] then keys[k[1]] = name end
		end
		-- something that is newer than what was kept: it gets its key if that is free, or else another one
		for _, k in Wishes.keys do
			if f.keys[k[1]] ~= nil or free(keys, k[1], k[3]) then continue end
			for _, q in { "U", "J", "K", "L", "O", "P", "N", "M", "G", "H", "B", "V" } do
				if free(keys, k[1], q) then keys[k[1]] = q break end
			end
		end
		-- never two things on one key
		local fine = true
		for i, a in Wishes.keys do
			for j = 1, i - 1 do
				local b = Wishes.keys[j]
				if keys[a[1]] == keys[b[1]] and not Wishes.share(a[1], b[1]) then fine = false end
			end
		end
		if fine then w.keys = keys end
	end
	return w
end
return Wishes
