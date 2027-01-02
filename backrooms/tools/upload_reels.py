# uploads the sheets of the films (reel_pack.py) and remembers their ids in assets/reels.json, in order.  Each one only once: a sheet that looks the same as before keeps its id.   python upload_reels.py DIR
import sys, os, json, glob, hashlib; from concurrent.futures import ThreadPoolExecutor; import cloud
D = os.path.abspath(sys.argv[1]); F, S = (os.path.join(cloud.HERE, 'assets', n) for n in ('reels.json', 'reels_seen.json')); seen = json.load(open(S)) if os.path.exists(S) else {}; names = dict(him='Tape one', still='Tape two', friend='Tape three')
files = sorted(glob.glob(f'{D}/sheets/*.png')); key = lambda f: hashlib.sha1(open(f, 'rb').read()).hexdigest()
def one(f):
    k = key(f); kind, n = os.path.basename(f)[:-4].split('_')
    if k in seen: return f, k, seen[k]
    for _ in range(4):
        try: r = cloud.upload(f, 'Image', f'{names[kind]}, sheet {int(n) + 1}'); return f, k, r[0]
        except Exception as e: print(os.path.basename(f), str(e)[:160])
    return f, k, None
with ThreadPoolExecutor(4) as ex: R = list(ex.map(one, files))
ids = {}
for f, k, i in R:
    if i: seen[k] = i
    ids.setdefault(os.path.basename(f).split('_')[0], []).append(i)
json.dump(seen, open(S, 'w'), indent=0); bad = sum(i is None for _, _, i in R); print({k: len(v) for k, v in ids.items()}, bad, 'missing')
if not bad: json.dump(ids, open(F, 'w'), indent=0)
