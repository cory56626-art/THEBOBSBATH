#!/usr/bin/env python3
"""python tools/testers.py            : how many people besides the owner have the test menu
   python tools/testers.py add ID     : lets somebody in (their Roblox user ID).  It works from the next time they join; nothing has to be published
   python tools/testers.py remove ID

The list is kept by the game itself (DataStore "BackroomsTesters"), never in these files: everybody can read those."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cloud
what, who = (sys.argv[1:] + ['', ''])[:2]
if what not in ('', 'add', 'remove') or what and not who.isdigit(): sys.exit(__doc__)
st, res, logs, err, _ = cloud.run('''
local store = game:GetService("DataStoreService"):GetDataStore("BackroomsTesters")
local what, who = "%s", %s
local list = store:GetAsync("list") or {}
if what ~= "" then
	local at = table.find(list, who)
	if what == "add" and not at then table.insert(list, who) elseif what == "remove" and at then table.remove(list, at) end
	store:SetAsync("list", list)
	list = store:GetAsync("list")
end
return { many = #list, there = table.find(list, who) ~= nil }
''' % (what, who or '0'))
print(err or '', res)
