-- Moves that aren't fighting: walking, turning, doors, picking up, hands and pockets. See pilot.luau.
return function(P, V3)
	local V = P.verbs
	local rad = math.rad
	local function secs(c, or_) return math.clamp(c.n or or_, 0.05, 30) end
	local function walk(keys, or_)
		return function(p, c)
			for _, k in keys do p:hold(k, true) end
			p:wait(secs(c, or_))
			for _, k in keys do p:hold(k, false) end
		end
	end
	V.forward, V.back, V.left, V.right = walk({ "W" }, 1), walk({ "S" }, 1), walk({ "A" }, 0.6), walk({ "D" }, 0.6)
	V.sprint = walk({ "LeftShift", "W" }, 1.5)
	local function round(p, yaw, pitch)
		local B = p.s.client("Body")
		local y, x = B.yaw + rad(yaw), math.clamp(B.pitch + rad(pitch), -1.3, 1.3)
		p:wait(1.5, function()
			local a, b = y - B.yaw, x - B.pitch
			if math.abs(a) + math.abs(b) < 0.004 then return true end
			p:swing(a * 0.7, b * 0.7)
			return false
		end)
	end
	V.turn = function(p, c)
		local n = c.n or 90
		if string.find(c.name, "right") then n = -n elseif string.find(c.name, "round") or string.find(c.name, "around") then n = c.n or 180 end
		round(p, n, 0)
	end
	V.look = function(p, c)
		local n = c.n or 15
		if string.find(c.name, "up") then round(p, 0, n) elseif string.find(c.name, "down") then round(p, 0, -n)
		elseif string.find(c.name, "left") or string.find(c.name, "right") then V.turn(p, c)
		else local x = p:want(c.name) p:look(function() return x:at() end) end
	end
	V.wait = function(p, c) p:wait(secs(c, 1)) end
	local function key(k, after) return function(p, c) p:tap(k, c.n and math.clamp(c.n, 0.05, 20) or 0.08) p:wait(after or 0.3) end end
	V.use, V.torch, V.drop, V.breath, V.mend, V.watch, V.crouch, V.climb = key("E", 0.5), key("F"), key("G"), key("Q"), key("R"), key("T"), key("C"), key("Space", 0.8)
	local SLOT = { "One", "Two", "Three", "Four" }
	V.hand = function(p, c)
		local n = math.clamp(c.n or 1, 1, 4)
		if p.s.client("Interact").bag.hand ~= n then p:tap(SLOT[n]) p:wait(0.7) end
	end
	for a, b in { slot = "hand", equip = "hand", bandage = "mend", heal = "mend", reload = "mend", light = "torch", flashlight = "torch", jump = "climb", duck = "crouch", face = "look" } do P.also[a] = b end
end
