"""python3 web/build.py OUTDIR : the game as a web page.  The map, Remainder, his sounds and the ending are the game's own files, translated (tojs.py)"""
import os, shutil, sys
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path.insert(0, HERE)
import tojs
FILES = 'shared/Rooms shared/Pools shared/PoolMaps shared/Street shared/Finds shared/Scenes shared/Middles shared/Doors shared/Place shared/Beat shared/Kill shared/Clip shared/Look shared/Pace shared/Glow shared/Wet shared/Gait shared/Power shared/Ground shared/Assets shared/Clips/init shared/Clips/run shared/Clips/walk shared/Clips/prowl shared/Clips/halt shared/Clips/rest shared/Clips/stand shared/Clips/kill shared/Clips/drag server/Ways server/Mind server/Brain server/Roam server/Spots client/Him client/Loose client/Ears client/Feet client/Torch client/Ask client/Lean client/Eyes client/Body client/Limp'.split()
def game(): return tojs.convert({f.replace('/init', ''): open(f'{ROOT}/src/{f}.luau').read() for f in FILES})[0]
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); js = '// The game itself, made by web/build.py out of src/.  Not written by hand\nconst M = {};\n' + game(); open(out + '/game.js', 'w').write(js)
    for f in 'index.html rt.js server.js baker.js worker.js snd.js draw.js main.js'.split(): shutil.copy(f'{HERE}/{f}', out)
    sys.path.insert(0, ROOT + '/tools'); import json, doors_shapes as d
    d.write(d.S, out + '/doors.glb', out + '/doors.json'); q = json.load(open(out + '/doors.json')); os.remove(out + '/doors.glb')
    json.dump({'Door' + k: dict(v, color=d.LOOK[k][0], pic=d.LOOK[k][1]) for k, v in q.items() if k in ('Leaf', 'Brass', 'Frame')}, open(out + '/doors.json', 'w'))
    shutil.copy(ROOT + '/assets/street.json', out); shutil.copy(ROOT + '/assets/finds.json', out)
    print(len(js) // 1024, 'KB of game')
