-- Rec: films dummies (and loose parts) on a private test server, for tools/motion.py to draw.
--   local rec = Rec.start({ d1, d2 }, { ball }, { cam = Vector3.new(8, 3, -8), fov = 45, note = "falls" })
--   ... task.wait(5) ...
--   return rec.stop()            -- a table; return it (or a list of several) from the script
local Rec = {}
local RunService = game:GetService("RunService")

local function put(out, cf)
	local p, ax, an = cf.Position, cf:ToAxisAngle()
	for _, v in { p.X * 200, p.Y * 200, p.Z * 200, ax.X * an * 1000, ax.Y * an * 1000, ax.Z * an * 1000 } do
		table.insert(out, string.format("%d", if v == v then math.round(v) else 0))
	end
end

function Rec.start(dummies, props, opts)
	local o = opts or {}
	local film = { fps = 30, note = o.note, fov = o.fov or 45, cam = if o.cam then { o.cam.X, o.cam.Y, o.cam.Z } else { 9, 3.5, -9 },
		at = if o.at then { o.at.X, o.at.Y, o.at.Z } else nil, dolls = {}, boxes = {} }
	local dolls, boxes = {}, {}
	for _, d in dummies do
		local names, c1, parts = {}, {}, {}
		for _, p in d.model:GetChildren() do
			if p:IsA("MeshPart") then
				local mo = p:FindFirstChildOfClass("Motor6D")
				local at = mo.C1.Position
				table.insert(parts, p)
				table.insert(names, p.Name)
				table.insert(c1, { at.X, at.Y, at.Z })
			end
		end
		local head = d.model:FindFirstChild("Head")
		table.insert(film.dolls, { who = d.character or "crash", tint = "#" .. head.Color:ToHex(), parts = names, c1 = c1,
			clear = head.Transparency })
		table.insert(dolls, { d = d, parts = parts, out = {}, mood = {} })
	end
	for _, p in props or {} do
		local round = p:IsA("Part") and p.Shape == Enum.PartType.Ball
		table.insert(film.boxes, { size = { p.Size.X, p.Size.Y, p.Size.Z }, color = "#" .. p.Color:ToHex(), ball = round })
		table.insert(boxes, { p = p, out = {} })
	end
	local n = 0
	local function shot()
		n += 1
		for _, x in dolls do
			for _, p in x.parts do
				put(x.out, p.CFrame)
			end
			local m = x.d.model
			table.insert(x.mood, if m:GetAttribute("State") == "dead" then "d" elseif m:GetAttribute("Awake") == false then "o"
				elseif m:GetAttribute("State") == "stand" then "s" else "h")
		end
		for _, x in boxes do
			put(x.out, if x.p.Parent then x.p.CFrame else CFrame.new(0, -900, 0))
		end
	end
	local t = 0
	local con = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t >= 1 / 30 - 0.002 then
			t = math.min(t - 1 / 30, 1 / 30)
			shot()
		end
	end)
	return {
		film = film,
		stop = function()
			con:Disconnect()
			film.frames = n
			for i, x in dolls do
				film.dolls[i].cf = table.concat(x.out, ",")
				film.dolls[i].mood = table.concat(x.mood)
			end
			for i, x in boxes do
				film.boxes[i].cf = table.concat(x.out, ",")
			end
			return film
		end,
	}
end
