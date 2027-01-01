--!strict
-- What is left of people.  Whoever gets caught, you or somebody else, is a body of ours from that moment on (Limp), with its blood (Blood) and its sounds (Ends).
-- It stays where it fell for a while: on your next tape you may find yourself lying there.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Kill = require(Shared:WaitForChild("Kill"))
local Tall = require(Shared:WaitForChild("Tall"))
local Grip = require(Shared:WaitForChild("Grip"))
local Still = require(Shared:WaitForChild("Still"))
local Client = script.Parent
local Limp = require(Client:WaitForChild("Limp"))
local Blood = require(Client:WaitForChild("Blood"))
local Ends = require(Client:WaitForChild("Ends"))

local Remains = {}
local STAYS, MOST = 90, 3 -- seconds, and how many at once
local RESTS = 9 -- seconds after the touch: from then on nothing of it moves
-- how: "rip" (Remainder, at is a Kill.Plan), "snap" (the Familiar, at is Tall.spot and where you stood) or "slam" (the Still Life, at is where he stands: Grip)
export type One = { of: Model, how: string, at: any, mine: boolean, limp: any, blood: any, u: number, age: number, fed: boolean, hushed: boolean }
Remains.all = {} :: { One }

function Remains.begin(character: Model, how: string, at: any, mine: boolean): One?
	local limp = Limp.new(character)
	if not limp then return nil end
	local one: One = { of = character, how = how, at = at, mine = mine, limp = limp, blood = nil, u = 0, age = 0, fed = true, hushed = false }
	table.insert(Remains.all, one)
	while #Remains.all > MOST do Remains.drop(Remains.all[1]) end
	return one
end
function Remains.of(character: Model): One?
	for _, one in Remains.all do if one.of == character then return one end end
	return nil
end
function Remains.drop(one: One)
	one.limp:drop()
	if one.blood then Blood.wipe(one.blood) end
	local i = table.find(Remains.all, one)
	if i then table.remove(Remains.all, i) end
end
-- the server says it wasn't so
function Remains.undo(one: One)
	one.limp:undo()
	Ends.hush()
	Remains.drop(one)
end

-- once a frame for each that is still going on.  u: seconds since the touch.  ear: your camera
function Remains.step(one: One, u: number, ear: Vector3)
	u = math.max(one.u, u)
	one.u, one.fed = u, true
	if one.how == "rip" then
		one.limp:torn(one.at, u, one.mine)
		if u > Kill.RIP and not one.blood then
			local lies = Kill.body(one.at, Kill.LET + 3)
			local neck = lies * Vector3.new(0, 1.35, 0)
			one.blood = Blood.spill(Kill.lens(one.at, Kill.RIP).Position - Vector3.new(0, 1.15, 0), neck.X, neck.Z)
		end
		if one.blood then Blood.step(one.blood, u - Kill.RIP, u - Kill.LET - 0.95) end
	elseif one.how == "slam" then
		one.limp:slammed(one.at, u, one.mine)
		if u > Grip.SLAM and not one.blood then
			local p = Still.eyes(one.at, Grip.SLAM).Position
			one.blood = Blood.spill(Vector3.new(p.X, 0.5, p.Z), p.X, p.Z, 1.9)
		end
		if one.blood then Blood.step(one.blood, u - Grip.SLAM, u - Grip.SLAM - 0.1) end
	else
		one.limp:snapped(one.at, u, one.mine)
	end
	if one.hushed then return end
	Ends.step(one.how, u, one.limp.root.Position, ear, one.mine)
	-- your own head hears nothing once it is over.  Only the quick one is so quick that the rest of you still lands
	if u > (one.how == "rip" and (one.mine and Kill.OFF or 4.9) or one.how == "slam" and (one.mine and Grip.OFF or 4.6) or 1.9) then
		one.hushed = true
		Ends.hush()
	end
end

-- once a frame, after that: the ones nobody has any more go on falling by themselves, and lie there, and are gone
function Remains.tend(dt: number, ear: Vector3)
	for i = #Remains.all, 1, -1 do
		local one = Remains.all[i]
		one.age += dt
		if one.age > STAYS then
			Remains.drop(one)
			continue
		end
		if not one.fed then
			if one.u < RESTS then
				Remains.step(one, one.u + dt, ear)
			elseif one.of.Parent then
				for _, d in one.limp.hid do d.LocalTransparencyModifier = 1 end
			end
		end
		one.fed = false
	end
end
return Remains
