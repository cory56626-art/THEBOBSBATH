--!strict
-- Which key does what.  Everything that listens for a key asks here, so you can change them all (Options).  A gamepad always stays as it is.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Wishes = require(Shared:WaitForChild("Wishes"))
local Keys = { busy = false } -- busy: you are picking a new key right now, so none of them does anything
local PAD: { [string]: Enum.KeyCode } = {
	run = Enum.KeyCode.ButtonL3, crouch = Enum.KeyCode.ButtonR3, light = Enum.KeyCode.ButtonY, zoom = Enum.KeyCode.DPadUp, left = Enum.KeyCode.ButtonL1, right = Enum.KeyCode.ButtonR1, options = Enum.KeyCode.DPadDown, tapes = Enum.KeyCode.DPadLeft,
}
local codes: { [string]: Enum.KeyCode } = {}
Keys.changed = {} :: { () -> () } -- whoever wants to know that they are different now

function Keys.code(name: string): Enum.KeyCode return (Enum.KeyCode :: any)[name] end
function Keys.set(names: { [string]: string })
	for what, name in names do codes[what] = Keys.code(name) end
	for _, tell in Keys.changed do tell() end
end
-- this key has just gone down: is it the one for that?
function Keys.is(i: InputObject, what: string): boolean return not Keys.busy and (i.KeyCode == codes[what] or PAD[what] ~= nil and i.KeyCode == PAD[what]) end
-- and up again: that always counts
function Keys.up(i: InputObject, what: string): boolean return i.KeyCode == codes[what] or PAD[what] ~= nil and i.KeyCode == PAD[what] end
function Keys.pad(i: InputObject, what: string): boolean return PAD[what] ~= nil and i.KeyCode == PAD[what] end
function Keys.of(what: string): Enum.KeyCode return codes[what] end
-- how it is written on the screen
function Keys.word(what: string): string return Wishes.allowed[codes[what].Name] or codes[what].Name end
Keys.set(Wishes.fresh().keys)
return Keys
