# waits until Roblox has let every sound and picture through.  python ready.py [SECONDS]
import sys, json, time, os, cloud
ids = json.load(open(os.path.join(cloud.HERE, 'assets/ids.json'))); end = time.time() + float(sys.argv[1] if len(sys.argv) > 1 else 0)
while True:
    left = {k: s for k, v in ids.items() if (s := (cloud.call('GET', f'/assets/v1/assets/{v}').get('moderationResult') or {}).get('moderationState')) != 'Approved'}
    if not left or time.time() > end: break
    time.sleep(12)
print('everything is through' if not left else left); sys.exit(bool(left))
