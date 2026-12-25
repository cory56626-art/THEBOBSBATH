-- What stops a line of moves before it's done: being hit, something new, something that's noticed you. See pilot.luau.
return function(P, V3)
	table.insert(P.guards, function(p)
		if not p.s.me.alive then return "you died" end
		return nil
	end)
end
