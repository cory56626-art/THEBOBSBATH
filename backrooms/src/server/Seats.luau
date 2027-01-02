--!strict
-- The chairs in front of the television (shared Telly).  One of them is yours as long as you sit on it: you are held there, and everybody sees you sitting.  Walk, and you get up.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Telly = require(Shared:WaitForChild("Telly"))
local Seats = {}
local REACH = 9 -- studs: from so far off you sit down
local taken: { [number]: Player } = {}

function Seats.of(p: Player): number?
	for k, who in taken do if who == p then return k end end
	return nil
end
-- k: which one
function Seats.sit(p: Player, root: BasePart, k: unknown): boolean
	if type(k) ~= "number" then return false end
	local s = Telly.seats[k]
	if not s or taken[k] or Seats.of(p) or (root.Position.X - s.x) ^ 2 + (root.Position.Z - s.z) ^ 2 > REACH * REACH then return false end
	taken[k] = p
	local body = root.Parent :: Model
	root.Anchored = true
	body:PivotTo(Telly.sits(s))
	body:SetAttribute("Seat", k)
	return true
end
-- up again.  root: nothing if something else decides where you are from now on
function Seats.up(p: Player, root: BasePart?)
	local k = Seats.of(p)
	if not k then return end
	taken[k] = nil
	local body = p.Character
	if body then body:SetAttribute("Seat", nil) end
	if not root then return end
	(root.Parent :: Model):PivotTo(Telly.up(Telly.seats[k]))
	root.Anchored = false
	-- your own device moves you again
	pcall(function() root:SetNetworkOwner(p) end)
end
return Seats
