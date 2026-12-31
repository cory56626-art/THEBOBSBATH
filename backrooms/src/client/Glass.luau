--!strict
-- The black window of the house mirrors the lamps of the ceiling you stand under.  Roblox has no mirrors, so for every lamp it is worked out where you would
-- see it in the glass, and a picture of a lamp is put there.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Street = require(Shared:WaitForChild("Street"))

local Glass = { seen = 0 }
local DOTS = 40 -- to a stud
local MOST = 20 -- lamps in it at once
local FAR = 130 -- studs
local HALF, DEEP = 1.71, 0.81 -- half a lamp
local x0, x1, z, y0, y1 = Street.window[1], Street.window[2], Street.window[3], Street.window[4], Street.window[5]
local H = Rooms.height
local gui: SurfaceGui? = nil
local spots: { ImageLabel } = {}
local lamps: { { number } }? = nil

function Glass.on(p: BasePart, _: any)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = DOTS
	g.LightInfluence = 0
	g.ClipsDescendants = true
	g.MaxDistance = 0
	g.Active = false
	table.clear(spots)
	for i = 1, MOST do
		local l = Instance.new("ImageLabel")
		l.BackgroundTransparency = 1
		l.Image = "rbxassetid://" .. Assets.lens
		l.Visible = false
		l.Parent = g
		spots[i] = l
	end
	g.Parent = p
	gui = g
end

-- where a lamp at lx, lz is seen in the glass from an eye at ex, ey, ez: left, top, right, bottom in studs from the glass's own corner (seen from outside)
function Glass.at(lx: number, lz: number, ex: number, ey: number, ez: number): (number, number, number, number)
	local mid = (z - ez) / (2 * z - lz - ez)
	local near, far = (z - ez) / (2 * z - lz - DEEP - ez), (z - ez) / (2 * z - lz + DEEP - ez)
	local a, b = ex + (lx - HALF - ex) * mid, ex + (lx + HALF - ex) * mid
	-- you look south at it, so what is further west is further right
	return x1 - b, y1 - (ey + (H - ey) * near), x1 - a, y1 - (ey + (H - ey) * far)
end

function Glass.step(eye: Vector3)
	local g = gui
	if not g then return end
	if not g.Parent then gui = nil return end
	local ex, ey, ez = eye.X, eye.Y, eye.Z
	local on = ez < z - 0.5 and z - ez < FAR and math.abs(ex - (x0 + x1) / 2) < FAR
	if g.Enabled ~= on then g.Enabled = on end
	if not on then return end
	if not lamps then
		lamps = {}
		for _, l in (Rooms.at(Street.px, Street.pz + Street.halls) :: any).lamps do
			if not l.y and l[3] > 0 and l[2] < z then table.insert(lamps :: any, l) end
		end
	end
	local n = 0
	local wide, high = x1 - x0, y1 - y0
	for _, l in lamps :: any do
		local a, t, b, d = Glass.at(l[1], l[2], ex, ey, ez)
		if d < t then t, d = d, t end
		if b > 0 and a < wide and d > 0 and t < high and n < MOST then
			n += 1
			local i = spots[n]
			i.Position, i.Size = UDim2.fromOffset(a * DOTS, t * DOTS), UDim2.fromOffset((b - a) * DOTS, math.max(1, (d - t) * DOTS))
			-- the flatter you look at it, the more it mirrors
			local dx, dz = (a + b) / 2 - (x1 - ex), z - ez
			local face = dz / math.sqrt(dx * dx + dz * dz + 0.01)
			i.ImageTransparency = 0.12 + 0.5 * face
			i.Visible = true
		end
	end
	for i = n + 1, Glass.seen do spots[i].Visible = false end
	Glass.seen = n
end
return Glass
