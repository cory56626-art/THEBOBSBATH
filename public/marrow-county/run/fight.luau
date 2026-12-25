-- Fighting: aiming, swinging, shoving, stomping, and seeing one off altogether. See pilot.luau.
return function(P, V3)
	local V = P.verbs
	V.aim = function(p, c)
		if c.name == "off" then p.keep.M2 = nil p:hold("M2", false) p:wait(0.2) return end
		p.keep.M2 = true
		p:hold("M2", true)
		p:wait(0.5)
	end
	V.fire = function(p) p:tap("M1", 0.08) p:wait(0.4) end
	V.hit = function(p) p:tap("M1", 0.2) p:wait(0.5) end
	V.shove = function(p) p:tap("V") p:wait(0.4) end
	V.stomp = function(p) p:tap("V") p:wait(0.4) end
	for a, b in { shoot = "fire", swing = "hit", attack = "fight", kill = "fight" } do P.also[a] = b end
end
