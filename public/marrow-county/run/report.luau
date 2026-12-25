-- How things stand, in a few short lines of words, for whoever's giving the moves. See pilot.luau.
return function(P, V3)
	function P:status()
		local i = self.s:info()
		return "health " .. i.hp .. ", " .. i.place
	end
end
