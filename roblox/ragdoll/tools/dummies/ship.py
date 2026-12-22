"""ship.py <name...>: upload built characters to Roblox (new asset the first time, the same one afterwards). Ids are kept in assets.json"""
import sys, json, os, fcntl; here = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [here]
import cloud as rbx
F = here + '/assets.json'
INFO = dict(crash=('Crash Dummy', 'Crash-test dummy ragdoll with a moving face'), **{n: (t, 'Ragdoll character for Ragdoll Crash Site 7') for n, t in dict(scout='Scout Dummy', courier='Courier Dummy', barista='Barista Dummy', clerk='Clerk Dummy', mechanic='Mechanic Dummy', engineer='Engineer Dummy', porter='Porter Dummy', driver='Racing Driver Dummy', inspector='Lab Inspector Dummy', spotter='Ground Crew Dummy', skeleton='Skeleton Ragdoll', zombie='Office Zombie Ragdoll', robot='Robot Ragdoll', astronaut='Astronaut Ragdoll', wooden='Wooden Ragdoll', gingerbread='Gingerbread Ragdoll', snowman='Snowman Ragdoll', santa='Santa Ragdoll', scarecrow='Scarecrow Ragdoll', gummy='Gummy Ragdoll').items()})
def ids(): return json.load(open(F)) if os.path.exists(F) else {}
def note(n, i):
    with open(F + '.lock', 'w') as l: fcntl.flock(l, fcntl.LOCK_EX); d = ids(); d[n] = i; json.dump(d, open(F, 'w'), indent=1, sort_keys=True)
if __name__ == '__main__':
    for n in sys.argv[1:]: r = rbx.upload(f'glb/{n}.glb', *INFO[n], asset=ids().get(n)); note(n, int(r['assetId'])); print(n, r['assetId'], 'rev', r.get('revisionId'), r.get('moderationResult', {}).get('moderationState'), flush=True)
