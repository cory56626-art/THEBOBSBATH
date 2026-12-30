# before every publish.  Has Roblox approved every sound, picture and shape the game uses, and is anything that isn't ours really only a sound or picture?  python safe.py
import cloud, glob, json, os, re, sys
ours = set(map(str, json.load(open(os.path.join(cloud.HERE, 'assets/ids.json'))).values())); used = set(ours)
for f in glob.glob(os.path.join(cloud.HERE, 'src/**/*.luau'), recursive=True): used |= set(re.findall(r'\b\d{9,16}\b', open(f).read()))
used.discard('4294967296')                                       # 2 to the 32nd, for the dice in Rooms.luau: a sum, not a picture
bad = outside = 0
for i in sorted(used):
    a = cloud.call('GET', '/assets/v1/assets/' + i); state = (a.get('moderationResult') or {}).get('moderationState')
    if state != 'Approved': bad += 1; print('NOT APPROVED:', i, a['displayName'], state)
    if i not in ours:
        outside += 1; print('from outside:', a['assetType'], '|', a['displayName'], '| owner', a['creationContext']['creator'])
        if a['assetType'] not in ('Audio', 'Image', 'Decal'): bad += 1; print('CAN HOLD SCRIPTS, look inside first:', i)
print(len(used), 'used,', outside, 'from outside,', bad, 'wrong'); sys.exit(bad > 0)
