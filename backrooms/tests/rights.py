#!/usr/bin/env python3
"""python tests/rights.py : may the game's own scripts do everything they do?

Scripts we send to Roblox ourselves (cloud.py) have more rights than the game's.  So a thing can work in every test there and still stop the game dead:
version 145 would have.  This asks Roblox about every property our scripts set and everything they call, on every kind of thing we use."""
import os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(ROOT, 'tools'))
import cloud
# looked at by hand: ours is a different kind of thing with the same word
FINE = {'set Constraint.Active', 'set JointInstance.Active', 'set Motor6D.Active', 'set WeldConstraint.Active', 'call RunService.Stop'}
sets, calls, kinds = {}, {}, {'Workspace', 'Terrain', 'Camera', 'Player', 'Model', 'Part', 'MeshPart', 'Bone', 'Humanoid', 'Decal', 'Texture', 'Animator', 'Motor6D', 'PlayerGui', 'ScreenGui'}
for at, _, files in os.walk(os.path.join(ROOT, 'src')):
    for f in files:
        if not f.endswith('.luau') or os.path.basename(at) == 'Clips': continue
        s = re.sub(r'--\[(=*)\[.*?\]\1\]', '', open(os.path.join(at, f)).read(), flags=re.S)
        kinds |= set(re.findall(r'(?:Instance\.new|GetService|IsA|FindFirstChild(?:Which|Of)\w+|remote)\(\s*"(\w+)"', s))
        for n, line in enumerate(s.split('\n'), 1):
            line = re.sub(r'"[^"]*"', '""', line).split('--')[0]
            for part in re.split(r';|\bthen\b|\bdo\b|\belse\b', line):
                m = re.match(r'(.*?[\w\])])\s*(?:[-+*/^%]|//|\.\.)?=(?!=)', part)
                if m and 'local ' not in m[1] and 'function' not in m[1]:
                    for w in re.findall(r'\.([A-Z]\w+)\s*(?=,|$)', m[1]): sets.setdefault(w, f'{f}:{n}')
            for w in re.findall(r':([A-Z]\w+)\s*\(', line): calls.setdefault(w, f'{f}:{n}')
q = lambda l: ', '.join('"%s"' % w for w in sorted(l))
st, res, logs, err, _ = cloud.run('''
local R = game:GetService("ReflectionService")
local sets, calls, out, seen = { %s }, { %s }, {}, 0
local function has(t, w) for _, k in t do if k == w then return true end end return false end
-- Roblox leaves out what no game script may do, or names one of these
local function free(p, how)
	local need = p.Permits and p.Permits[how]
	if need == nil then return false end
	for w in tostring(need):gmatch("%%a+") do if has({ "Plugin", "PluginOrOpenCloud", "OpenCloud", "LocalUser", "WritePlayer", "RobloxScript", "RobloxEngine", "NotAccessible", "CapabilityControl" }, w) then return false end end
	return true
end
for _, kind in { %s } do
	local ok, all = pcall(function() return R:GetPropertiesOfClass(kind) end)
	if not ok or not all then continue end
	for _, p in all do if has(sets, p.Name) then seen += 1 if not free(p, "Write") then table.insert(out, "set " .. kind .. "." .. p.Name) end end end
	local ok2, m = pcall(function() return R:GetMethodsOfClass(kind) end)
	if ok2 and m then for _, p in m do if has(calls, p.Name) then seen += 1 if not free(p, "Call") then table.insert(out, "call " .. kind .. "." .. p.Name) end end end end
end
return { seen = seen, out = out }
''' % (q(sets), q(calls), q(kinds)))
bad = [x for r in res for x in (r['out'] or []) if x not in FINE] if res else ['no answer']
print(len(sets), 'set', len(calls), 'called', len(kinds), 'kinds'); print(st, err or '', res[0]['seen'] if res else '', 'looked at')
for b in bad: print('WRONG', b, 'at', {**sets, **calls}.get(b.split('.')[-1], '?'))
print('all right' if not bad else 'not right'); sys.exit(bool(bad))
